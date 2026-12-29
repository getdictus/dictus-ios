// tools/stt-model-bench/main.swift
// #1164: decodes the French and English clips of dictus-test-voices that have a
// reference transcript with one engine, and records the download size, load time,
// process memory and decode time. One process per engine and per run, so memory and
// load figures are not shared between engines. score.py turns the rows into tables.
//
// Engines:
//   whisper-small   WhisperKit 0.18.0, `openai_whisper-small`, the decoding options of
//                   `WhisperKitEngine.transcribe` in DictusApp, language forced.
//   whisper-turbo   the same, `openai_whisper-large-v3-v20240930_turbo_632MB`, the app's Turbo.
//   parakeet-v3     either FluidAudio build, the first pass of `ParakeetEngine.transcribe`.
//                   Built against 0.15.8 and 0.18.6 for #1164's upgrade regression check.
//   nemotron        either FluidAudio build, `NemotronEngine`'s session (reset, language
//                   forced, process, finish), multilingual 2240 ms ship, the app's files.
//   nano            FluidAudio 0.18.6, Cohere Transcribe 2.0 Nano q8, language forced,
//                   the three entries of `q8/` the app downloads (`CohereNanoModelRepository`),
//                   capped windows decoded again by `CohereNanoCapRecovery` as in the app.
//   nano-auto       the same model, language left to the model (`<|unklang|>`).
//   nano-raw        `nano` without `CohereNanoCapRecovery`: a capped window keeps its dropped
//                   tail, as before #1164's recovery. Its caps are printed on stderr.
//   nano-clean      `nano` with Cohere's clean transcript mode (`<|clean|>` in the prompt)
//                   instead of FluidAudio's default verbatim (#1268).
// `--lid <tsv>` (nano only) also probes, on every clip of the corpus (all languages), what the
// decoder predicts at the language slot of the prompt (see `languageProbe`).
// `--unreferenced` (#1268) also decodes the French and English clips that have no reference
// transcript (Pierre's spontaneous dictations), where the fillers are.
//
// Every text goes through `NonSpeechMarkers.spokenText`, as in `TranscriptionService`.
// Runs on macOS: memory and speed figures are a Mac's, not an iPhone's.
import Darwin
import DictusCore
import FluidAudio
import Foundation
import WhisperKit

#if COHERE
import CoreML
#endif

let sampleRate = 16_000

struct Clip {
    let file: String
    let language: String
    let hasReference: Bool
}

enum BenchError: Error {
    case badManifest
    case badAudio(String)
    case usage(String)
}

func readManifest(_ corpus: URL) throws -> [Clip] {
    let data = try Data(contentsOf: corpus.appendingPathComponent("manifest.json"))
    guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
          let clips = root["clips"] as? [[String: Any]] else {
        throw BenchError.badManifest
    }
    return clips.compactMap { entry in
        guard let file = entry["file"] as? String,
              let language = entry["language"] as? String else { return nil }
        return Clip(file: file, language: language, hasReference: entry["text"] is String)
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

// MARK: - Memory

/// `phys_footprint`, the figure jetsam compares with a process's limit on iOS.
func footprintMB() -> Double {
    var info = task_vm_info_data_t()
    var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
    let result = withUnsafeMutablePointer(to: &info) {
        $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
            task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
        }
    }
    return result == KERN_SUCCESS ? Double(info.phys_footprint) / 1_048_576 : -1
}

/// Highest `phys_footprint` of this process since it started.
func lifetimePeakMB() -> Double {
    var usage = rusage_info_v4()
    let result = withUnsafeMutablePointer(to: &usage) {
        $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
            proc_pid_rusage(getpid(), RUSAGE_INFO_V4, $0)
        }
    }
    return result == 0 ? Double(usage.ri_lifetime_max_phys_footprint) / 1_048_576 : -1
}

/// Samples the footprint every 10 ms so each phase gets its own peak.
final class PeakSampler: @unchecked Sendable {
    private let lock = NSLock()
    private var peak = 0.0
    private var running = true

    init() {
        Thread.detachNewThread { [weak self] in
            while let self, self.isRunning {
                let now = footprintMB()
                self.lock.lock()
                self.peak = max(self.peak, now)
                self.lock.unlock()
                usleep(10_000)
            }
        }
    }

    private var isRunning: Bool {
        lock.lock()
        defer { lock.unlock() }
        return running
    }

    /// The peak since the last reset, then starts a new phase at the current footprint.
    func reset() -> Double {
        lock.lock()
        defer { lock.unlock() }
        let value = max(peak, footprintMB())
        peak = footprintMB()
        return value
    }
}

func directoryBytes(_ url: URL) -> Int64 {
    guard let walker = FileManager.default.enumerator(
        at: url, includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey]) else { return 0 }
    var total: Int64 = 0
    for case let file as URL in walker {
        let values = try? file.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
        if values?.isRegularFile == true { total += Int64(values?.fileSize ?? 0) }
    }
    return total
}

// MARK: - Engines

protocol Engine {
    func transcribe(_ samples: [Float], language: String) async throws -> String
}

/// The options of `WhisperKitEngine.transcribe` in DictusApp, language forced.
struct WhisperEngine: Engine {
    let kit: WhisperKit

    func transcribe(_ samples: [Float], language: String) async throws -> String {
        let options = DecodingOptions(
            task: .transcribe,
            language: language,
            temperature: 0.0,
            usePrefillPrompt: true,
            usePrefillCache: true,
            detectLanguage: false,
            skipSpecialTokens: true,
            chunkingStrategy: .vad
        )
        return try await kit.transcribe(audioArray: samples, decodeOptions: options)
            .map(\.text).joined(separator: " ")
    }
}

/// The first pass of `ParakeetEngine.transcribe` in DictusApp. The drift retry (#623)
/// re-decodes drifted spans only and is not run here.
struct ParakeetEngine: Engine {
    let manager: AsrManager

    func transcribe(_ samples: [Float], language: String) async throws -> String {
        guard samples.count >= sampleRate else { return "" }
        var state = try TdtDecoderState()
        return try await manager.transcribe(samples, decoderState: &state).text
    }
}

/// `NemotronEngine.runSession` in DictusApp: reset, force the language, feed, finish.
struct NemotronEngine: Engine {
    let manager: StreamingNemotronMultilingualAsrManager

    func transcribe(_ samples: [Float], language: String) async throws -> String {
        guard samples.count >= sampleRate else { return "" }
        await manager.reset()
        await manager.setLanguage(language)
        _ = try await manager.process(samples: samples)
        return try await manager.finish()
    }
}

/// Downloads the files of `repo` under the given prefixes, keeping the repository path, the
/// way `ModelRepoDownloader` selects them in the app (prefix match, trailing slash for a folder).
func downloadSelected(repo: String, prefixes: [String], to root: URL) async throws {
    struct Item: Decodable { let type: String; let path: String }
    var pending = [""]
    var files: [String] = []
    while let directory = pending.first {
        pending.removeFirst()
        let api = "https://huggingface.co/api/models/\(repo)/tree/main" + (directory.isEmpty ? "" : "/\(directory)")
        let (data, _) = try await URLSession.shared.data(from: URL(string: api)!)
        for item in try JSONDecoder().decode([Item].self, from: data) {
            if item.type == "directory",
               prefixes.contains(where: { item.path.hasPrefix($0) || $0.hasPrefix(item.path + "/") }) {
                pending.append(item.path)
            } else if item.type == "file", prefixes.contains(where: { item.path.hasPrefix($0) }) {
                files.append(item.path)
            }
        }
    }
    for path in files {
        let destination = root.appendingPathComponent(path)
        if FileManager.default.fileExists(atPath: destination.path) { continue }
        try FileManager.default.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
        let (temporary, response) = try await URLSession.shared.download(
            from: URL(string: "https://huggingface.co/\(repo)/resolve/main/\(path)")!)
        // An error page (429, 503...) comes back as a file too: never cache it, or every later
        // run would skip the path above and load it.
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            try? FileManager.default.removeItem(at: temporary)
            throw BenchError.badAudio("HTTP \(status) for \(repo)/\(path)")
        }
        try FileManager.default.moveItem(at: temporary, to: destination)
    }
}

#if COHERE
struct NanoEngine: Engine {
    let pipeline: CoherePipeline
    let models: CoherePipeline.LoadedModels
    let detectsLanguage: Bool
    /// `CohereNanoCapRecovery`, as in `CohereNanoEngine`. Off for `nano-raw`, which shows
    /// what a capped window dropped before #1164's recovery.
    let recoversCappedWindows: Bool
    /// Verbatim keeps fillers and repetitions, clean leaves them out (#1268).
    let transcriptMode: CohereAsrConfig.TranscriptMode

    func transcribe(_ samples: [Float], language: String) async throws -> String {
        let forced = detectsLanguage ? nil : CohereAsrConfig.Language(rawValue: language)
        guard recoversCappedWindows else {
            // nano-raw: FluidAudio's own text, with neither the recovery nor the loop guard (#1276).
            let result = try await pipeline.transcribeLong(
                audio: samples, models: models, language: forced, transcriptMode: transcriptMode)
            FileHandle.standardError.write(Data("capped raw=\(result.cappedWindows)\n".utf8))
            return result.text
        }
        var rawCapped = 0
        let outcome = try await CohereNanoCapRecovery.transcribe(samples, language: forced?.rawValue) { piece in
            let result = try await pipeline.transcribeLong(
                audio: piece, models: models, language: forced, transcriptMode: transcriptMode)
            rawCapped += result.cappedWindows
            return CohereNanoCapRecovery.Decoded(text: result.text, cappedWindows: result.cappedWindows)
        }
        FileHandle.standardError.write(Data(
            "capped raw=\(rawCapped) firstPass=\(outcome.firstPassCappedWindows) left=\(outcome.cappedWindows) decodes=\(outcome.decodes) loopCuts=\(outcome.loopCuts.count)\n".utf8))
        return outcome.text
    }
}

/// What the decoder predicts at the language slot of the prompt.
///
/// The model card says auto mode "does not return the predicted language label". The
/// 2.0 prompt is `▁ <|startofcontext|> <|startoftranscript|> <|pnc|> <|verbatim|> <|xx|>`,
/// so the logits after `<|verbatim|>` are the model's distribution for the token that
/// sits in the language slot. Whether that head was trained to predict it is exactly
/// what this measures: softmax over the 14 language tokens, plus the overall argmax.
/// First 35 s window only.
func languageProbe(_ samples: [Float], models: CoherePipeline.LoadedModels) throws -> (best: String, probability: Float, topToken: Int) {
    let prompt = [13_764, 7, 4, 5, 221]
    let languages = CohereAsrConfig.Language.allCases

    let window = Array(samples.prefix(Int(CohereAsrConfig.maxAudioSeconds) * sampleRate))
    let melOut = CohereMelSpectrogram().compute(audio: window)
    let (padded, featureLength) = CohereMelSpectrogram.padOrTruncate(
        mel: melOut.mel, validFrames: melOut.validFrames, fixedFrames: 3_500)
    let nMels = padded.count
    let mel = try MLMultiArray(shape: [1, NSNumber(value: nMels), 3_500], dataType: .float32)
    let melPtr = mel.dataPointer.bindMemory(to: Float.self, capacity: nMels * 3_500)
    for row in 0..<nMels {
        for frame in 0..<3_500 { melPtr[row * 3_500 + frame] = padded[row][frame] }
    }
    let length = try MLMultiArray(shape: [1], dataType: .int32)
    length[0] = NSNumber(value: featureLength)
    let encoded = try models.encoder.prediction(from: MLDictionaryFeatureProvider(dictionary: [
        "input_features": MLFeatureValue(multiArray: mel),
        "feature_length": MLFeatureValue(multiArray: length)
    ]))
    guard let hidden = encoded.featureValue(for: "hidden_states")?.multiArrayValue else {
        throw BenchError.usage("encoder output missing")
    }
    let frames = hidden.shape[1].intValue
    let valid = models.model.encoderValidFrames(featureLength: featureLength, encoderSeqLen: frames)

    func filled(_ shape: [NSNumber], _ value: (Int) -> Float16) throws -> MLMultiArray {
        let array = try MLMultiArray(shape: shape, dataType: .float16)
        let pointer = array.dataPointer.bindMemory(to: Float16.self, capacity: array.count)
        for index in 0..<array.count { pointer[index] = value(index) }
        return array
    }
    let crossMask = try filled([1, 1, 1, NSNumber(value: frames)]) { $0 < valid ? 0 : -10_000 }
    let cacheShape: [NSNumber] = [1, NSNumber(value: models.numKVHeads),
                                  NSNumber(value: models.cacheLength), NSNumber(value: models.headDim)]
    var kCaches = try (0..<models.numDecoderLayers).map { _ in try filled(cacheShape) { _ in 0 } }
    var vCaches = try (0..<models.numDecoderLayers).map { _ in try filled(cacheShape) { _ in 0 } }

    var logits: MLMultiArray?
    for (step, token) in prompt.enumerated() {
        let inputId = try MLMultiArray(shape: [1, 1], dataType: .int32)
        inputId[0] = NSNumber(value: token)
        let position = try MLMultiArray(shape: [1, 1], dataType: .int32)
        position[0] = NSNumber(value: step)
        let selfMask = try filled([1, 1, 1, NSNumber(value: models.cacheLength)]) { $0 <= step ? 0 : -10_000 }
        var inputs: [String: MLFeatureValue] = [
            "input_id": MLFeatureValue(multiArray: inputId),
            "position_id": MLFeatureValue(multiArray: position),
            "encoder_hidden_states": MLFeatureValue(multiArray: hidden),
            "cross_attention_mask": MLFeatureValue(multiArray: crossMask),
            "attention_mask": MLFeatureValue(multiArray: selfMask)
        ]
        for layer in 0..<models.numDecoderLayers {
            inputs["k_cache_\(layer)"] = MLFeatureValue(multiArray: kCaches[layer])
            inputs["v_cache_\(layer)"] = MLFeatureValue(multiArray: vCaches[layer])
        }
        let out = try models.decoder.prediction(from: MLDictionaryFeatureProvider(dictionary: inputs))
        for layer in 0..<models.numDecoderLayers {
            guard let key = out.featureValue(for: "k_cache_\(layer)_out")?.multiArrayValue,
                  let value = out.featureValue(for: "v_cache_\(layer)_out")?.multiArrayValue else {
                throw BenchError.usage("decoder cache output missing")
            }
            kCaches[layer] = key
            vCaches[layer] = value
        }
        logits = out.featureValue(for: "logits")?.multiArrayValue
    }
    guard let logits else { throw BenchError.usage("decoder logits missing") }
    let values = (0..<logits.count).map { logits[$0].floatValue }
    let topToken = values.indices.max { values[$0] < values[$1] } ?? -1
    let scores = languages.map { values[$0.tokenId] }
    let maximum = scores.max() ?? 0
    let exps = scores.map { exp($0 - maximum) }
    let sum = exps.reduce(0, +)
    let best = exps.indices.max { exps[$0] < exps[$1] } ?? 0
    return (languages[best].rawValue, exps[best] / sum, topToken)
}
#endif

/// Downloads into `models` (a scratch directory) so the size is what this engine pulls.
func makeEngine(_ spec: String, models: URL) async throws -> (engine: Engine, folder: URL, nano: Any?) {
    switch spec {
    case "whisper-small", "whisper-turbo":
        let variant = spec == "whisper-small" ? "openai_whisper-small" : "openai_whisper-large-v3-v20240930_turbo_632MB"
        let folder = try await WhisperKit.download(variant: variant, downloadBase: models)
        let config = WhisperKitConfig(
            model: variant, modelFolder: folder.path, verbose: false, logLevel: .error,
            prewarm: true, load: true, download: false)
        return (WhisperEngine(kit: try await WhisperKit(config)), folder, nil)
    case "parakeet-v3":
        let folder = models.appendingPathComponent("parakeet-tdt-0.6b-v3")
        let loaded = try await AsrModels.downloadAndLoad(to: folder, version: .v3)
        let manager = AsrManager(config: ASRConfig(parallelChunkConcurrency: 1))
        try await manager.loadModels(loaded)
        return (ParakeetEngine(manager: manager), folder, nil)
    case "nemotron":
        let root = models.appendingPathComponent("nemotron-multilingual")
        try await downloadSelected(repo: NemotronModelRepository.repositoryID,
                                   prefixes: ["\(NemotronModelRepository.variantDirectory)/"], to: root)
        let folder = root.appendingPathComponent(NemotronModelRepository.variantDirectory)
        let manager = StreamingNemotronMultilingualAsrManager()
        try await manager.loadModels(from: folder)
        return (NemotronEngine(manager: manager), folder, nil)
    #if COHERE
    case "nano", "nano-auto", "nano-raw", "nano-clean":
        let root = models.appendingPathComponent("cohere-transcribe-2.0-nano-coreml")
        try await downloadSelected(
            repo: CohereNanoModelRepository.repositoryID,
            prefixes: CohereNanoModelRepository.downloadPrefixes(requiredModelBundles: [
                ModelNames.CohereTranscribe.encoderCompiledFile, CoherePipeline.DecoderVariant.v3.compiledFileName
            ]),
            to: root)
        let folder = root.appendingPathComponent(CohereNanoModelRepository.variantDirectory)
        let loaded = try await CoherePipeline.loadModels(
            encoderDir: folder, decoderDir: folder, vocabDir: folder, model: .transcribe2Nano)
        return (NanoEngine(pipeline: CoherePipeline(), models: loaded, detectsLanguage: spec == "nano-auto",
                           recoversCappedWindows: spec != "nano-raw",
                           transcriptMode: spec == "nano-clean" ? .clean : .verbatim),
                folder, loaded)
    #endif
    default:
        throw BenchError.usage("unknown engine \(spec) for this build")
    }
}

func argument(_ name: String) -> String? {
    let args = CommandLine.arguments
    guard let index = args.firstIndex(of: name), index + 1 < args.count else { return nil }
    return args[index + 1]
}

func oneLine(_ text: String) -> String {
    text.replacingOccurrences(of: "\t", with: " ")
        .replacingOccurrences(of: "\n", with: " ")
        .trimmingCharacters(in: .whitespaces)
}

func format(_ value: Double) -> String { String(format: "%.3f", value) }

// MARK: - Run

guard let corpusPath = argument("--corpus"), let spec = argument("--engine"),
      let modelsPath = argument("--models"), let outPath = argument("--out") else {
    FileHandle.standardError.write(Data(
        "usage: stt-model-bench --engine <whisper-small|whisper-turbo|parakeet-v3|nemotron|nano|nano-auto|nano-raw|nano-clean> --corpus <dictus-test-voices> --models <scratch dir> --out <tsv> [--run <label>] [--lid <tsv>] [--unreferenced]\n".utf8))
    exit(2)
}
let corpus = URL(fileURLWithPath: corpusPath)
let models = URL(fileURLWithPath: modelsPath)
let runLabel = argument("--run") ?? "run"
let clips = try readManifest(corpus)
// Timed and scored: French and English clips with a reference transcript, and with
// `--unreferenced` the ones without (#1268), which score.py leaves out of the WER.
let includesUnreferenced = CommandLine.arguments.contains("--unreferenced")
let scored = clips.filter { ($0.hasReference || includesUnreferenced) && ["fr", "en"].contains($0.language) }

let sampler = PeakSampler()
let beforeLoad = footprintMB()
_ = sampler.reset()
let loadStart = Date()
let made = try await makeEngine(spec, models: models)
let loadSeconds = Date().timeIntervalSince(loadStart)
let loadPeak = sampler.reset()
let afterLoad = footprintMB()
let modelBytes = directoryBytes(made.folder)

var rows = ["engine\trun\tpass\tfile\tlanguage\taudio_s\tseconds\tpeak_mb\tafter_mb\ttext"]
rows.append([spec, runLabel, "load", "-", "-", "-", format(loadSeconds), format(loadPeak), format(afterLoad),
             "before_mb=\(format(beforeLoad)) model_bytes=\(modelBytes)"].joined(separator: "\t"))

// Pass 1 is the first decode of each clip after the load; pass 2 decodes them again.
for pass in ["first", "warm"] {
    for clip in scored {
        let samples = try readWAV(corpus.appendingPathComponent(clip.file))
        _ = sampler.reset()
        let start = Date()
        let text = try await made.engine.transcribe(samples, language: clip.language)
        let seconds = Date().timeIntervalSince(start)
        let peak = sampler.reset()
        rows.append([spec, runLabel, pass, clip.file, clip.language,
                     format(Double(samples.count) / Double(sampleRate)), format(seconds),
                     format(peak), format(footprintMB()), oneLine(NonSpeechMarkers.spokenText(in: text))].joined(separator: "\t"))
        FileHandle.standardError.write(Data("\(pass) \(clip.file) \(format(seconds)) s\n".utf8))
    }
}
rows.append([spec, runLabel, "lifetime", "-", "-", "-", "-", format(lifetimePeakMB()), format(footprintMB()), ""]
    .joined(separator: "\t"))
try (rows.joined(separator: "\n") + "\n").write(toFile: outPath, atomically: true, encoding: .utf8)

#if COHERE
if let lidPath = argument("--lid"), let loaded = made.nano as? CoherePipeline.LoadedModels {
    var lid = ["file\tlanguage\taudio_s\tprobe_language\tprobe_probability\ttop_token"]
    for clip in clips {
        let samples = try readWAV(corpus.appendingPathComponent(clip.file))
        let probe = try languageProbe(samples, models: loaded)
        lid.append([clip.file, clip.language, format(Double(samples.count) / Double(sampleRate)),
                    probe.best, String(format: "%.4f", probe.probability), String(probe.topToken)]
            .joined(separator: "\t"))
    }
    try (lid.joined(separator: "\n") + "\n").write(toFile: lidPath, atomically: true, encoding: .utf8)
}
#endif
