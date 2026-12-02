// DictusApp/Models/ModelManager+ParakeetHandoff.swift
// The last onboarding step's Oui / Non about the recommended model, and the switch to it
// once it is ready (#1057, design v3).
import Foundation
import Combine
import DictusCore

extension ModelManager {

    /// What asked for the switch to be considered, for the log line.
    enum HandoffTrigger: String {
        /// The user said Oui on the last onboarding step.
        case choice
        /// The user tapped « Utiliser <model> » on Home's card.
        case card
        /// The offered model's compile has just finished.
        case compiled
        /// The app came back to the foreground.
        case foreground
        /// The dictation, transcription or voice-note queue that deferred it ended.
        case busyEnded
    }

    /// Whether a switch was deferred and still waits for a dictation or the voice-note
    /// queue to end. Static: the dictation and the queue belong to the process, and the
    /// onboarding's instance and the tabs' instance both watch them.
    private static var switchDeferred = false

    /// The model the onboarding offered: the one the language step started downloading.
    /// Falls back to today's recommendation for a state written before the model was stored.
    var offeredModel: String {
        ParakeetHandoff.offeredModel(in: AppGroup.defaults) ?? ModelInfo.recommendedIdentifier()
    }

    /// Whether the offered model is downloaded and compiled, ready to dictate.
    var isOfferedModelReady: Bool {
        let identifier = offeredModel
        return downloadedModels.contains(identifier) && modelStates[identifier] == .ready
    }

    // MARK: - The answer

    /// Oui: records the promise. Model ready: the switch happens now. Otherwise the caller
    /// shows the usual preparation screen (`ModelDownloadPage`), which follows the download
    /// the language step started, or starts it again, and the switch follows the compile.
    func acceptModelOffer() {
        ParakeetHandoff.choose(.recommendedModel, in: AppGroup.defaults)
        let identifier = offeredModel
        log("chosen", "choice=yes model=\(identifier) state=\(Self.describe(modelStates[identifier])) "
            + "listed=\(downloadedModels.contains(identifier))")
        if isOfferedModelReady {
            evaluateParakeetHandoff(trigger: .choice)
        }
    }

    /// Home's card « Utiliser <model> », after a Non: the same choice as Oui, and the card
    /// goes for good. Model ready: the switch happens now and this returns true, so Home can
    /// say so. Otherwise the download goes on, or starts again if nothing is moving, and the
    /// caller shows the usual preparation screen; the switch follows the compile.
    @discardableResult
    func useOfferedModelFromCard() -> Bool {
        ParakeetHandoff.useFromCard(in: AppGroup.defaults)
        let identifier = offeredModel
        let state = modelStates[identifier]
        log("chosen", "choice=useFromCard model=\(identifier) state=\(Self.describe(state)) "
            + "listed=\(downloadedModels.contains(identifier))")
        if isOfferedModelReady {
            return evaluateParakeetHandoff(trigger: .card)
        }
        if state != .downloading, state != .prewarming {
            Task { [weak self] in
                // Failures land in `downloadModel`'s own catch, which sets `.error` (the
                // preparation screen closes and the Models card offers Retry).
                try? await self?.downloadModel(identifier)
            }
        }
        return false
    }

    /// Non: records the refusal. Nothing is cancelled or deleted: a download in progress
    /// goes on (and resumes after a kill), and the model lands installed and inactive, under
    /// « Téléchargés », with Apple still dictating. Home offers a card.
    func declineModelOffer() {
        ParakeetHandoff.choose(.apple, in: AppGroup.defaults)
        let identifier = offeredModel
        log("chosen", "choice=no model=\(identifier) state=\(Self.describe(modelStates[identifier])) "
            + "listed=\(downloadedModels.contains(identifier))")
    }

    // MARK: - The switch

    /// Switches to the offered model if the user said Oui, it is ready, and nothing is being
    /// dictated or transcribed (`ParakeetHandoff.decideSwitch`). One log line per decision
    /// while a promise is pending; silent otherwise.
    ///
    /// - Returns: whether it switched, in which case the model is being loaded.
    @discardableResult
    func evaluateParakeetHandoff(trigger: HandoffTrigger) -> Bool {
        let defaults = AppGroup.defaults
        let isPending = ParakeetHandoff.isPending(in: defaults)
        guard isPending else {
            Self.switchDeferred = false
            return false
        }
        let identifier = offeredModel
        let decision = ParakeetHandoff.decideSwitch(
            isPending: isPending,
            choice: SpeechEngineChoice.read(from: defaults),
            modelReady: isOfferedModelReady,
            dictationActive: ParakeetHandoff.isDictationActive(DictationCoordinator.shared.status),
            voiceNotesRunning: VoiceNoteProcessor.shared.isRunning
        )
        switch decision {
        case .skipped(let reason):
            // Not for "modelNotReady": the other instance may still see the model as not
            // ready (the peer broadcast is asynchronous) while this one deferred the switch;
            // clearing the shared flag there would drop that retry (#1057, review).
            if reason != "modelNotReady" {
                Self.switchDeferred = false
            }
            log("skipped", "reason=\(reason) model=\(identifier) trigger=\(trigger.rawValue)")
            return false
        case .deferred(let reason):
            Self.switchDeferred = true
            log("deferred", "reason=\(reason) model=\(identifier) trigger=\(trigger.rawValue)")
            return false
        case .switched:
            Self.switchDeferred = false
            activeModel = identifier
            chooseEngineDuringOnboarding(.downloadedModel)
            ParakeetHandoff.recordSwitch(in: defaults)
            persistState()
            // The other instance re-reads the App Group on a "ready" broadcast, so Home
            // and the onboarding agree on the engine.
            setState(.ready, for: identifier)
            log("switched", "model=\(identifier) trigger=\(trigger.rawValue)")
            PersistentLog.log(.modelSelected(name: identifier))
            // The choice now names the downloaded model, so this loads it, not Apple.
            DictationCoordinator.shared.preloadActiveModel()
            return true
        }
    }

    /// The watchers that retry a deferred switch the moment the dictation or the voice-note
    /// queue that deferred it ends. The caller keeps what this returns.
    func watchParakeetHandoff() -> [Any] {
        let statusWatch = DictationCoordinator.shared.$status
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] status in
                guard Self.switchDeferred, !ParakeetHandoff.isDictationActive(status) else { return }
                MainActor.assumeIsolated {
                    self?.evaluateParakeetHandoff(trigger: .busyEnded)
                }
            }
        let queueWatch = NotificationCenter.default.addObserver(
            forName: .dictusVoiceNoteQueueFinished,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard Self.switchDeferred else { return }
                self?.evaluateParakeetHandoff(trigger: .busyEnded)
            }
        }
        return [statusWatch, queueWatch]
    }

    // MARK: - Helpers

    private func log(_ action: String, _ details: String) {
        PersistentLog.log(.diagnosticProbe(component: "ParakeetHandoff", instanceID: "app",
                                           action: action, details: details))
    }

    private static func describe(_ state: ModelState?) -> String {
        switch state {
        case .none: return "nil"
        case .notDownloaded: return "notDownloaded"
        case .downloading: return "downloading"
        case .prewarming: return "prewarming"
        case .ready: return "ready"
        case .error: return "error"
        }
    }
}

extension Notification.Name {
    /// Posted by `VoiceNoteProcessor` when its queue stops running (#1057).
    static let dictusVoiceNoteQueueFinished = Notification.Name("dictusVoiceNoteQueueFinished")
}
