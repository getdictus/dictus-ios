// DictusApp/Models/ModelManager+Recovery.swift
// Picks up, at launch and on return to the foreground, a model download a killed process
// left behind (#1057).
import Foundation
import UIKit
import DictusCore

extension ModelManager {

    /// What started a recovery pass, for the log line.
    enum RecoveryTrigger: String {
        case launch
        case foreground
    }

    /// The `downloadModel` calls running in this process, per model, so a recovery pass
    /// never drives a model something else is already driving.
    ///
    /// WHY A COUNT and not a set: two calls for the same model can overlap (an adoption
    /// and a Retry), and the first one ending must not read as "nobody is on it".
    /// Static for the reason `ModelManager`'s other per-process flags give: the
    /// onboarding builds a second instance, and both go through the same hardware.
    private static var attemptsInFlight: [String: Int] = [:]

    static func beginAttempt(_ identifier: String) {
        attemptsInFlight[identifier, default: 0] += 1
    }

    static func endAttempt(_ identifier: String) {
        let remaining = (attemptsInFlight[identifier] ?? 1) - 1
        attemptsInFlight[identifier] = remaining > 0 ? remaining : nil
    }

    /// Runs the launch pass, and returns the observer that runs one at every return to
    /// the foreground. The caller keeps the observer and removes it in `deinit`.
    func startRecovery() -> NSObjectProtocol {
        recoverInterruptedModels(trigger: .launch)
        return NotificationCenter.default.addObserver(
            forName: UIApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            // Registered with `queue: .main`, so this runs on the main actor.
            MainActor.assumeIsolated {
                self?.recoverInterruptedModels(trigger: .foreground)
                // A switch deferred by a dictation that ended in the background (#1057).
                self?.evaluateParakeetHandoff(trigger: .foreground)
            }
        }
    }

    /// Whether any of `model`'s bytes are on disk: its cache (FluidAudio's version directory,
    /// or WhisperKit's variant folder) or its download staging area.
    static func hasFilesOnDisk(_ identifier: String) -> Bool {
        guard let model = ModelInfo.forIdentifier(identifier) else { return false }
        let fileManager = FileManager.default
        var places: [URL] = []
        switch model.engine {
        case .parakeet, .nemotron:
            places.append(FluidAudioDownloadRoute(engine: model.engine).cacheDirectory)
        case .whisperKit, .apple:
            if let repository = WhisperModelRepository.repositoryURL() {
                places.append(repository.appendingPathComponent(model.identifier))
            }
        }
        if let staging = ManifestStore.directory(model.identifier) {
            places.append(staging)
        }
        return places.contains { place in
            let contents = (try? fileManager.contentsOfDirectory(atPath: place.path)) ?? []
            return !contents.isEmpty
        }
    }

    /// Adopts, restarts or clears, for every model, what a killed process left (#1057).
    /// The decision is `ModelRecovery.decide`; this gathers its facts and acts on it.
    ///
    /// WHY AT EVERY RETURN TO THE FOREGROUND and not only at launch: the case measured
    /// (proofs/1057-apple-onboarding-autoswitch, case c) never launches in the foreground.
    /// iOS relaunches the killed app in the background to hand back the chunks, the
    /// transfer finishes there, and the user later opens that same process. The launch
    /// adoption (#449) has run by then and finds no manifest; only a foreground check sees
    /// that the files arrived.
    ///
    /// NEVER FROM THE BACKGROUND, like `adoptInterruptedDownloads`: adopting ends in a
    /// Core ML compile. The foreground pass catches up.
    ///
    /// Every action goes through `downloadModel`. For complete files it opens on
    /// `.prewarming`, re-lists the repository (one request, nothing transferred), compiles,
    /// registers the model and records it as `activeModel`, as the end of any download does
    /// (#174). The engine choice is not touched: on Apple's route Apple keeps dictating.
    func recoverInterruptedModels(trigger: RecoveryTrigger) {
        guard UIApplication.shared.applicationState != .background else { return }
        var acted = false
        for model in ModelInfo.all {
            let identifier = model.identifier
            let state = modelStates[identifier]
            var failed = false
            if case .error = state { failed = true }
            let facts = ModelRecovery.Facts(
                isListedAsDownloaded: downloadedModels.contains(identifier),
                hasAttemptInFlight: (Self.attemptsInFlight[identifier] ?? 0) > 0,
                hasUnfinishedTransfer: BackgroundModelDownloadService.hasUnfinishedTransfer(for: identifier),
                filesCompleteOnDisk: Self.hasCompleteFilesOnDisk(identifier),
                isShownAsPreparing: state == .downloading || state == .prewarming,
                failedThisProcess: failed,
                hasFilesOnDisk: Self.hasFilesOnDisk(identifier),
                handoff: ModelRecovery.handoff(for: identifier, in: AppGroup.defaults)
            )
            let decision = ModelRecovery.decide(facts)
            switch decision.action {
            case .none:
                continue
            case .adopted, .restarted:
                // Counted now, not when the task starts: a second pass in this same turn
                // (the other instance, or `didBecomeActive` right after the launch pass)
                // must already see it.
                Self.beginAttempt(identifier)
                Task { [weak self] in
                    defer { Self.endAttempt(identifier) }
                    // Failures land in `downloadModel`'s own catch, which sets `.error`
                    // (the card's Retry) and logs.
                    try? await self?.downloadModel(identifier)
                }
            case .purgedStale where decision.deletesFiles:
                // The user chose to stay on Apple: what a transfer left goes, never a
                // registered model (the rule returns before for a listed one).
                Self.beginAttempt(identifier)
                Task { [weak self] in
                    defer { Self.endAttempt(identifier) }
                    await BackgroundModelDownloadService.shared.cancelTransfer(for: identifier)
                    self?.cleanupFailedModel(identifier)
                }
            case .purgedStale:
                // The card and the preparation screen only. No file to delete: there is
                // no transfer and no complete model, by the rule's own conditions.
                setState(.notDownloaded, for: identifier)
                downloadProgress.removeValue(forKey: identifier)
                downloadByteInfo.removeValue(forKey: identifier)
            }
            acted = true
            PersistentLog.log(.diagnosticProbe(
                component: "ModelRecovery",
                instanceID: identifier,
                action: decision.action.rawValue,
                details: "reason=\(decision.reason) trigger=\(trigger.rawValue) deletesFiles=\(decision.deletesFiles)"
            ))
        }
        // One line when nothing needed doing, so a log reader can tell "checked" from
        // "never ran".
        if !acted {
            PersistentLog.log(.diagnosticProbe(
                component: "ModelRecovery",
                instanceID: "app",
                action: ModelRecovery.Action.none.rawValue,
                details: "trigger=\(trigger.rawValue)"
            ))
        }
    }
}
