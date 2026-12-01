// DictusCore/ModelRecovery.swift
// What the app does, at launch and on return to the foreground, for a model download a
// killed process left behind (#1057).
import Foundation

/// The decision for one model after the app was killed during its download (#1057).
///
/// WHY THIS EXISTS: iOS finishes a background transfer without the app. It relaunches the
/// process in the background to hand back the chunks, and that process must not compile
/// (`ModelManager.adoptInterruptedDownloads`), so it waits for the foreground. By then the
/// transfer is over and its manifest is gone, so nothing picks the model up. Measured on
/// the simulator (proofs/1057-apple-onboarding-autoswitch, case c): Parakeet's 469 MB on
/// disk, the preparation screen frozen at 26 %, and after a cold relaunch the model listed
/// under « Disponibles ». A kill in the first seconds, before the manifest is written,
/// leaves nothing at all, and the download promised behind Apple's model never resumes.
///
/// The rule only decides. `ModelManager` gathers the facts and acts; every action goes
/// through `downloadModel`, the only place a model download starts, and no action deletes
/// a file: a model whose files are complete is the user's disk and their download.
public enum ModelRecovery {

    public enum Action: String, Sendable {
        /// Files complete on disk, model not registered: compile it and register it.
        case adopted
        /// Shown as downloading, but no transfer, no attempt and no files: back to
        /// "not downloaded", so no screen waits on a bar that will never move.
        case purgedStale
        /// The onboarding's Parakeet download behind Apple's model left nothing usable:
        /// download it again.
        case restarted
        /// Nothing to do.
        case none
    }

    /// What `ModelManager` knows about one model when it checks.
    public struct Facts: Equatable, Sendable {
        /// In `downloadedModels`. An incomplete listed model is #558's repair, not this.
        public var isListedAsDownloaded: Bool
        /// A `downloadModel` call for it is running in this process.
        public var hasAttemptInFlight: Bool
        /// A manifest on disk that has not finished: #449's launch adoption drives it.
        public var hasUnfinishedTransfer: Bool
        /// Every file a load needs is on disk. Files are published by one atomic move after
        /// their checksum, so a file present is a file complete.
        public var filesCompleteOnDisk: Bool
        /// The card or the preparation screen shows a download or a compile.
        public var isShownAsPreparing: Bool
        /// An attempt failed in this process: its card offers Retry, and retrying on its own
        /// at every return to the foreground would repeat the failure (offline, say).
        public var failedThisProcess: Bool
        /// The onboarding's Parakeet handoff is pending and this is the Parakeet model.
        public var isHandoffTarget: Bool

        public init(isListedAsDownloaded: Bool = false, hasAttemptInFlight: Bool = false,
                    hasUnfinishedTransfer: Bool = false, filesCompleteOnDisk: Bool = false,
                    isShownAsPreparing: Bool = false, failedThisProcess: Bool = false,
                    isHandoffTarget: Bool = false) {
            self.isListedAsDownloaded = isListedAsDownloaded
            self.hasAttemptInFlight = hasAttemptInFlight
            self.hasUnfinishedTransfer = hasUnfinishedTransfer
            self.filesCompleteOnDisk = filesCompleteOnDisk
            self.isShownAsPreparing = isShownAsPreparing
            self.failedThisProcess = failedThisProcess
            self.isHandoffTarget = isHandoffTarget
        }
    }

    public struct Decision: Equatable, Sendable {
        public let action: Action
        /// Why, for the log line (`ModelRecovery action=… reason=…`).
        public let reason: String

        public init(_ action: Action, reason: String) {
            self.action = action
            self.reason = reason
        }
    }

    /// The order is the rule: whatever something else already owns is left to it first,
    /// then a complete model is adopted, then the handoff is restarted, then a stale state
    /// is purged.
    public static func decide(_ facts: Facts) -> Decision {
        if facts.isListedAsDownloaded { return Decision(.none, reason: "listed") }
        if facts.hasAttemptInFlight { return Decision(.none, reason: "attemptInFlight") }
        if facts.hasUnfinishedTransfer { return Decision(.none, reason: "transferUnfinished") }
        if facts.failedThisProcess { return Decision(.none, reason: "failedThisProcess") }
        if facts.filesCompleteOnDisk { return Decision(.adopted, reason: "filesCompleteNotListed") }
        if facts.isHandoffTarget { return Decision(.restarted, reason: "handoffWithoutDownload") }
        if facts.isShownAsPreparing { return Decision(.purgedStale, reason: "noTransferNoFiles") }
        return Decision(.none, reason: "nothingOnDisk")
    }

    /// Whether `identifier` is the model the onboarding's Parakeet handoff waits for: the
    /// marker is set and the model is Parakeet (`OnboardingConfirmDownload` downloads
    /// behind Apple only a recommendation whose engine is Parakeet).
    public static func isHandoffTarget(_ identifier: String, in defaults: UserDefaults) -> Bool {
        ParakeetHandoff.isPending(in: defaults) && ModelInfo.forIdentifier(identifier)?.engine == .parakeet
    }
}
