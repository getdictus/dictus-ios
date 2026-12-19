// tools/spoken-numbers-bench/Transcribe.swift
// Decodes the French and English clips of dictus-test-voices as DictusApp would (#1068):
// the engine's own transcript, then `NonSpeechMarkers.spokenText`, as `TranscriptionService`
// applies to every engine's text. One TSV row per clip.
import DictusCore
import FluidAudio
import Foundation

struct Clip {
    let file: String
    let language: String
    let category: String
}

enum BenchError: Error {
    case badManifest
    case badAudio(String)
    case modelMissing(String)
}

let sampleRate = 16_000
/// Both FluidAudio engines refuse less than one second (#313); the app shows no text.
let minimumSampleCount = 16_000
let benchLanguages: Set<String> = ["fr", "en"]

func readManifest(_ corpus: URL) throws -> [Clip] {
    let data = try Data(contentsOf: corpus.appendingPathComponent("manifest.json"))
    guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
          let clips = root["clips"] as? [[String: Any]] else {
        throw BenchError.badManifest
    }
    return clips.compactMap { entry in
        guard let file = entry["file"] as? String, let language = entry["language"] as? String else { return nil }
        return Clip(file: file, language: language, category: entry["category"] as? String ?? "")
    }
}

/// The corpus format: 44-byte header, PCM s16le, 16 kHz, mono.
func readWAV(_ url: URL) throws -> [Float] {
    let data = try Data(contentsOf: url)
    guard data.count > 44 else { throw BenchError.badAudio(url.path) }
    return data.dropFirst(44).withUnsafeBytes { raw in
        raw.bindMemory(to: Int16.self).map { Float(Int16(littleEndian: $0)) / 32_768 }
    }
}

func oneLine(_ text: String) -> String {
    text.replacingOccurrences(of: "\t", with: " ").replacingOccurrences(of: "\r", with: " ")
        .replacingOccurrences(of: "\n", with: " ")
        .trimmingCharacters(in: .whitespaces)
}

protocol Engine {
    var name: String { get }
    func transcribe(_ samples: [Float], language: String) async throws -> String
}

/// The first pass of `ParakeetEngine.transcribe` in DictusApp: fresh decoder state, no
/// `language:` argument. The drift retry (#623) re-decodes drifted spans only and is not run.
struct ParakeetBenchEngine: Engine {
    let name = "parakeet-v3"
    let manager: AsrManager

    static func load() async throws -> ParakeetBenchEngine {
        let models = try await AsrModels.downloadAndLoad(version: .v3)
        let manager = AsrManager(config: ASRConfig(parallelChunkConcurrency: 1))
        try await manager.loadModels(models)
        return ParakeetBenchEngine(manager: manager)
    }

    func transcribe(_ samples: [Float], language: String) async throws -> String {
        var state = try TdtDecoderState()
        return try await manager.transcribe(samples, decoderState: &state).text
    }
}

/// `NemotronEngine.runSession` in DictusApp: reset, force the language, feed, finish.
struct NemotronBenchEngine: Engine {
    let name = "nemotron"
    let manager: StreamingNemotronMultilingualAsrManager

    /// The app loads `multilingual/2240ms` (`NemotronModelRepository.variantDirectory`). That
    /// ship is used when cached; otherwise the `latin/2240ms` ship FluidAudio's own download
    /// picks for fr/en, which FluidAudio documents as scoring identically.
    static func load() async throws -> NemotronBenchEngine {
        let root = MLModelConfigurationUtils.defaultModelsDirectory(for: .nemotronMultilingual)
        let candidates = [NemotronModelRepository.variantDirectory, "latin/2240ms"]
            .map { root.appendingPathComponent($0, isDirectory: true) }
        guard let directory = candidates.first(where: {
            FileManager.default.fileExists(atPath: $0.appendingPathComponent("metadata.json").path)
        }) else {
            throw BenchError.modelMissing(candidates.map(\.path).joined(separator: ", "))
        }
        FileHandle.standardError.write(Data("nemotron models: \(directory.path)\n".utf8))
        let manager = StreamingNemotronMultilingualAsrManager()
        try await manager.loadModels(from: directory)
        return NemotronBenchEngine(manager: manager)
    }

    func transcribe(_ samples: [Float], language: String) async throws -> String {
        let code = NemotronLanguagePrompt.code(forSTTLanguageCode: language)
        await manager.reset()
        await manager.setLanguage(code)
        let promptId = await manager.promptId()
        if promptId == (await manager.config.defaultPromptId) {
            FileHandle.standardError.write(Data("warning: code \(code) fell back to the default prompt\n".utf8))
        }
        _ = try await manager.process(samples: samples)
        return try await manager.finish()
    }
}

func runTranscribe(corpus: URL, engineName: String, out: String) async throws {
    let engine: Engine
    switch engineName {
    case "parakeet-v3": engine = try await ParakeetBenchEngine.load()
    case "nemotron": engine = try await NemotronBenchEngine.load()
    default: fail(usage)
    }
    let clips = try readManifest(corpus).filter { benchLanguages.contains($0.language) }
    var rows = ["file\tlanguage\tcategory\tengine\ttext"]
    let runStart = Date()
    for clip in clips {
        let samples = try readWAV(corpus.appendingPathComponent(clip.file))
        let started = Date()
        let raw = samples.count >= minimumSampleCount
            ? try await engine.transcribe(samples, language: clip.language) : ""
        let text = oneLine(NonSpeechMarkers.spokenText(in: raw))
        rows.append([clip.file, clip.language, clip.category, engine.name, text].joined(separator: "\t"))
        FileHandle.standardError.write(Data(String(
            format: "[%.1fs] %@: %@\n", Date().timeIntervalSince(started), clip.file, text).utf8))
    }
    try (rows.joined(separator: "\n") + "\n").write(toFile: out, atomically: true, encoding: .utf8)
    FileHandle.standardError.write(Data(String(
        format: "%d clips in %.1fs -> %@\n", clips.count, Date().timeIntervalSince(runStart), out).utf8))
}
