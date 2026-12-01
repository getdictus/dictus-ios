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
        /// "not downloaded", so no screen waits on a bar that will never move. Also what
        /// is left of Parakeet's download after the user chose to stay on Apple, whose
        /// files then go too (`Decision.deletesFiles`).
        case purgedStale
        /// The user chose « Install Parakeet » and nothing usable is left: download it again.
        case restarted
        /// Nothing to do.
        case none
    }

    /// Where the onboarding's Parakeet offer stands for one model (`ParakeetHandoff`).
    public enum Handoff: Equatable, Sendable {
        /// Not Parakeet, or no offer: the general rule.
        case none
        /// Offered behind Apple's model, the last onboarding screen not answered yet. Nothing
        /// is completed or restarted before the answer (a transfer an older build started at
        /// the language step is left to #449).
        case awaitingChoice
        /// « Install Parakeet »: the install is resumed, the download restarted.
        case chosen
        /// « Stay on Apple »: nothing resumes and nothing switches. A partial download is
        /// deleted; a complete one is kept, registered and inactive (Pierre, 2026-12-01).
        case declined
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
        /// Any of this model's bytes on disk: its cache or a staging area. Read only for a
        /// declined offer, the one case where files are deleted.
        public var hasFilesOnDisk: Bool
        /// Where the onboarding's Parakeet offer stands for this model.
        public var handoff: Handoff

        public init(isListedAsDownloaded: Bool = false, hasAttemptInFlight: Bool = false,
                    hasUnfinishedTransfer: Bool = false, filesCompleteOnDisk: Bool = false,
                    isShownAsPreparing: Bool = false, failedThisProcess: Bool = false,
                    hasFilesOnDisk: Bool = false, handoff: Handoff = .none) {
            self.isListedAsDownloaded = isListedAsDownloaded
            self.hasAttemptInFlight = hasAttemptInFlight
            self.hasUnfinishedTransfer = hasUnfinishedTransfer
            self.filesCompleteOnDisk = filesCompleteOnDisk
            self.isShownAsPreparing = isShownAsPreparing
            self.failedThisProcess = failedThisProcess
            self.hasFilesOnDisk = hasFilesOnDisk
            self.handoff = handoff
        }
    }

    public struct Decision: Equatable, Sendable {
        public let action: Action
        /// Why, for the log line (`ModelRecovery action=… reason=…`).
        public let reason: String
        /// Whether the action deletes the model's files and stops its transfer: only for
        /// a download the user refused, never for a model they kept.
        public let deletesFiles: Bool

        public init(_ action: Action, reason: String, deletesFiles: Bool = false) {
            self.action = action
            self.reason = reason
            self.deletesFiles = deletesFiles
        }
    }

    /// The order is the rule: a registered model and an attempt under way are never
    /// touched; a refused download is cleared; whatever #449's adoption or a Retry owns is
    /// left to it; an unanswered offer waits for its answer; then a complete model is
    /// adopted, a chosen Parakeet restarted, and a stale state purged.
    public static func decide(_ facts: Facts) -> Decision {
        if facts.isListedAsDownloaded { return Decision(.none, reason: "listed") }
        if facts.hasAttemptInFlight { return Decision(.none, reason: "attemptInFlight") }
        if facts.handoff == .declined {
            // A complete model is the user's disk: kept and registered, never deleted. The
            // engine stays Apple: the refusal cleared the promise, so nothing switches.
            if facts.filesCompleteOnDisk {
                return facts.failedThisProcess
                    ? Decision(.none, reason: "failedThisProcess")
                    : Decision(.adopted, reason: "userChoseAppleKeepsComplete")
            }
            let leftovers = facts.hasUnfinishedTransfer || facts.hasFilesOnDisk || facts.isShownAsPreparing
            return leftovers
                ? Decision(.purgedStale, reason: "userChoseApple", deletesFiles: true)
                : Decision(.none, reason: "userChoseApple")
        }
        if facts.hasUnfinishedTransfer { return Decision(.none, reason: "transferUnfinished") }
        if facts.failedThisProcess { return Decision(.none, reason: "failedThisProcess") }
        if facts.handoff == .awaitingChoice {
            // The last onboarding screen's « Install Parakeet » completes it; a bar left
            // by a dead process still goes.
            return facts.isShownAsPreparing
                ? Decision(.purgedStale, reason: "awaitingChoice")
                : Decision(.none, reason: "awaitingChoice")
        }
        if facts.filesCompleteOnDisk { return Decision(.adopted, reason: "filesCompleteNotListed") }
        if facts.handoff == .chosen { return Decision(.restarted, reason: "userChoseParakeet") }
        if facts.isShownAsPreparing { return Decision(.purgedStale, reason: "noTransferNoFiles") }
        return Decision(.none, reason: "nothingOnDisk")
    }

    /// Where the onboarding's Parakeet offer stands for `identifier` (`ParakeetHandoff`).
    /// Only Parakeet is ever offered behind Apple's model (`OnboardingConfirmDownload`).
    public static func handoff(for identifier: String, in defaults: UserDefaults) -> Handoff {
        guard ModelInfo.forIdentifier(identifier)?.engine == .parakeet else { return .none }
        if ParakeetHandoff.isPending(in: defaults) { return .chosen }
        switch ParakeetHandoff.offer(in: defaults) {
        case .awaitingChoice: return .awaitingChoice
        case .declined: return .declined
        case nil: return .none
        }
    }
}
