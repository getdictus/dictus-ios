// DictusApp/Models/ModelManager+ParakeetHandoff.swift
// The last onboarding screen's answer about Parakeet, and the switch to it once it is ready
// (#1057, Pierre's decision 2026-12-01).
import Foundation
import Combine
import DictusCore

extension ModelManager {

    /// What asked for the switch to be considered, for the log line.
    enum HandoffTrigger: String {
        /// The user answered « Install Parakeet » on the last onboarding screen.
        case choice
        /// Parakeet's compile has just finished.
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

    // MARK: - The answer

    /// « Install Parakeet »: records the promise and starts the download (since 2026-12-01
    /// nothing downloads before this answer). A transfer an older build started at the
    /// language step is left to finish. Parakeet already compiled: the switch happens at once.
    func installParakeetFromOffer() {
        let identifier = ModelInfo.parakeetV3Identifier
        ParakeetHandoff.choose(.parakeet, in: AppGroup.defaults)
        let state = modelStates[identifier]
        log("chosen", "choice=parakeet state=\(Self.describe(state)) listed=\(downloadedModels.contains(identifier))")
        if downloadedModels.contains(identifier), state == .ready {
            evaluateParakeetHandoff(trigger: .choice)
            return
        }
        guard state != .downloading, state != .prewarming else { return }
        Task { [weak self] in
            // Failures land in `downloadModel`'s own catch, which sets `.error` (the page's
            // Retry) and logs.
            try? await self?.downloadModel(identifier)
        }
    }

    /// « Stay on Apple »: nothing downloads and nothing switches. Nothing has started since
    /// 2026-12-01, so this is a no-op then. For a transfer an older build started at the
    /// language step (Pierre, 2026-12-01): a PARTIAL download stops and its files go (#493's
    /// cancel); a COMPLETE Parakeet is kept, installed and inactive, under « Téléchargés »,
    /// registered first if it was not yet. The engine stays Apple: the promise is cleared.
    func declineParakeetOffer() async {
        let identifier = ModelInfo.parakeetV3Identifier
        ParakeetHandoff.choose(.apple, in: AppGroup.defaults)
        let state = modelStates[identifier]
        if downloadedModels.contains(identifier) {
            log("chosen", "choice=apple download=keptComplete")
        } else if state == .prewarming {
            // Every byte is here and the compile is running; deleting files under it would
            // fail the compile. The model lands under « Téléchargés » and Apple stays.
            log("chosen", "choice=apple download=keptCompiling")
        } else if Self.hasCompleteFilesOnDisk(identifier) {
            // Complete but not registered yet (the compile never ran): register it, which
            // compiles it; `evaluateParakeetHandoff` finds no promise and does not switch.
            log("chosen", "choice=apple download=keptCompleteRegistering")
            Task { [weak self] in
                try? await self?.downloadModel(identifier)
            }
        } else if canCancelDownload(identifier) {
            log("chosen", "choice=apple download=cancelled")
            await cancelDownload(identifier)
        } else if !Self.hasFilesOnDisk(identifier), !BackgroundModelDownloadService.hasUnfinishedTransfer(for: identifier) {
            // Since 2026-12-01 the usual case: nothing was ever downloaded.
            log("chosen", "choice=apple download=none")
        } else {
            // No transfer on screen, but a manifest, partials or files from one.
            log("chosen", "choice=apple download=discarded state=\(Self.describe(state))")
            await BackgroundModelDownloadService.shared.cancelTransfer(for: identifier)
            cleanupFailedModel(identifier)
        }
    }

    // MARK: - The switch

    /// Switches to Parakeet if the user asked for it, it is ready, and nothing is being
    /// dictated or transcribed (`ParakeetHandoff.decideSwitch`). One log line per decision
    /// while a promise is pending; silent otherwise.
    ///
    /// - Returns: whether it switched, in which case Parakeet is being loaded.
    @discardableResult
    func evaluateParakeetHandoff(trigger: HandoffTrigger) -> Bool {
        let defaults = AppGroup.defaults
        let isPending = ParakeetHandoff.isPending(in: defaults)
        guard isPending else {
            Self.switchDeferred = false
            return false
        }
        let identifier = ModelInfo.parakeetV3Identifier
        let decision = ParakeetHandoff.decideSwitch(
            isPending: isPending,
            choice: SpeechEngineChoice.read(from: defaults),
            parakeetReady: downloadedModels.contains(identifier) && modelStates[identifier] == .ready,
            dictationActive: ParakeetHandoff.isDictationActive(DictationCoordinator.shared.status),
            voiceNotesRunning: VoiceNoteProcessor.shared.isRunning
        )
        switch decision {
        case .skipped(let reason):
            Self.switchDeferred = false
            log("skipped", "reason=\(reason) trigger=\(trigger.rawValue)")
            return false
        case .deferred(let reason):
            Self.switchDeferred = true
            log("deferred", "reason=\(reason) trigger=\(trigger.rawValue)")
            return false
        case .switched:
            Self.switchDeferred = false
            activeModel = identifier
            chooseEngineDuringOnboarding(.downloadedModel)
            ParakeetHandoff.recordSwitch(in: defaults)
            persistState()
            // The other instance re-reads the App Group on a "ready" broadcast, so Home
            // and the onboarding screen agree on the engine.
            setState(.ready, for: identifier)
            log("switched", "trigger=\(trigger.rawValue)")
            PersistentLog.log(.modelSelected(name: identifier))
            // The choice now names the downloaded model, so this loads Parakeet, not Apple.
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
