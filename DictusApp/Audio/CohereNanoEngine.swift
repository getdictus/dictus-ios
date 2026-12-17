// DictusApp/Audio/CohereNanoEngine.swift
// FluidAudio-based Cohere Transcribe 2 Nano engine, driven offline, iOS 17+ (#1164).
import Foundation
import DictusCore
import FluidAudio

/// Cohere Transcribe 2 Nano speech-to-text engine, through FluidAudio's `CoherePipeline`:
/// INT8 encoder and FP16 decoder on the Neural Engine, one transcript per dictation.
///
/// WHY THIS ENGINE EXISTS (#1164): on our French recordings Nano made about half Whisper
/// Small's errors and did not drift into English where Parakeet's first pass did (study:
/// `docs/research/1164-cohere-transcribe-2-nano.md`, Mac figures). A model of the library
/// since #1247, never the recommended default.
///
/// WHY FluidAudio AND NOT Hex's RUNTIME: Hex (anomalyco/hex#3548, MIT) ships Nano on iPhone
/// with its own Core ML runtime. Dictus already runs Parakeet and Nemotron through FluidAudio,
/// which runs Nano since 0.18.6, so no Hex code is taken. What is taken from Hex is a fact,
/// the memory it asks for before loading (`ModelInfo.cohereNanoIncompatibilityReason`).
///
/// Kept from `NemotronEngine`, deliberately: the load is strictly local and never downloads
/// (#252, and `ModelHub.offlineMode` behind it), the one-second floor is refused as
/// `noSpeechDetected` (#313), and the coordinator serializes loads, so this compile never
/// meets another one on the Neural Engine.
///
/// No state survives a dictation: `CoherePipeline.transcribeLong` builds its prompt and its
/// KV cache per window, unlike Nemotron's streaming manager, so there is nothing to reset.
@available(iOS 17.0, *)
final class CohereNanoEngine: SpeechModelProtocol {
    var engineName: String { "CohereNano" }

    private let pipeline = CoherePipeline()
    private var models: CoherePipeline.LoadedModels?

    var isReady: Bool {
        models != nil
    }

    // MARK: - On-disk layout

    /// The compiled bundles `CoherePipeline.loadModels` reads with its default `.v3` decoder.
    static let requiredModelBundles: Set<String> = [
        ModelNames.CohereTranscribe.encoderCompiledFile,
        CoherePipeline.DecoderVariant.v3.compiledFileName
    ]

    /// The model directory `loadModels` is given: FluidAudio's own cache location for
    /// `Repo.cohereTranscribe2NanoCoreml`, `Application Support/FluidAudio/Models/`
    /// `cohere-transcribe-2.0-nano-coreml/q8`. Derived, never written out, like Nemotron's.
    /// Process-relative Application Support, so DictusApp only.
    static var modelDirectory: URL {
        MLModelConfigurationUtils.defaultModelsDirectory(for: .cohereTranscribe2NanoCoreml)
    }

    /// Where `ModelRepoDownloader` writes, as the repository root: the downloader keeps the
    /// repository path (`q8/...`), so the files land in `modelDirectory`.
    static var repositoryCacheDirectory: URL {
        modelDirectory.deletingLastPathComponent()
    }

    /// The model directory when it holds a complete model, otherwise `nil` (#252).
    static func installedModelDirectory() -> URL? {
        CohereNanoModelRepository.installedModelDirectory(modelDirectory, requiredModelBundles: requiredModelBundles)
    }

    /// What a load would find missing, for the repair's log. Empty when complete.
    static func missingEntries() -> [String] {
        CohereNanoModelRepository.missingEntries(in: modelDirectory, requiredModelBundles: requiredModelBundles)
    }

    // MARK: - SpeechModelProtocol

    /// Load the compiled model from the local cache. Never downloads.
    ///
    /// No compute units passed: FluidAudio defaults both models to `.cpuAndNeuralEngine`
    /// (#1046 upstream), the units Parakeet and Nemotron run on.
    func prepare(modelIdentifier: String) async throws {
        guard models == nil else { return }

        guard let directory = Self.installedModelDirectory() else {
            let error = SpeechModelError.modelNotInstalled(identifier: modelIdentifier)
            PersistentLog.log(.diagnosticProbe(
                component: "CohereNanoLoad",
                instanceID: modelIdentifier,
                action: "localModelMissing",
                details: "missing=\(Self.missingEntries().joined(separator: ",")) \(error.diagnosticDescription)"
            ))
            throw error
        }

        // Marked on disk for the length of the load (#1247): a process killed for memory here
        // writes nothing, and the next launch logs the interrupted attempt.
        let work = InFlightModelWork.shared.begin(model: modelIdentifier, stage: .coldLoad)
        defer { InFlightModelWork.shared.end(work) }
        do {
            models = try await CoherePipeline.loadModels(
                encoderDir: directory,
                decoderDir: directory,
                vocabDir: directory,
                model: .transcribe2Nano
            )
            DictusLogger.app.info("CohereNanoEngine: q8 models loaded and ready")
        } catch {
            models = nil
            DictusLogger.app.error("CohereNanoEngine: initialization failed — \(error.localizedDescription, privacy: .public)")
            throw error
        }
    }

    /// One discarded inference on generated silence, so the first real dictation does not pay
    /// the Neural Engine's per-shape specialization (#426). Silence giving no words is the
    /// expected outcome.
    func runWarmInference() async throws {
        do {
            _ = try await transcribe(audioSamples: WarmInferenceAudio.silence(), language: nil, stage: .warmInference)
        } catch TranscriptionError.noSpeechDetected {
            // Expected on silence, as for Parakeet and Nemotron.
        }
    }

    /// Shortest clip accepted, one second at 16 kHz: Parakeet's floor (#313), so every
    /// FluidAudio engine refuses an accidental tap the same way.
    private static let minimumSampleCount = 16_000

    /// Transcribe one dictation.
    ///
    /// - Parameters:
    ///   - audioSamples: Float32 audio samples at 16 kHz mono.
    ///   - language: `TranscriptionLanguagePolicy.sttLanguageCode`: the dictation language,
    ///     or `nil` in `.autoDetect`. Mapped by `CohereNanoLanguage`; `nil` lets Nano detect.
    /// - Returns: the transcript, with the code it was forced to (`auto` when detected), for
    ///   the log. No confidence: FluidAudio exposes none for this model.
    func transcribe(audioSamples: [Float], language: String?) async throws -> SpeechTranscription {
        try await transcribe(audioSamples: audioSamples, language: language, stage: .decode)
    }

    /// `stage` is what the in-flight marker calls this decode (#1247).
    private func transcribe(audioSamples: [Float], language: String?,
                            stage: InFlightModelWork.Stage) async throws -> SpeechTranscription {
        guard let models else {
            throw TranscriptionError.notReady
        }
        guard !audioSamples.isEmpty else {
            throw TranscriptionError.emptyAudio
        }
        guard audioSamples.count >= Self.minimumSampleCount else {
            throw TranscriptionError.noSpeechDetected(
                context: "\(audioSamples.count) samples, below Cohere Nano's \(Self.minimumSampleCount) floor")
        }

        let code = CohereNanoLanguage.code(forSTTLanguageCode: language)
        if let language, code == nil {
            // A language Nano does not transcribe cannot be forced; it detects instead. Said
            // out loud, because it reads in the record exactly like the user's Auto choice.
            PersistentLog.log(.diagnosticProbe(
                component: "CohereNanoPrompt",
                instanceID: language,
                action: "languageNotSupported",
                details: "code=\(language) fallback=auto"
            ))
        }

        // A window that runs out of decode budget drops its tail (FluidAudio #1013, #1237)
        // and says so only in `cappedWindows`. `CohereNanoCapRecovery` decodes such a
        // dictation again in shorter pause-aligned pieces; an uncapped one is decoded once.
        let forced = code.flatMap(CohereAsrConfig.Language.init(rawValue:))
        let pipeline = self.pipeline
        let outcome: CohereNanoCapRecovery.Outcome
        let work = InFlightModelWork.shared.begin(model: CohereNanoModelRepository.catalogueIdentifier, stage: stage)
        defer { InFlightModelWork.shared.end(work) }
        do {
            outcome = try await CohereNanoCapRecovery.transcribe(audioSamples, language: code) { samples in
                let result = try await pipeline.transcribeLong(audio: samples, models: models, language: forced)
                return CohereNanoCapRecovery.Decoded(text: result.text, cappedWindows: result.cappedWindows)
            }
        } catch {
            throw TranscriptionError.transcriptionFailed("CohereNano: \(LoggedError.domainAndCode(error))")
        }

        if outcome.firstPassCappedWindows > 0 {
            PersistentLog.log(.diagnosticProbe(
                component: "CohereNanoDecode",
                instanceID: code ?? "auto",
                action: outcome.cappedWindows == 0 ? "cappedRecovered" : "cappedIncomplete",
                details: "firstPass=\(outcome.firstPassCappedWindows) left=\(outcome.cappedWindows) "
                    + "decodes=\(outcome.decodes) samples=\(audioSamples.count)"
            ))
        }
        if outcome.firstPassCappedWindows == 0, outcome.decodes > 1 {
            // A long text repeated itself and was decoded again in pieces (#1276). Said here
            // because a retry that comes back clean, or confirms the words, cuts nothing.
            PersistentLog.log(.diagnosticProbe(
                component: "CohereNanoDecode",
                instanceID: code ?? "auto",
                action: "repetitionRetried",
                details: "decodes=\(outcome.decodes) samples=\(audioSamples.count)"
            ))
        }
        // The decoder looped and its runaway part was cut (#1276). Counts only, never the text.
        for cut in outcome.loopCuts {
            PersistentLog.log(.diagnosticProbe(
                component: "CohereNanoDecode",
                instanceID: code ?? "auto",
                action: "decodeLoopCut",
                details: "model=\(CohereNanoModelRepository.catalogueIdentifier) cause=\(cut.cause.rawValue) "
                    + "wordsBefore=\(cut.wordsBefore) wordsAfter=\(cut.wordsAfter)"
            ))
        }

        let text = outcome.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            throw TranscriptionError.noSpeechDetected(context: "empty Cohere Nano transcription result")
        }
        return SpeechTranscription(
            text: text, confidence: nil, language: code ?? "auto", cappedWindows: outcome.cappedWindows)
    }
}
