// DictusApp/Audio/TranscriptionService.swift
// Encapsulates speech-to-text transcription with multi-engine routing.
import Foundation
import UIKit
import WhisperKit
import DictusCore

/// Errors that can occur during transcription.
enum TranscriptionError: Error, DiagnosableError {
    case notReady

    /// The recording held no samples at all.
    case emptyAudio

    /// The engine ran and produced nothing usable: an empty result, or audio it refused
    /// as too short to contain speech.
    ///
    /// WHY it is separate from `transcriptionFailed` (#313, 2026-08-25): this is a
    /// **notice**, not a fault. Nothing is wrong with the app — the user stopped a beat
    /// too early, or spoke into a silent room, or the model heard nothing it could turn
    /// into words. The `context` is diagnostic only; every case says the same sentence.
    case noSpeechDetected(context: String)

    /// The engine failed for a reason of its own. The payload is the engine's English
    /// text and is diagnostic only.
    case transcriptionFailed(String)

    /// User-facing text. Written to `DictationErrorChannel` and displayed by whichever
    /// surface the user is on — the keyboard's toolbar, the app's failure screen, or both.
    var errorDescription: String? {
        switch self {
        case .notReady:
            return String(localized: "The transcription engine is not ready. Open Dictus and try again.",
                          comment: "Shown when a dictation reaches transcription with no engine initialized (issue #313).")
        case .emptyAudio, .noSpeechDetected:
            return DictationFailureMessage.noWordsDetected
        case .transcriptionFailed:
            return String(localized: "The transcription failed. Tap the microphone to try again.",
                          comment: "Shown when the transcription engine fails for a reason the app cannot name. Deliberately names no cause (issues #313, #320).")
        }
    }

    /// English technical detail for the log. Never shown to the user.
    var diagnosticDescription: String {
        switch self {
        case .notReady:
            return "transcription service is not ready — no engine initialized"
        case .emptyAudio:
            return "no audio samples to transcribe"
        case .noSpeechDetected(let context):
            return "no speech detected: \(context)"
        case .transcriptionFailed(let message):
            return "transcription failed: \(message)"
        }
    }
}

/// Handles transcription with multi-engine routing via SpeechModelProtocol.
///
/// WHY this is a separate class from UnifiedAudioEngine:
/// Single Responsibility — UnifiedAudioEngine handles recording, TranscriptionService handles
/// transcription. This also makes it easy to swap or test each independently.
///
/// Phase 10.3 additions:
/// - SpeechModelProtocol-based engine routing (WhisperKit or Parakeet)
/// - Backward-compatible: existing prepare(whisperKit:) still works
class TranscriptionService {
    private var whisperKit: WhisperKit?

    /// The active STT engine, set via prepare(engine:).
    /// WHY a protocol reference:
    /// DictationCoordinator creates the appropriate engine (WhisperKitEngine or
    /// ParakeetEngine or NemotronEngine) based on the user's active model. TranscriptionService
    /// doesn't know or care which engine it is — it just calls transcribe().
    ///
    /// The model identifier is stored with it (#1247): the language policy names the model
    /// selected when it was taken, and a voice note keeps one policy across chunks while the
    /// selection can change between two of them.
    private var active: (engine: SpeechModelProtocol, modelIdentifier: String)?

    /// The folder path of the currently loaded model, used to detect when
    /// we need to reinitialize WhisperKit for a different model.
    private var loadedModelFolder: String?

    /// Inject or re-use a WhisperKit instance (backward-compatible path).
    ///
    /// WHY keep this method:
    /// DictationCoordinator injects the WhisperKit instance for the transcription path.
    /// UnifiedAudioEngine doesn't need WhisperKit — it uses native AVAudioEngine.
    func prepare(whisperKit: WhisperKit) {
        self.whisperKit = whisperKit
    }

    /// Set the active engine for protocol-based transcription routing.
    ///
    /// WHY a separate method from prepare(whisperKit:):
    /// The engine abstraction is layered on top of the existing WhisperKit path.
    /// When an engine is set, transcribe() delegates to it instead of using
    /// the raw WhisperKit instance. This allows both paths to coexist during
    /// the transition to multi-engine support.
    func prepare(engine: SpeechModelProtocol, modelIdentifier: String) {
        self.active = (engine, modelIdentifier)
    }

    /// Prepare TranscriptionService with a specific model at a given path.
    ///
    /// WHY a separate prepare method for model paths:
    /// When the user switches models, we need to reinitialize WhisperKit with
    /// the new model. This method handles that switch transparently.
    ///
    /// NOTHING CALLS THIS TODAY — a model switch goes through
    /// `DictationCoordinator.ensureWhisperKitEngineReady`, which builds the instance
    /// and injects it through `prepare(whisperKit:)` and `prepare(engine:)`. Whoever
    /// revives this method has to run a warm inference on the loaded kit before handing
    /// it out, as that path does, or they re-create issue #426: `prewarm: true,
    /// load: true` compiles and loads weights and runs no inference, so the Neural
    /// Engine's per-shape specialization lands in the user's first dictation.
    func prepare(modelPath: String) async throws {
        // Skip reinitialization if same model is already loaded
        if loadedModelFolder == modelPath, whisperKit != nil {
            return
        }

        let config = WhisperKitConfig(
            modelFolder: modelPath,
            // Issues #370/#612: pre-A14 chips need the audio encoder off the Neural Engine;
            // #897: so does Turbo's on an A20 and later.
            computeOptions: WhisperComputeOptions.current(forModel: URL(fileURLWithPath: modelPath).lastPathComponent),
            verbose: false,
            prewarm: true,
            load: true,
            download: false
        )

        let kit = try await WhisperKit(config)
        self.whisperKit = kit
        self.loadedModelFolder = modelPath
    }

    /// Transcribe audio samples to text.
    ///
    /// Routes to the active SpeechModelProtocol engine if set,
    /// otherwise falls back to the direct WhisperKit path.
    ///
    /// WHY the fallback:
    /// During transition to multi-engine, the prepare(whisperKit:) path is still used.
    /// The fallback ensures zero regressions while new engine routing is added.
    ///
    /// WHY `languagePolicy` is a parameter instead of reading App Group here (#226):
    /// The STT language is decoupled from the keyboard language, and the whole
    /// dictation pipeline (STT + polish + finalization) must run on ONE
    /// consistent snapshot. DictationCoordinator captures the policy once at
    /// transcription start and passes it down, so a mid-dictation keyboard
    /// language change cannot desync transcription from polish. In particular,
    /// the keyboard toolbar switcher only ever writes SharedKeys.language, so
    /// an explicit or auto choice can never be overridden by it.
    func transcribe(audioSamples: [Float],
                    languagePolicy: TranscriptionLanguagePolicy) async throws -> String {
        let transcriptionStart = Date()

        // nil = auto-detection (Whisper's, or Nemotron's `auto` prompt). Parakeet ignores the
        // value entirely.
        let language = languagePolicy.sttLanguageCode

        // The engine and its model, read together before any `await`: every line below
        // describes this run even if another engine is installed meanwhile (#1247).
        let active = self.active
        let modelName = active?.modelIdentifier
            ?? (languagePolicy.modelIdentifier.isEmpty ? "unknown" : languagePolicy.modelIdentifier)
        PersistentLog.log(.transcriptionStarted(modelName: modelName))
        // The only log line carrying the length of a dictation that never completes
        // (#933): `transcriptionPerformance` is written on success only.
        PersistentLog.log(.diagnosticProbe(
            component: "TranscriptionService", instanceID: "audio", action: "transcribing",
            details: "audioSec=\(String(format: "%.1f", Double(audioSamples.count) / 16_000))"
        ))
        // Trace the resolution so device tests (#226 acceptance: Mandarin via
        // Auto-detect, toolbar-switcher non-override) can verify it from logs.
        //
        // `mode` spells the mode out rather than printing its stored value
        // (#332): a bare "fr" could not be told from a coincidence, and a
        // reader of `mode=fr keyboard=en` had no way to see that the user had
        // explicitly chosen French. `sttEffective` says whether the engine
        // honours `stt=` at all — Parakeet ignores it and auto-detects from
        // audio, which is how `stt=en` came to sit above a French transcript.
        PersistentLog.log(.diagnosticProbe(
            component: "TranscriptionService",
            instanceID: "languageResolution",
            action: "resolved",
            details: "mode=\(languagePolicy.mode.telemetryDescription) keyboard=\(languagePolicy.keyboardLanguage.rawValue) engine=\(languagePolicy.engine.rawValue) stt=\(language ?? "auto") sttEffective=\(languagePolicy.sttLanguageIsEffective ? "yes" : "no")"
        ))

        // Route to active engine if set (multi-engine path)
        if let activeEngine = active?.engine {
            do {
                let result = try await activeEngine.transcribe(audioSamples: audioSamples, language: language)
                // Every engine's text passes here, so this is the one place the markers are
                // dropped (#766). A result of markers alone is the engine's own empty result.
                let text = NonSpeechMarkers.spokenText(in: result.text)
                guard !text.isEmpty else {
                    throw TranscriptionError.noSpeechDetected(
                        context: "non-speech markers only (\(result.text.count) chars)")
                }
                if result.cappedWindows > 0 {
                    // Words are missing from this text (#1164): said in the record rather
                    // than passed off as a complete transcript.
                    PersistentLog.log(.diagnosticProbe(
                        component: "TranscriptionService", instanceID: activeEngine.engineName,
                        action: "transcriptionIncomplete", details: "cappedWindows=\(result.cappedWindows)"))
                }
                let durationMs = Int(Date().timeIntervalSince(transcriptionStart) * 1000)
                let wordCount = text.split(separator: " ").count
                PersistentLog.log(.transcriptionCompleted(
                    durationMs: durationMs, wordCount: wordCount, confidence: result.confidence,
                    language: result.language, promptId: result.promptId,
                    detectedLanguage: result.detectedLanguage, retry: result.retry))
                logPerformance(modelName: modelName, audioSamples: audioSamples, transcriptionDurationMs: durationMs)
                await logResources(engine: activeEngine.engineName, outcome: "completed", start: transcriptionStart)
                return text
            } catch {
                // The diagnostic, not `localizedDescription`: since #313 the latter is the
                // sentence written for the user, and a log line that carried it would say
                // nothing about what actually failed. The model and engine are on the line
                // itself (#1247): an empty Cohere Nano result could not be told from another
                // engine's once `transcriptionStarted` had scrolled out of the exported log.
                PersistentLog.log(.transcriptionFailed(error: "model=\(modelName) engine=\(activeEngine.engineName) "
                    + DictationFailureMessage.diagnostic(for: error)))
                await logResources(engine: activeEngine.engineName, outcome: "failed", start: transcriptionStart)
                throw error
            }
        }

        // Fallback: direct WhisperKit path (backward compatibility)
        guard let whisperKit else {
            throw TranscriptionError.notReady
        }

        guard !audioSamples.isEmpty else {
            throw TranscriptionError.emptyAudio
        }

        // Variant A — `.vad` only. Mirrors the change in SpeechModelProtocol.swift
        // so the legacy fallback path stays consistent with the active engine path.
        // See SpeechModelProtocol.swift for rationale — including WHY
        // `detectLanguage` must be explicitly enabled in auto mode (WhisperKit
        // defaults it to `!usePrefillPrompt`, which is false here, so a nil
        // language alone would force the `<|en|>` prefill token).
        let options = DecodingOptions(
            task: .transcribe,
            language: language,
            temperature: 0.0,
            usePrefillPrompt: true,
            usePrefillCache: true,
            detectLanguage: language == nil,
            skipSpecialTokens: true,
            chunkingStrategy: .vad
        )

        do {
            // Issue #932, as in WhisperKitEngine: no room tail for Whisper to fill.
            let spokenSamples = TrailingSilence.trimmed(audioSamples)
            let results: [TranscriptionResult] = try await whisperKit.transcribe(
                audioArray: spokenSamples,
                decodeOptions: options
            )

            // Auto-detect observability (#226) — mirrors WhisperKitEngine.
            if language == nil {
                logAutoDetectedLanguage(results)
            }

            let totalSegments = results.reduce(0) { $0 + $1.segments.count }
            let totalCharCount = results.reduce(0) { $0 + $1.text.count }
            let lastSegmentEnd = results.flatMap { $0.segments }.map { $0.end }.max() ?? 0
            let audioDurationSec = Float(audioSamples.count) / 16_000.0
            let sentSec = Float(spokenSamples.count) / 16_000.0
            PersistentLog.log(.diagnosticProbe(
                component: "TranscriptionService",
                instanceID: "transcribeLegacy",
                action: "segmentsReturned",
                details: "results=\(results.count) segments=\(totalSegments) chars=\(totalCharCount) audioSec=\(String(format: "%.2f", audioDurationSec)) sentSec=\(String(format: "%.2f", sentSec)) lastSegmentEndSec=\(String(format: "%.2f", lastSegmentEnd))"
            ))

            // Join all segment texts into a single string.
            // Whisper may produce multiple segments for longer audio.
            let text = results.textWithinAudio(seconds: sentSec, component: "TranscriptionService", instanceID: "transcribeLegacy")

            // Trims, and drops non-speech markers such as "[Musique]" (#766).
            let trimmed = NonSpeechMarkers.spokenText(in: text)

            guard !trimmed.isEmpty else {
                throw TranscriptionError.noSpeechDetected(context: "empty WhisperKit transcription result (legacy path)")
            }

            let durationMs = Int(Date().timeIntervalSince(transcriptionStart) * 1000)
            let wordCount = trimmed.split(separator: " ").count
            PersistentLog.log(.transcriptionCompleted(durationMs: durationMs, wordCount: wordCount, confidence: nil))
            logPerformance(modelName: modelName, audioSamples: audioSamples, transcriptionDurationMs: durationMs)
            return trimmed
        } catch let error as TranscriptionError {
            PersistentLog.log(.transcriptionFailed(error: error.diagnosticDescription))
            throw error
        } catch {
            PersistentLog.log(.transcriptionFailed(error: LoggedError.domainAndCode(error)))
            throw TranscriptionError.transcriptionFailed(LoggedError.domainAndCode(error))
        }
    }

    /// Auto-detect observability (#226): surface what Whisper decided so
    /// exported logs can validate auto mode (e.g. detected=zh for Mandarin).
    /// Only called in auto mode — in follow/explicit the language is forced.
    private func logAutoDetectedLanguage(_ results: [TranscriptionResult]) {
        let detected = results.first?.language ?? "unknown"
        PersistentLog.log(.diagnosticProbe(
            component: "TranscriptionService",
            instanceID: "languageDetection",
            action: "detected",
            details: "detected=\(detected)"
        ))
    }

    /// One `TranscriptionService resources` line per engine transcription (#963): whether
    /// DictusApp was in the foreground or the background, the engine, how long it took,
    /// and the process footprint with its peak since launch.
    ///
    /// WHY THE APP STATE: a keyboard dictation is transcribed by a backgrounded DictusApp,
    /// and on an A12X that is exactly where Whisper failed 7/7 (#635). Without the state a
    /// log cannot tell an in-app success from a keyboard one. Read on the main actor,
    /// where `UIApplication` lives; this service is not isolated to it.
    private func logResources(engine: String, outcome: String, start: Date) async {
        let appState = await MainActor.run { UIApplication.shared.applicationState }
        let stateLabel: String
        switch appState {
        case .active: stateLabel = "foreground"
        case .inactive: stateLabel = "inactive"
        case .background: stateLabel = "background"
        @unknown default: stateLabel = "unknown"
        }
        let elapsedMs = Int(Date().timeIntervalSince(start) * 1000)
        PersistentLog.log(.diagnosticProbe(
            component: "TranscriptionService", instanceID: engine, action: "resources",
            details: "outcome=\(outcome) appState=\(stateLabel) elapsedMs=\(elapsedMs) \(ProcessMemory.logFields())"
        ))
    }

    /// Phase 37 instrumentation: emits `transcriptionPerformance` alongside the existing
    /// `transcriptionCompleted` event. Kept as a small helper so both the multi-engine
    /// path and the legacy WhisperKit path log identical schema.
    ///
    /// `peakMemoryMB` here is a point-in-time reading of remaining jetsam headroom right
    /// after transcription, not a true peak. Paired with the prewarm delta in
    /// `modelPrewarmPeakMemory`, it gives a coarse-but-useful signal for per-device gating.
    private func logPerformance(modelName: String, audioSamples: [Float], transcriptionDurationMs: Int) {
        // WhisperKit and FluidAudio both consume audio at 16 kHz. Hardcoded to stay
        // consistent with the sample-rate assumption everywhere else in the pipeline.
        let sampleRateHz = 16_000
        let audioDurationMs = audioSamples.isEmpty ? 0 : (audioSamples.count * 1000) / sampleRateHz
        let peakMemoryMB = DeviceCapabilities.current().availableMemoryMB
        PersistentLog.log(.transcriptionPerformance(
            modelName: modelName,
            audioDurationMs: audioDurationMs,
            transcriptionDurationMs: transcriptionDurationMs,
            peakMemoryMB: peakMemoryMB
        ))
    }
}
