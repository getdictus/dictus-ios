// DictusApp/LiveActivityManager.swift
// Manages the Dictus Live Activity lifecycle (Dynamic Island + Lock Screen).
import ActivityKit
import Foundation
import UIKit
import DictusCore

/// Manages Live Activity lifecycle for Dynamic Island and Lock Screen display.
///
/// WHY singleton (@MainActor + static let shared):
/// Only one Live Activity should exist at a time. DictationCoordinator and DictusApp
/// both need to call methods on the same instance. @MainActor ensures thread safety
/// for ActivityKit calls which must happen on the main thread.
///
/// WHY the standby pattern:
/// Unlike typical Live Activities that start/end with a task, Dictus keeps a persistent
/// "standby" Live Activity while the app runs in background. This gives the user
/// permanent access to the Dynamic Island for quick recording. The activity transitions
/// between phases (.standby -> .recording -> .transcribing -> .ready -> .standby)
/// without being destroyed. Only the Power button or app termination ends it.
@MainActor
class LiveActivityManager {
    static let shared = LiveActivityManager()

    // MARK: - State Machine

    /// Internal state machine for Live Activity lifecycle.
    /// WHY separate from DictusLiveActivityAttributes.Phase: This tracks the manager's own state,
    /// including .idle (no activity exists). DictusLiveActivityAttributes.Phase is the ActivityKit
    /// display state sent to the widget. The state machine prevents Dynamic Island
    /// desync after chaining multiple recordings (#42).
    private enum LiveActivityPhase: String {
        case idle       // No activity exists
        case standby    // Activity exists, waiting for user
        case recording  // Active recording
        case transcribing // Processing audio
        case processing // Running the LLM stage on the transcript (#267)
        case ready      // Showing result (auto-dismiss pending)
        case failed     // Showing error (auto-dismiss pending)
    }

    /// Returns true if transitioning from the current phase to `target` is valid.
    /// Invalid transitions are logged and rejected -- callers check the return value.
    /// WHY: Without validation, concurrent Activity.update() calls arrive out of order
    /// and autoDismissTask from previous recordings can fire mid-recording (#42).
    private func validateTransition(to target: LiveActivityPhase) -> Bool {
        // Delegate validation to the extracted state machine in DictusCore.
        // WHY keep both: The state machine provides unit-testable validation logic.
        // The private enum stays as the canonical internal state. We map to the
        // shared Phase type for validation, then sync if accepted.
        let smTarget = mapToStateMachinePhase(target)
        var copy = stateMachine
        if copy.transition(to: smTarget) {
            stateMachine = copy
            return true
        } else {
            // During a no-activity dictation cycle (standby bootstrap failed from
            // .idle), every downstream sink is rejected from .idle by design.
            // One bootstrapUnavailable entry already names the cause -- persisting
            // each rejection would only flood exports (#233). Rejections while an
            // activity exists keep logging: those are the #42 desync diagnostics.
            guard stateMachine.shouldLogRejection else {
                DictusLogger.app.debug("LiveActivity: suppressed rejection \(self.currentPhase.rawValue, privacy: .public) -> \(target.rawValue, privacy: .public) (no-activity cycle)")
                return false
            }
            DictusLogger.app.warning("LiveActivity: rejected transition \(self.currentPhase.rawValue, privacy: .public) -> \(target.rawValue, privacy: .public)")
            PersistentLog.log(.liveActivityFailed(context: "rejectedTransition", error: "\(currentPhase.rawValue)->\(target.rawValue)"))
            return false
        }
    }

    /// Map internal LiveActivityPhase to the shared state machine Phase.
    private func mapToStateMachinePhase(_ phase: LiveActivityPhase) -> LiveActivityStateMachine.Phase {
        switch phase {
        case .idle: return .idle
        case .standby: return .standby
        case .recording: return .recording
        case .transcribing: return .transcribing
        case .processing: return .processing
        case .ready: return .ready
        case .failed: return .failed
        }
    }

    /// Force-sync the state machine to match a direct currentPhase assignment.
    /// WHY force (not transition): Direct assignments happen in recovery/bootstrap paths
    /// where the state machine's transition rules may reject the change.
    private func syncStateMachine(to phase: LiveActivityPhase) {
        stateMachine.forcePhase(mapToStateMachinePhase(phase))
    }

    /// Maps DictusLiveActivityAttributes.Phase (ActivityKit display) to LiveActivityPhase (internal state machine).
    private func mapContentPhase(_ phase: DictusLiveActivityAttributes.Phase) -> LiveActivityPhase {
        switch phase {
        case .standby: return .standby
        case .recording: return .recording
        case .transcribing: return .transcribing
        case .processing: return .processing
        case .ready: return .ready
        case .failed: return .failed
        }
    }

    /// Current Live Activity instance. nil if no activity is running.
    /// A pause belongs to the activity it was put on: any other activity, or none,
    /// starts unpaused, whichever path replaced or ended it (#353).
    private var currentActivity: Activity<DictusLiveActivityAttributes>? {
        didSet {
            guard currentActivity?.id != oldValue?.id else { return }
            isPausedForInterruption = false
            interruptionPauseTimeout?.cancel()
        }
    }

    /// The standby pill shows its paused content: an audio interruption stopped the
    /// engine and has not ended yet (#353). The phase stays `.standby`, so the next
    /// dictation finds the activity exactly as it would without the call.
    private var isPausedForInterruption = false

    /// Ends a pause the interruption never ended (see `handleInterruptionBegan`).
    private var interruptionPauseTimeout: Task<Void, Never>?

    /// Set by `handleInterruptionBegan()` for the `dictusAudioSessionInterrupted` the
    /// engine posts right after calling it, which must not end the paused pill.
    private var handledInterruptionNotices = 0

    /// Tracks the current phase via a formal state machine with validated transitions.
    /// WHY: Even if DictationCoordinator guards its sinks, this provides a second
    /// barrier -- updateWaveform() is a no-op unless we're actually recording.
    /// WHY LiveActivityPhase (not DictusLiveActivityAttributes.Phase): Adds .idle state and transition
    /// validation to prevent DI desync after chaining recordings (#42).
    private var currentPhase: LiveActivityPhase = .idle

    /// Extracted state machine for transition validation (lives in DictusCore for unit testing).
    /// WHY a separate struct: The transition rules are pure logic with no ActivityKit dependency.
    /// Keeping them in DictusCore enables unit testing all valid/invalid paths.
    private var stateMachine = LiveActivityStateMachine()

    /// Post-recording watchdog: forces DI back to standby if stuck on .recording.
    /// WHY "post-recording": This does NOT run during recording. It starts only AFTER
    /// DictationCoordinator signals recording has ended (stop or cancel). If the DI
    /// successfully transitions away from .recording, the guard exits harmlessly.
    private var recordingWatchdog: Task<Void, Never>?

    /// Timestamp of last waveform update. Used to throttle to 1Hz.
    private var lastWaveformUpdate = Date.distantPast

    /// iOS auto-removes the activity if no update arrives within this interval.
    /// 30s clears ghosts after force-quit. Waveform updates (1Hz) and phase
    /// transitions keep refreshing it during normal use.
    private let staleInterval: TimeInterval = 30

    /// Whether the user has enabled Live Activity in Settings.
    /// WHY UserDefaults read (not @AppStorage): LiveActivityManager is not a SwiftUI view.
    private var isEnabled: Bool {
        UserDefaults(suiteName: AppGroup.identifier)?.bool(forKey: SharedKeys.liveActivityEnabled) ?? true
    }

    /// Task for auto-dismiss after result/failure display.
    private var autoDismissTask: Task<Void, Never>?

    /// The voice note ring (#620), or nil. Carried by every standby state this manager
    /// pushes and by the dictation's `ready` flash; see `standbyState` and
    /// `LiveActivityRenderOwner` for who draws what.
    private var voiceNoteContent: VoiceNoteActivityContent?

    /// A voice note alert that arrived while a dictation owned the island (#620
    /// decision 5). Fired by the next return to standby.
    private var pendingVoiceNoteAlert = false
    /// Bumped by each voice note alert queued and each batch discarded: a dropped alert re-defers only if still current.
    private var voiceNoteAlertGeneration = 0
    /// Bumped by each batch discarded: an alert of an earlier batch still in the queue is not sent.
    private var voiceNoteBatchGeneration = 0
    /// Bumped when a recording takes the activity: an earlier dictation's result still in
    /// the queue is not sent, and its dwell not started, over the newer one (#532 review).
    private var dictationGeneration = 0

    /// What the activity still owes a keyboard hand-off: a parked pill that defers
    /// voice note alerts, and a refusal's dwell that an engine release must not cut
    /// (#532, see `HandoffIslandHold`).
    private var handoffHold = HandoffIslandHold()
    /// Keeps the app running through a refusal's dwell once the engine release took the
    /// audio away, so the dwell's end is not lost to suspension (#532).
    private var dwellBackgroundTask: UIBackgroundTaskIdentifier = .invalid
    /// Dwell background tasks handed to an `activity.end` still in flight (#532).
    private var dwellTasksEnding: Set<UIBackgroundTaskIdentifier> = []

    /// The voice note updates, one after another (see `enqueueVoiceNoteUpdate`).
    private var voiceNoteUpdateChain: Task<Void, Never>?
    /// Monotonic number of the voice note updates, for the log.
    private var voiceNoteUpdateSequence = 0
    /// Until when an alerting update must stay the last one sent (see `updateVoiceNote`).
    /// `.distantFuture` while the alert waits in the queue or in its write.
    private var voiceNoteAlertHoldUntil: Date?
    /// Which queued alert owns that hold: an older one must not open or release a newer one's.
    private var voiceNoteAlertHoldGeneration = 0
    /// The end of the last sent alert's window: what is left to hold if a newer one is dropped.
    private var voiceNoteAlertShownUntil: Date?
    /// A non-alert update held back during that window, sent when it ends.
    private var voiceNoteHeldUpdate = false
    /// Sends the held update at the end of the window, once that end is known.
    private var voiceNoteHeldFlush: Task<Void, Never>?
    /// Which alert's layout reset is the latest: an older one must not clear a newer alert.
    private var alertLayoutResetGeneration = 0
    /// For the hosted tests: how late the next writes of each context return.
    private var slowWritesForTests: [String: [TimeInterval]] = [:]

    /// When the voice note ready state stops being shown (#620 decision 4). Used when
    /// the engine is released first: the activity then ends with its final content and
    /// `.after(this)`, so iOS removes it on time even though nothing is running.
    var voiceNoteReadyDeadline: Date?

    private init() {
        // End all Live Activities when the app is terminated (force-quit from app switcher).
        // WHY: Without this, the DI stays visible for up to 8 hours after a force-quit.
        // willTerminate fires reliably when the user swipes up in the app switcher.
        //
        // WHY `MainActor.assumeIsolated` and not `Task { @MainActor in }` (issue #470):
        // this is the one observer here that cannot afford a hop at all. The process is
        // being torn down, and `endAllActivitiesSync` drains its own `activity.end`
        // calls with `RunLoop.current.run(until:)` precisely because there is no later
        // turn to be had. Deferred work may simply never run, and the DI then survives
        // the force-quit for hours — the exact failure this observer exists to prevent.
        // `queue: .main` already confines the closure to the main thread.
        NotificationCenter.default.addObserver(
            forName: UIApplication.willTerminateNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.endAllActivitiesSync() }
        }

        // End the Live Activity when the audio session is interrupted (phone call,
        // Siri, etc.) or media services were reset. The DI must NOT keep showing
        // a "ready to dictate" indicator while the underlying audio engine is dead;
        // the user perceives this as broken — they tap and get a cold start instead
        // of the warm dictation the DI implied (issue #106).
        NotificationCenter.default.addObserver(
            forName: .dictusAudioSessionInterrupted,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            let isReset = notification.userInfo?[UnifiedAudioEngine.interruptionCauseKey] as? String == DictationInterruptionCause.mediaServicesReset.rawValue
            Task { @MainActor in
                // An interruption's `.began` was already handled, synchronously, by
                // `handleInterruptionBegan()` (#353). A media services reset posts the
                // same notification on its own, never paired with that call, so it
                // leaves the count alone. It still ends the activity, after a refusal's
                // notice or the deferred alert if one is on screen (#1292).
                guard let self, isReset || !self.consumeHandledInterruptionNotice() else { return }
                self.endUnlessHandoffHolds(isReset ? .mediaServicesReset : .audioInterrupted)
            }
        }

        // Dismiss the standby DI when the warm-state engine is released after the
        // idle timeout (issue #106 Phase B). A standby pill suggests the next
        // dictation is instant — but the engine is asleep, so it would be a cold
        // start. End the activity so the UI matches reality.
        NotificationCenter.default.addObserver(
            forName: .dictusWarmStateReleased,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.warmStateWasReleased()
            }
        }
    }

    // MARK: - Standby Mode

    /// Outcome of a standby start attempt.
    /// WHY a return value: `transitionToRecording()` needs the concrete reason a
    /// bootstrap could not produce an activity so it can persist a single
    /// `bootstrapUnavailable` entry with that reason (issue #233). Every case maps
    /// to exactly one return path of `startStandbyActivity()`.
    enum StandbyStartOutcome {
        case created                    // New activity requested successfully
        case alreadyStandby             // Activity exists and is already in standby
        case alreadyRunning             // Activity exists in a non-standby phase
        case orphanRecovered            // Adopted an existing system activity
        case disabledInApp              // In-app Live Activity toggle is off
        case systemActivitiesDisabled   // iOS Settings per-app toggle is off
        case requestFailed(String)      // Activity.request threw

        /// True when an activity exists after the call (bootstrap can proceed).
        var activityAvailable: Bool {
            switch self {
            case .created, .alreadyStandby, .alreadyRunning, .orphanRecovered:
                return true
            case .disabledInApp, .systemActivitiesDisabled, .requestFailed:
                return false
            }
        }

        /// Greppable reason token for PersistentLog entries.
        var reason: String {
            switch self {
            case .created: return "created"
            case .alreadyStandby: return "alreadyStandby"
            case .alreadyRunning: return "alreadyRunning"
            case .orphanRecovered: return "orphanRecovered"
            case .disabledInApp: return "disabledInApp"
            case .systemActivitiesDisabled: return "systemActivitiesDisabled"
            case .requestFailed(let error): return "requestFailed: \(error)"
            }
        }
    }

    /// Persist a standby-skip outcome to the exportable log.
    /// WHY a helper: every silent return path must produce a greppable entry with
    /// both enablement booleans (#233); centralizing keeps the call sites compact.
    /// WHY it reads `currentLiveness` by default: every existing call site skips
    /// *because of* the activity the manager already holds, so the state that
    /// explains the skip is that activity's own. Only the dead-activity path
    /// passes a state explicitly, because it has just cleared the reference (#257).
    private func logStandbySkipped(reason: String, isEnabled: Bool, activitiesEnabled: Bool,
                                   activityState: LiveActivityLiveness? = nil) {
        PersistentLog.log(.liveActivityStandbySkipped(
            reason: reason,
            isEnabled: isEnabled,
            activitiesEnabled: activitiesEnabled,
            activityState: activityState ?? currentLiveness
        ))
    }

    /// Start a Live Activity in standby mode.
    /// Called when the app enters background -- gives the user a persistent
    /// Dynamic Island indicator that Dictus is ready to record.
    ///
    /// WHY check areActivitiesEnabled:
    /// The user can disable Live Activities in Settings. Attempting to create
    /// one when disabled throws an error. Checking first avoids log noise.
    /// WHY synchronous (not async):
    /// Called from onChange(scenePhase: .background). If wrapped in Task { await },
    /// the Task is deferred -- by the time it runs, iOS considers the app fully
    /// backgrounded and Activity.request() fails with "Target is not foreground".
    /// Synchronous execution ensures the activity is created during the transition.
    /// Zombie cleanup is handled separately by cleanupStaleActivities() at app init.
    ///
    /// WHY every return path persists a PersistentLog entry:
    /// The #233 failure signature was a recovery attempt followed by silence --
    /// an early return that only hit the OS logger, which is not part of the
    /// user-exportable log. Exported logs must always show which path returned.
    @discardableResult
    func startStandbyActivity() -> StandbyStartOutcome {
        guard isEnabled else {
            DictusLogger.app.info("Live Activity disabled by user preference -- skipping")
            logStandbySkipped(reason: "disabledInApp", isEnabled: false,
                              activitiesEnabled: ActivityAuthorizationInfo().areActivitiesEnabled)
            return .disabledInApp
        }

        // Drop a dead reference BEFORE the fast paths below. WHY first: an activity
        // the system ended still satisfies `currentActivity != nil`, so the
        // alreadyStandby short-circuit would report a corpse as healthy standby on
        // every background transition and the pill would never be recreated (#257).
        discardActivityIfNotLive(context: "startStandby")

        // Allow transition from idle->standby or if already standby (no-op)
        // WHY: Prevents creating duplicate activities when app re-enters background
        if currentPhase == .standby && currentActivity != nil {
            DictusLogger.app.info("Live Activity already in standby -- skipping")
            logStandbySkipped(reason: "alreadyStandby", isEnabled: true,
                              activitiesEnabled: ActivityAuthorizationInfo().areActivitiesEnabled)
            return .alreadyStandby
        }

        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            DictusLogger.app.info("Live Activities disabled by user -- skipping")
            // Prime suspect of #233: the iOS Settings per-app toggle. This was the
            // only fully silent path -- it MUST name areActivitiesEnabled=false.
            logStandbySkipped(reason: "systemActivitiesDisabled", isEnabled: true, activitiesEnabled: false)
            return .systemActivitiesDisabled
        }

        // Sync currentActivity reference (may be stale after intent or force-quit)
        if let current = currentActivity,
           !Activity<DictusLiveActivityAttributes>.activities.contains(where: { $0.id == current.id }) {
            DictusLogger.app.info("currentActivity stale (killed by intent or force-quit) -- clearing")
            PersistentLog.log(.liveActivityFailed(context: "startStandby-staleRef", error: "activity \(current.id) gone from system"))
            currentActivity = nil
            currentPhase = .idle
            syncStateMachine(to: .idle)
        }

        // Guard against duplicates at the system level, not just our in-memory reference.
        // WHY: After crash/force-quit, currentActivity is nil but old activities persist
        // in ActivityKit. cleanupStaleActivities() runs async in init() and may not have
        // finished yet. Checking the system list prevents creating a second activity.
        let systemActivities = adoptableSystemActivities()
        if currentActivity == nil, let existing = systemActivities.first {
            // Recover orphaned activity instead of creating a new one
            currentActivity = existing
            currentPhase = mapContentPhase(existing.content.state.phase)
            syncStateMachine(to: currentPhase)
            DictusLogger.app.info("Recovered orphaned Live Activity: \(existing.id, privacy: .public)")
            PersistentLog.log(.liveActivityStarted(id: "orphan-recovered:\(existing.id)"))
            // End any extras beyond the first (shouldn't happen, but defense in depth)
            for activity in systemActivities.dropFirst() {
                Task {
                    await activity.end(
                        .init(state: .init(phase: .standby), staleDate: nil),
                        dismissalPolicy: .immediate
                    )
                    DictusLogger.app.info("Ended duplicate Live Activity: \(activity.id, privacy: .public)")
                }
            }
            return .orphanRecovered
        }

        // Don't create duplicate activities
        guard currentActivity == nil else {
            DictusLogger.app.info("Live Activity already running -- skipping startStandby")
            logStandbySkipped(reason: "alreadyRunning", isEnabled: true, activitiesEnabled: true)
            return .alreadyRunning
        }

        let attributes = DictusLiveActivityAttributes()
        let state = standbyState
        // staleDate: if app is killed without willTerminate firing, iOS auto-removes
        // the DI after this interval. 30s is short enough to clear ghosts quickly (#84).
        let staleDate = Date().addingTimeInterval(staleInterval)

        do {
            let activity = try Activity.request(
                attributes: attributes,
                content: .init(state: state, staleDate: staleDate),
                pushType: nil
            )
            currentActivity = activity
            currentPhase = .standby
            syncStateMachine(to: .standby)
            DictusLogger.app.info("Live Activity started in standby (id: \(activity.id, privacy: .public))")
            PersistentLog.log(.liveActivityStarted(id: activity.id))
            return .created
        } catch {
            DictusLogger.app.error("Failed to start Live Activity: \(error.localizedDescription, privacy: .public)")
            PersistentLog.log(.liveActivityFailed(context: "startStandby", error: error.localizedDescription))
            return .requestFailed(error.localizedDescription)
        }
    }

    /// Stop the standby Live Activity entirely.
    /// Called when user taps Power button in expanded Dynamic Island view.
    func stopStandbyActivity() {
        guard let activity = currentActivity else { return }

        autoDismissTask?.cancel()
        autoDismissTask = nil

        currentActivity = nil
        currentPhase = .idle  // Update BEFORE async work to prevent races (#49)
        syncStateMachine(to: .idle)
        handoffHold.reset()  // Nothing is owed to an activity the user removed (#532).
        let dwellTask = takeDwellBackgroundTask()
        PersistentLog.log(.liveActivityEnded(reason: "powerButton"))
        Task {
            let finalState = DictusLiveActivityAttributes.ContentState(phase: .standby)
            await activity.end(
                .init(state: finalState, staleDate: nil),
                dismissalPolicy: .immediate
            )
            self.finishDwellBackgroundTask(dwellTask)
            DictusLogger.app.info("Live Activity stopped by user (Power button)")
        }
    }

    // MARK: - Recording Mode

    /// Transition from standby to recording.
    /// Called when DictationCoordinator starts recording.
    func transitionToRecording() {
        guard isEnabled else { return }

        // Cancel any stale watchdog from a previous recording cycle.
        // WHY at the very start: If the user starts a new recording while a watchdog
        // from the previous cycle is still ticking, the watchdog must NOT fire mid-recording.
        cancelRecordingWatchdog()

        // Drop a dead reference so the auto-bootstrap below can actually fire.
        // WHY here and not only in ensureActivityAlive(): a keyboard dictation never
        // foregrounds the app, and didBecomeActive is ensureActivityAlive()'s only
        // caller. Without this, a system-ended activity keeps currentPhase on
        // .standby, the bootstrap is skipped, and every update() below is dropped
        // silently -- the user dictates and no Dynamic Island ever appears (#257).
        discardActivityIfNotLive(context: "transitionToRecording")

        // Auto-bootstrap: if no activity exists, create standby first.
        // WHY BEFORE validateTransition: idle→recording is invalid, but idle→standby→recording
        // is the valid path. Without this, the guard rejects and the fallback at line 228
        // (which also calls startStandbyActivity) is UNREACHABLE after the guard returns.
        if currentPhase == .idle {
            PersistentLog.log(.liveActivityTransition(from: "idle", to: "recording-bootstrap"))
            let outcome = startStandbyActivity()
            // If bootstrap failed (e.g., app is background, or Live Activities are
            // disabled at the system level), dictation continues without a DI --
            // ensureActivityAlive() will retry on didBecomeActive.
            // ONE bootstrapUnavailable entry carries the concrete reason for this
            // cycle; the downstream sinks (transcribing, ready) would otherwise each
            // add a rejectedTransition entry from .idle with zero information (#233).
            if !outcome.activityAvailable {
                PersistentLog.log(.liveActivityFailed(context: "bootstrapUnavailable", error: outcome.reason))
                stateMachine.beginNoActivityCycle()
                return
            }
        }

        // WHY: State machine guard prevents DI desync from concurrent transitions (#42)
        guard validateTransition(to: .recording) else { return }
        clearPauseForDictation()  // #935
        // The recording restarts the engine and takes the pill: a release waiting on a
        // refusal's dwell, or a parked hand-off, no longer applies (#532).
        resetHandoffHold()
        dictationGeneration += 1

        // Cancel any pending auto-return from a previous dictation's ready/failed state.
        // WHY AFTER validation (not before): If state is .failed and validation rejects,
        // we must NOT cancel the autoDismissTask — it's the only path back to .standby.
        // Cancelling before validation destroyed the recovery path (#15.2).
        autoDismissTask?.cancel()
        autoDismissTask = nil

        guard let activity = currentActivity else {
            // If no activity exists (e.g., app was in foreground), create one then transition.
            // WHY only delayed path: startStandbyActivity() is synchronous but the activity
            // needs a moment before it can accept updates. The delayed updateToRecording()
            // is the ONLY update path — no duplicate immediate Task (#49).
            let outcome = startStandbyActivity()
            if !outcome.activityAvailable {
                PersistentLog.log(.liveActivityFailed(context: "bootstrap-fallback", error: outcome.reason))
            }
            currentPhase = .recording  // Lock state immediately to prevent races (#49)
            syncStateMachine(to: .recording)
            Task {
                try? await Task.sleep(nanoseconds: 100_000_000) // 100ms
                await updateToRecording()
            }
            return
        }

        PersistentLog.log(.liveActivityTransition(from: "standby", to: "recording"))
        currentPhase = .recording  // Update BEFORE async work to prevent races (#49)
        Task {
            let state = DictusLiveActivityAttributes.ContentState(
                phase: .recording,
                recordingStartDate: Date(),
                waveformLevels: [0.3, 0.5, 0.7, 0.5, 0.3]
            )
            await activity.update(.init(state: state, staleDate: Date().addingTimeInterval(self.staleInterval)))
            DictusLogger.app.info("Live Activity -> recording")
        }
    }

    /// Internal helper to update existing activity to recording after creation.
    private func updateToRecording() async {
        guard let activity = currentActivity else { return }
        let state = DictusLiveActivityAttributes.ContentState(
            phase: .recording,
            recordingStartDate: Date(),
            waveformLevels: [0.3, 0.5, 0.7, 0.5, 0.3]
        )
        await activity.update(.init(state: state, staleDate: Date().addingTimeInterval(staleInterval)))
        // currentPhase already set to .recording by caller before Task (#49)
        DictusLogger.app.info("Live Activity -> recording (delayed)")
    }

    /// Update waveform levels during recording.
    /// Throttled to 1Hz to stay within ActivityKit update budget.
    ///
    /// WHY 1Hz (not 5Hz like App Group writes):
    /// ActivityKit has a stricter update budget than UserDefaults.
    /// Apple recommends no more than ~1 update/second for Live Activities.
    /// The timer auto-updates independently via Text(date, style: .timer).
    ///
    /// WHY downsample 30->5:
    /// DictationCoordinator's bufferEnergy has up to 30 values (one per waveform bar
    /// in the in-app RecordingView). Dynamic Island only shows 5 bars. Averaging
    /// groups of 6 produces smooth, representative levels.
    func updateWaveform(levels: [Float]) {
        guard currentActivity != nil else { return }
        // Defense in depth: only update waveform during active recording
        guard currentPhase == .recording else { return }

        // Throttle to 1Hz
        let now = Date()
        guard now.timeIntervalSince(lastWaveformUpdate) >= 1.0 else { return }
        lastWaveformUpdate = now

        // Downsample to 5 bars
        let downsampled = LiveActivityWaveform.downsample(levels, to: 5)

        guard let activity = currentActivity else { return }
        Task {
            let state = DictusLiveActivityAttributes.ContentState(
                phase: .recording,
                recordingStartDate: activity.content.state.recordingStartDate,
                waveformLevels: downsampled
            )
            await activity.update(.init(state: state, staleDate: Date().addingTimeInterval(self.staleInterval)))
        }
    }

    // MARK: - Transcription Mode

    /// Transition from recording to transcribing.
    func transitionToTranscribing() {
        guard isEnabled else { return }

        // WHY: State machine guard prevents DI desync from concurrent transitions (#42)
        guard validateTransition(to: .transcribing) else { return }

        guard let activity = currentActivity else { return }

        PersistentLog.log(.liveActivityTransition(from: "recording", to: "transcribing"))
        currentPhase = .transcribing  // Update BEFORE async work to prevent races (#49)
        Task {
            let state = DictusLiveActivityAttributes.ContentState(
                phase: .transcribing,
                waveformLevels: [0.3, 0.5, 0.4, 0.5, 0.3]
            )
            await activity.update(.init(state: state, staleDate: Date().addingTimeInterval(self.staleInterval)))
            DictusLogger.app.info("Live Activity -> transcribing")
        }
    }

    /// Transition from transcribing to the LLM stage (#267).
    ///
    /// Called from inside `PolishCoordinator`'s engine callback, so it fires only
    /// when a model is really about to run -- most dictations never reach it and go
    /// straight from `.transcribing` to `.ready`, which the state machine allows.
    func transitionToProcessing() {
        guard isEnabled else { return }

        guard validateTransition(to: .processing) else { return }

        guard let activity = currentActivity else { return }

        PersistentLog.log(.liveActivityTransition(from: "transcribing", to: "processing"))
        currentPhase = .processing  // Update BEFORE async work to prevent races (#49)
        Task {
            let state = DictusLiveActivityAttributes.ContentState(
                phase: .processing,
                waveformLevels: [0.2, 0.5, 0.8, 0.5, 0.2]
            )
            await activity.update(.init(state: state, staleDate: Date().addingTimeInterval(self.staleInterval)))
            DictusLogger.app.info("Live Activity -> processing")
        }
    }

    /// Show transcription result, then return to standby after the ending's dwell:
    /// 1 second for an ordinary result, longer for a dictation the keyboard refused to
    /// type (#532, see `LiveActivityReadyEnding`).
    ///
    /// WHY return to standby instead of ending:
    /// The user expects the Dynamic Island to persist as long as the app is alive.
    /// After showing the result briefly, we go back to the "On" standby state
    /// so they can start another recording from the Dynamic Island.
    ///
    /// `afterParking` is for one caller: the final post of a keyboard hand-off whose
    /// display the keyboard concluded early, which parked the pill on standby
    /// (`parkAwaitingOutcome`, #532). The result then leaves standby, and only standby:
    /// any other phase means a newer dictation owns the pill, and the outcome is dropped.
    /// Only the parked activity takes it: a replacement started after the parked one
    /// went away (stopped, dismissed) is not the hand-off's, and its hold was reset.
    func endWithResult(preview: String?, ending: LiveActivityReadyEnding = .result,
                       afterParking: Bool = false) {
        guard isEnabled else { return }

        // WHY: State machine guard prevents DI desync from concurrent transitions (#42)
        if afterParking {
            var copy = stateMachine
            guard currentPhase == .standby, handoffHold.isParked, copy.resumeForDeferredOutcome() else {
                DictusLogger.app.info("Deferred outcome skipped -- phase is \(self.currentPhase.rawValue, privacy: .public)")
                _ = handoffHold.unpark(firesDeferredAlert: false)
                return
            }
            stateMachine = copy
        } else {
            guard validateTransition(to: .ready) else { return }
        }
        handoffHold.show(ending)

        guard let activity = currentActivity else { return }

        autoDismissTask?.cancel()

        // `from` is read off the current phase rather than assumed to be
        // "transcribing": since #267 the result can arrive from either
        // post-recording stage, and a log line that says otherwise would misreport
        // which one the wait was spent in.
        PersistentLog.log(.liveActivityTransition(from: currentPhase.rawValue, to: "ready"))
        currentPhase = .ready  // Update BEFORE async work to prevent races (#49)
        // The ring rides along so a voice note failure can take the island over the
        // success flash (#620 decision 1). See `LiveActivityRenderOwner`.
        let state = DictusLiveActivityAttributes.ContentState.ready(
            preview: preview, ending: ending, voiceNote: voiceNoteContent
        )
        // A refused insertion expands the island by itself (#532 review). The write goes
        // through the serialized queue, behind a standby write still in flight (the
        // parked pill's), so nothing sent earlier lands over it. Its dwell starts once
        // ActivityKit returned, if no newer dictation took the activity meanwhile.
        let dictation = dictationGeneration
        enqueueVoiceNoteUpdate(activity, state, alert: Self.alert(for: ending), context: "ready",
                               phase: .ready, dictation: dictation) { [weak self] sent in
            guard sent, let self, self.dictationGeneration == dictation, self.currentPhase == .ready else { return }
            self.scheduleReadyDwell(ending)
        }
    }

    /// Show failure state, then return to standby after 3 seconds.
    func endWithFailure() {
        guard isEnabled else { return }

        // WHY: State machine guard prevents DI desync from concurrent transitions (#42)
        guard validateTransition(to: .failed) else { return }

        guard let activity = currentActivity else { return }

        autoDismissTask?.cancel()

        PersistentLog.log(.liveActivityTransition(from: "transcribing", to: "failed"))
        currentPhase = .failed  // Update BEFORE async work to prevent races (#49)
        Task {
            let state = DictusLiveActivityAttributes.ContentState(phase: .failed)
            await activity.update(.init(state: state, staleDate: Date().addingTimeInterval(self.staleInterval)))
            DictusLogger.app.info("Live Activity -> failed")
        }

        // Return to standby after 3 seconds
        autoDismissTask = Task {
            try? await Task.sleep(nanoseconds: 3_000_000_000) // 3s
            guard !Task.isCancelled else { return }
            // WHY phase check after sleep: If the phase changed during the 3s delay
            // (e.g., user retried), the auto-dismiss must NOT fire (#42).
            guard currentPhase == .failed else {
                DictusLogger.app.info("Auto-dismiss skipped -- phase changed to \(self.currentPhase.rawValue, privacy: .public)")
                return
            }
            await returnToStandby()
        }
    }

    // MARK: - System State Reconciliation

    /// ActivityKit's own view of the activity the manager is holding.
    /// nil when the manager holds no activity.
    private var currentLiveness: LiveActivityLiveness? {
        currentActivity.map { Self.liveness(of: $0) }
    }

    /// Map ActivityKit's `ActivityState` onto the pure value the decision is made from.
    /// WHY `@unknown default`: `ActivityState` is not frozen -- iOS has added cases
    /// since 16.1 and this build must not crash or guess on a future one.
    private static func liveness(of activity: Activity<DictusLiveActivityAttributes>) -> LiveActivityLiveness {
        switch activity.activityState {
        case .active: return .active
        case .stale: return .stale
        case .ended: return .ended
        case .dismissed: return .dismissed
        @unknown default: return .unknown
        }
    }

    /// Drop the held activity when ActivityKit no longer considers it usable.
    /// Returns the state that was observed, or nil when the reference is fine.
    ///
    /// WHY this exists at all (#257): every previous liveness check asked whether the
    /// activity id still appears in `Activity.activities`. It always does -- ActivityKit
    /// ends a Live Activity after 8 hours, and an `.ended` activity stays in that list
    /// until its UI is removed. So the manager kept believing a dead pill was healthy,
    /// the Dynamic Island never came back, and only a reinstall cleared it.
    ///
    /// WHY it calls end() on something already ended: `.ended` still occupies
    /// `Activity.activities`. Ending it with `.immediate` evicts it, so the orphan
    /// adoption in startStandbyActivity() cannot hand the same corpse straight back.
    ///
    /// WHY it does NOT create a replacement: maintainer decision on #257. Recreating
    /// here would open a fresh 8-hour window every time and could loop forever on an
    /// app left open. The next dictation bootstraps a standby activity through
    /// transitionToRecording()'s existing auto-bootstrap path, which needs .idle --
    /// which is exactly the state this leaves behind.
    @discardableResult
    private func discardActivityIfNotLive(context: String) -> LiveActivityLiveness? {
        guard let activity = currentActivity else { return nil }
        let liveness = Self.liveness(of: activity)
        guard liveness.decision == .treatAsAbsent else { return nil }

        autoDismissTask?.cancel()
        autoDismissTask = nil
        cancelRecordingWatchdog()

        currentActivity = nil
        currentPhase = .idle
        syncStateMachine(to: .idle)
        handoffHold.reset()  // Nor to a dead one (#532).
        let dwellTask = takeDwellBackgroundTask()
        PersistentLog.log(.liveActivityEnded(reason: "\(context)-notLive-\(liveness.rawValue)"))
        DictusLogger.app.info("Live Activity \(liveness.rawValue, privacy: .public) -- clearing dead reference (\(context, privacy: .public))")

        Task {
            await activity.end(
                .init(state: .init(phase: .standby), staleDate: nil),
                dismissalPolicy: .immediate
            )
            self.finishDwellBackgroundTask(dwellTask)
        }
        return liveness
    }

    /// Re-push the activity's current content with a fresh staleDate.
    /// WHY not a teardown: a `.stale` activity is still live and still updatable --
    /// only its content is past `staleDate`. Standby sits stale by design (nothing
    /// updates it and staleInterval is 30s), so tearing it down would kill every
    /// standby pill 30 seconds after it appeared. See LiveActivityLiveness.decision.
    private func refreshStaleActivity(_ activity: Activity<DictusLiveActivityAttributes>) {
        Task {
            await activity.update(
                .init(state: activity.content.state, staleDate: Date().addingTimeInterval(self.staleInterval))
            )
            DictusLogger.app.info("Live Activity content refreshed -- was stale")
        }
    }

    /// Live activities from the system list, with any non-live ones ended and excluded.
    /// WHY: `Activity.activities` lists `.ended` activities too. Adopting one as an
    /// "orphan" would hand the manager a dead reference and reproduce #257 through
    /// the bootstrap path instead of the recovery path.
    private func adoptableSystemActivities() -> [Activity<DictusLiveActivityAttributes>] {
        let all = Activity<DictusLiveActivityAttributes>.activities
        for corpse in all where Self.liveness(of: corpse).decision == .treatAsAbsent {
            DictusLogger.app.info("Ending non-live system Live Activity: \(corpse.id, privacy: .public)")
            Task {
                await corpse.end(.init(state: .init(phase: .standby), staleDate: nil), dismissalPolicy: .immediate)
            }
        }
        return all.filter { Self.liveness(of: $0).decision != .treatAsAbsent }
    }

    // MARK: - Recovery

    /// Recreate the Live Activity if it was lost (e.g., Activity.request failed from background).
    /// Safe to call multiple times -- no-op if activity already exists.
    /// WHY: After cold start, Activity.request() silently fails from background.
    /// Calling this on didBecomeActive retries from the foreground where it succeeds.
    func ensureActivityAlive() {
        // WHY every outcome persists a PersistentLog entry: same rationale as
        // startStandbyActivity() -- the #233 signature was a retry attempt whose
        // result was invisible in exported logs. Each exit names what was found.
        guard isEnabled else {
            logStandbySkipped(reason: "ensureAlive-disabledInApp", isEnabled: false,
                              activitiesEnabled: ActivityAuthorizationInfo().areActivitiesEnabled)
            return
        }

        // Detect externally-ended activities (e.g., StopStandbyIntent bypasses manager).
        // WHY: The intent ends the activity via activity.end() but can't call stopStandbyActivity()
        // because LiveActivityManager is DictusApp-only. If DictationCoordinator's observer also
        // missed it, the manager still holds a dead reference. Check the system list as defense in depth.
        if let current = currentActivity,
           !Activity<DictusLiveActivityAttributes>.activities.contains(where: { $0.id == current.id }) {
            PersistentLog.log(.liveActivityFailed(context: "ensureAlive", error: "activity \(current.id) gone from system"))
            currentActivity = nil
            currentPhase = .idle
            syncStateMachine(to: .idle)
            resetHandoffHold()  // a parked outcome is not the replacement's (#532)
        }

        // The check above only catches an activity that LEFT the system list. An
        // activity the system ended is still in it, so ask ActivityKit for the
        // activity's own state before trusting currentPhase (#257).
        if let deadState = discardActivityIfNotLive(context: "ensureAlive") {
            // Deliberately no startStandbyActivity() here -- see discardActivityIfNotLive.
            logStandbySkipped(reason: "ensureAlive-clearedNotLive", isEnabled: true,
                              activitiesEnabled: ActivityAuthorizationInfo().areActivitiesEnabled,
                              activityState: deadState)
            return
        }

        // Still live but its content is out of date: refresh rather than tear down.
        if let activity = currentActivity, Self.liveness(of: activity).decision == .refresh {
            refreshStaleActivity(activity)
            logStandbySkipped(reason: "ensureAlive-refreshed-\(currentPhase.rawValue)", isEnabled: true,
                              activitiesEnabled: ActivityAuthorizationInfo().areActivitiesEnabled)
            return
        }

        guard currentActivity == nil || currentPhase == .idle else {
            // Activity exists, phase is coherent, and ActivityKit reports it .active.
            // WHY that last part matters: this line used to be reachable with a dead
            // activity, which is the entire #257 symptom.
            logStandbySkipped(reason: "ensureAlive-healthy-\(currentPhase.rawValue)", isEnabled: true,
                              activitiesEnabled: ActivityAuthorizationInfo().areActivitiesEnabled)
            return
        }
        PersistentLog.log(.liveActivityTransition(from: currentPhase.rawValue, to: "recovery-standby"))
        // startStandbyActivity() persists its own outcome (created, orphanRecovered,
        // systemActivitiesDisabled, requestFailed, ...) -- no extra entry needed here.
        startStandbyActivity()
    }

    // MARK: - Recording Watchdog

    /// Arm the post-recording watchdog. Called by DictationCoordinator after stop/cancel.
    /// WHY 2s timeout: Normal transition from .recording to .transcribing/.standby takes <1s.
    /// The watchdog ONLY fires if currentPhase is still .recording after the delay — it does
    /// NOT interfere with transcription, result display, or any later phase. If the DI already
    /// moved to .transcribing/.ready/.standby, the guard exits harmlessly.
    /// Previously 10s — reduced to 2s for faster recovery when DI gets stuck (issue #60).
    func startRecordingWatchdog() {
        recordingWatchdog?.cancel()
        recordingWatchdog = Task {
            try? await Task.sleep(nanoseconds: 2_000_000_000) // 2s
            guard !Task.isCancelled else { return }
            guard currentPhase == .recording else { return }
            // DI is still on .recording but nobody is recording -- force recovery
            PersistentLog.log(.watchdogReset(source: "liveActivity", staleState: "recording"))
            DictusLogger.app.error("Recording watchdog fired -- DI stuck on .recording, forcing standby")
            await returnToStandby()
        }
    }

    /// Cancel the watchdog (new recording started, or DI already transitioned).
    func cancelRecordingWatchdog() {
        recordingWatchdog?.cancel()
        recordingWatchdog = nil
    }

    // MARK: - Utilities

    /// Return to standby state. Called after result/failure auto-dismiss,
    /// and also when a recording is cancelled from the keyboard.
    func returnToStandby() async {
        // WHY: Only return to standby from states that logically precede it.
        // Prevents stale auto-dismiss tasks from overwriting an active recording (#42).
        guard currentPhase == .ready || currentPhase == .failed || currentPhase == .recording else {
            DictusLogger.app.info("returnToStandby skipped -- already \(self.currentPhase.rawValue, privacy: .public)")
            return
        }

        guard let activity = currentActivity else { return }

        PersistentLog.log(.liveActivityTransition(from: currentPhase.rawValue, to: "standby"))
        currentPhase = .standby  // Update BEFORE async work to prevent races (#49)
        syncStateMachine(to: .standby)
        // Refresh staleDate on each return to standby (#84: 30s clears ghosts after force-quit)
        let staleDate = Date().addingTimeInterval(staleInterval)
        if let alert = takePendingVoiceNoteAlert() {
            await activity.update(.init(state: standbyState, staleDate: staleDate), alertConfiguration: alert)
            scheduleAlertLayoutReset()
        } else {
            await activity.update(.init(state: standbyState, staleDate: staleDate))
        }
        DictusLogger.app.info("Live Activity -> standby (auto-return)")
    }

    /// Bring the pill home after a dictation was abandoned inside a post-recording
    /// stage -- the stage watchdog fired, or the user cancelled while the LLM ran.
    ///
    /// WHY this is not just a wider guard on `returnToStandby` (#267 review): that
    /// guard is #42's, and it is what stops a stale auto-dismiss task from a
    /// finished dictation from stamping `.standby` over a live one. Widening it
    /// would hand that power to every caller. This path is entered only by the
    /// deliberate teardown in `DictationCoordinator.cancelDictation`, and it
    /// refuses every phase except the two it exists for.
    ///
    /// WHY it matters that the state machine comes back too, not just the pill: a
    /// machine left parked on `.transcribing` or `.processing` rejects the next
    /// dictation's transition to `.recording`, so the Dynamic Island would go on
    /// showing the stage of a dictation that ended while a new one recorded
    /// underneath it. The visible symptom is #42 / #257; the cause here is that
    /// nothing walked the machine back.
    ///
    /// This hole predates #267: on `develop` the 30 s transcription watchdog
    /// reached the same dead end, because `returnToStandby` refused
    /// `.transcribing` there too and no other path recovered it.
    ///
    /// `label` names why the stage ended, for the log: "abandoned" here, "awaitingOutcome"
    /// through `parkAwaitingOutcome`.
    func recoverFromAbandonedStage(label: String = "abandoned", firesDeferredAlert: Bool = true) {
        guard isEnabled else { return }
        guard currentPhase == .transcribing || currentPhase == .processing else { return }

        let abandoned = currentPhase

        guard let activity = currentActivity else {
            // No pill to drive, but the machine must not stay parked on a stage no
            // dictation is in -- that is the half of the failure that poisons the
            // *next* dictation, and it happens with or without an activity.
            PersistentLog.log(.liveActivityTransition(from: abandoned.rawValue, to: "idle-\(label)"))
            currentPhase = .idle
            syncStateMachine(to: .idle)
            return
        }

        guard validateTransition(to: .standby) else { return }

        PersistentLog.log(.liveActivityTransition(from: abandoned.rawValue, to: "standby-\(label)"))
        currentPhase = .standby  // Update BEFORE async work to prevent races (#49)
        let alert = firesDeferredAlert ? takePendingVoiceNoteAlert() : nil
        let state = standbyState
        if alert != nil { scheduleAlertLayoutReset() }
        // Serialized with the result that may follow at once (#532 review): a refusal
        // posted while this write is in flight is sent after it, never under it.
        enqueueVoiceNoteUpdate(activity, state, alert: alert, context: "standby-\(label)",
                               dictation: dictationGeneration)
    }

    /// Clean up stale Live Activities from previous app launches.
    /// Called at app startup to prevent zombie activities from persisting
    /// after a crash or force-quit.
    ///
    /// WHY this is needed:
    /// If the app crashes or is force-quit, the Live Activity stays visible
    /// on the Dynamic Island until iOS times it out (up to 8 hours).
    /// Cleaning up on launch ensures a fresh state.
    func cleanupStaleActivities() {
        // Capture current session ID BEFORE entering the async Task.
        // WHY: On cold start, transitionToRecording() may create a new Live Activity
        // before this cleanup Task runs. Without this guard, the cleanup would end
        // the freshly created recording activity (race condition).
        let currentSessionActivityID = currentActivity?.id

        Task {
            for activity in Activity<DictusLiveActivityAttributes>.activities {
                if activity.id == currentSessionActivityID { continue }

                await activity.end(
                    .init(
                        state: DictusLiveActivityAttributes.ContentState(phase: .standby),
                        staleDate: nil
                    ),
                    dismissalPolicy: .immediate
                )
                DictusLogger.app.info("Cleaned up stale Live Activity: \(activity.id, privacy: .public)")
            }
            if currentSessionActivityID == nil {
                currentActivity = nil
                currentPhase = .idle
                syncStateMachine(to: .idle)
            }
        }
    }

    /// End all Live Activities during app termination (force-quit).
    /// WHY RunLoop spin: activity.end() is async, but willTerminate gives very limited
    /// time before iOS kills the process. Spawning Task { await } alone doesn't work —
    /// the tasks never execute before the process dies. Running the RunLoop for 500ms
    /// lets the main thread process pending async work, giving the end() calls a chance
    /// to complete. This is the standard pattern for async cleanup during termination.
    private func endAllActivitiesSync() {
        let activities = Activity<DictusLiveActivityAttributes>.activities
        guard !activities.isEmpty else { return }

        let state = DictusLiveActivityAttributes.ContentState(phase: .standby)
        for activity in activities {
            Task {
                await activity.end(
                    .init(state: state, staleDate: nil),
                    dismissalPolicy: .immediate
                )
            }
        }
        // Give async tasks time to complete before the process is killed
        RunLoop.current.run(until: Date().addingTimeInterval(0.5))

        currentActivity = nil
        currentPhase = .idle
        syncStateMachine(to: .idle)
        PersistentLog.log(.liveActivityEnded(reason: "appTerminating"))
        DictusLogger.app.info("Ended all Live Activities (app terminating)")
    }
}

// MARK: - Shared voice notes (#620)

/// The voice note ring on the activity.
///
/// WHY an extension in this file: it reads the manager's private state, and the
/// type body is at the length budget #146 set for it. The rule it adds is narrow on
/// purpose — **a voice note only ever writes content, never a phase** — so the #42 /
/// #257 state machine sees exactly the transitions it saw before #620. Who draws the
/// island for a given phase is `LiveActivityRenderOwner`'s answer, read by the widget.
extension LiveActivityManager {

    /// The standby content, carrying the voice note ring when there is one.
    fileprivate var standbyState: DictusLiveActivityAttributes.ContentState {
        DictusLiveActivityAttributes.ContentState(
            phase: .standby, voiceNote: voiceNoteContent, paused: isPausedForInterruption ? true : nil
        )
    }

    /// Whether a Live Activity is there to show progress on. What the share
    /// extension is told when the app takes a note, so it can say where to look.
    var hasLiveActivity: Bool {
        currentActivity != nil && currentPhase != .idle
    }

    /// Whether a dictation owns the island right now (#620 decision 1).
    ///
    /// A pill parked for a keyboard hand-off counts too (#532): it is on standby, but
    /// the dictation's ending is still to come, so a voice note alert waits for it.
    var isDictationShowing: Bool {
        (currentPhase != .standby && currentPhase != .idle) || handoffHold.defersVoiceNoteAlerts
    }

    /// Set the ring, or clear it with nil, and push it if the pill is in standby.
    ///
    /// - Parameter alert: this update carries the batch's success alert (#620
    ///   decision 3). Under a dictation it is kept and fired by the next return to
    ///   standby (decision 5). Live Activity alerts need no notification permission:
    ///   measured on device on 2026-10-01 with `notDetermined`, the island expanded.
    ///
    /// Never creates an activity. Background requests fail ("Target is not
    /// foreground"), and the cold path runs with the app in front, where the Dynamic
    /// Island does not show Dictus anyway. The ring is picked up by the standby
    /// activity the next time one starts — which is when the user leaves the app.
    func updateVoiceNote(_ content: VoiceNoteActivityContent?, alert: Bool = false) {
        var content = content.flatMap { $0.isEmpty ? nil : $0 }
        content?.isAlerting = false
        if alert && isDictationShowing {
            pendingVoiceNoteAlert = true
            alertLog("deferred")
        }
        let firesNow = alert && !isDictationShowing
        guard content != voiceNoteContent || firesNow else { return }
        voiceNoteContent = content
        // No pill to alert on: the user is in the app, which is the alert's job done.
        guard isEnabled, currentPhase == .standby, let activity = currentActivity else { return }
        if firesNow {
            voiceNoteContent?.isAlerting = true
            let state = standbyState
            let configuration = alertConfiguration
            alertLog("fired")
            // The alert's expansion must not be overwritten by an ordinary update sent
            // right behind it (device test of a5345688: alerts logged, island not
            // expanded). For a few seconds, other updates are held and the newest one
            // is sent when the window ends.
            let settleHold = holdForQueuedAlert()
            enqueueVoiceNoteUpdate(activity, state, alert: configuration, context: "alert", settled: settleHold)
            return
        }
        if holdsBehindAlert() { return }
        enqueueVoiceNoteUpdate(activity, standbyState, alert: nil, context: "content", current: true)
    }

    /// Whether an alert's window is open. A standby update asked for meanwhile is then
    /// held, and the newest standby content is sent when the window ends: an ordinary
    /// update right behind an alert takes its expansion away (#620).
    fileprivate func holdsBehindAlert() -> Bool {
        guard let holdUntil = voiceNoteAlertHoldUntil, holdUntil > Date() else { return false }
        if !voiceNoteHeldUpdate {
            voiceNoteHeldUpdate = true
            scheduleHeldFlush()
        }
        return true
    }

    /// Time the held update to the end of the window. While the alert is not sent yet that
    /// end is unknown: `holdForQueuedAlert` calls this again once it is.
    private func scheduleHeldFlush() {
        voiceNoteHeldFlush?.cancel()
        guard let holdUntil = voiceNoteAlertHoldUntil, holdUntil != .distantFuture else { return }
        voiceNoteHeldFlush = Task { @MainActor in
            try? await Task.sleep(for: .seconds(max(holdUntil.timeIntervalSinceNow, 0)))
            guard !Task.isCancelled else { return }
            self.flushHeldVoiceNoteUpdate()
        }
    }

    /// Hold the updates asked for from now on behind an alert about to be queued, for as
    /// long as it waits. Returns what to run once its write returned, or it was dropped:
    /// the 4 s window and the layout reset start there (#532 review, #1414), so the time
    /// spent behind earlier updates, or in ActivityKit, eats neither.
    ///
    /// An older alert's layout reset is invalidated now, not at the send: run while this
    /// alert waits, it would clear this alert's layout. A newer alert takes the hold over,
    /// and the older one's return then changes nothing.
    fileprivate func holdForQueuedAlert() -> (_ sent: Bool) -> Void {
        voiceNoteAlertHoldGeneration += 1
        alertLayoutResetGeneration += 1
        voiceNoteAlertHoldUntil = .distantFuture
        let hold = voiceNoteAlertHoldGeneration, layout = alertLayoutResetGeneration
        return { [weak self] sent in
            guard let self else { return }
            if sent { self.voiceNoteAlertShownUntil = Date().addingTimeInterval(Self.alertHoldInterval) }
            guard hold == self.voiceNoteAlertHoldGeneration else { return }
            self.voiceNoteAlertHoldUntil = self.voiceNoteAlertShownUntil
            if sent {
                if self.voiceNoteHeldUpdate { self.scheduleHeldFlush() }
                self.scheduleAlertLayoutReset()
                return
            }
            // Dropped: only an alert sent before it may still have a window. What waited goes
            // after that, or now, and so does the plain layout: a replacement activity
            // started meanwhile carries the alert's.
            if layout == self.alertLayoutResetGeneration, self.voiceNoteContent?.isAlerting == true {
                self.voiceNoteContent?.isAlerting = false
                self.voiceNoteHeldUpdate = true
            }
            if self.voiceNoteHeldUpdate { self.flushHeldVoiceNoteUpdate() }
        }
    }

    /// How long an alerting update stays the last one sent. Long enough for the
    /// system's expansion to play, short enough that a read made right after it
    /// still shows within a few seconds.
    private static let alertHoldInterval: TimeInterval = 4

    /// Send the update held back during an alert's window, with the content as it is
    /// now.
    private func flushHeldVoiceNoteUpdate() {
        guard voiceNoteHeldUpdate else { return }
        voiceNoteHeldUpdate = false
        // A newer alert took the hold meanwhile: wait for its window.
        if holdsBehindAlert() { return }
        voiceNoteAlertHoldUntil = nil
        guard isEnabled, currentPhase == .standby, let activity = currentActivity else { return }
        enqueueVoiceNoteUpdate(activity, standbyState, alert: nil, context: "held", current: true)
    }

    /// Send one voice note update after the previous one has finished, and log it.
    ///
    /// WHY serialized: each update used to be its own `Task`. A batch of fast notes
    /// produces several updates within milliseconds, the last one carrying the
    /// alert; unordered tasks let an earlier, non-alert update land after it and take
    /// the expansion away. The sequence number in the log is what tells that case
    /// from iOS throttling alerts on its own.
    ///
    /// `dictation` ties a dictation's own write (its result, its parked standby) to it: a
    /// newer recording drops it, even once the phase and activity match again. `settled`
    /// runs once ActivityKit returned, or at once when the update is dropped. `current`
    /// sends the standby content as it is when the write leaves the queue, not `state`.
    /// That is for every plain standby update (review of #1427, #1428): a ring that ran
    /// out during a recording cancelled meanwhile must not come back with one. They are
    /// not tied to `dictation`: the write ahead may land late, and one of them corrects it.
    private func enqueueVoiceNoteUpdate(_ activity: Activity<DictusLiveActivityAttributes>,
                                        _ state: DictusLiveActivityAttributes.ContentState,
                                        alert: AlertConfiguration?, context: String,
                                        phase: LiveActivityPhase = .standby, dictation: Int? = nil, current: Bool = false,
                                        settled: ((_ sent: Bool) -> Void)? = nil) {
        voiceNoteUpdateSequence += 1
        let sequence = voiceNoteUpdateSequence
        let isVoiceNoteAlert = alert != nil && phase == .standby
        if isVoiceNoteAlert { voiceNoteAlertGeneration += 1 }
        let generation = voiceNoteAlertGeneration, batch = voiceNoteBatchGeneration, previous = voiceNoteUpdateChain
        let staleDate = Date().addingTimeInterval(staleInterval)
        PersistentLog.log(.diagnosticProbe(
            component: "VoiceNote", instanceID: "island", action: "update",
            details: "seq=\(sequence) alert=\(alert != nil) context=\(context) ready=\(state.voiceNote?.readyCount ?? 0) segments=\(state.voiceNote?.segments.count ?? 0)"
        ))
        #if DEBUG
        Self.voiceNoteUpdateQueuedForTests?(context)
        #endif
        voiceNoteUpdateChain = Task {
            await previous?.value
            // Content queued behind a slow update must not land over what took the pill
            // meanwhile (#532 review): a refusal notice, a new recording, or another
            // activity. A voice note alert also waits while a newer hand-off is parked.
            // One dropped that way waits for the next eligible return to standby, as one
            // raised during a dictation does (#620 decision 5), unless a newer alert was
            // queued or its batch discarded since: that one is current. An alert whose
            // batch was discarded while it waited is not sent at all (#532 review), nor one
            // with no note left to announce: it would bring back a ring that ran out (#1414).
            guard self.currentPhase == phase, self.currentActivity?.id == activity.id,
                  // Content that says « paused » is dropped once the pause is over (review of #1427):
                  // whatever ended it writes plain content. A resume is never dropped for that.
                  // An alert is still sent, and its layout reset corrects it.
                  dictation.map({ $0 == self.dictationGeneration }) ?? true, state.paused != true || alert != nil || self.isPausedForInterruption,
                  !isVoiceNoteAlert || (batch == self.voiceNoteBatchGeneration && !self.handoffHold.defersVoiceNoteAlerts
                                        && (self.voiceNoteContent?.readyCount ?? 0) > 0) else {
                if isVoiceNoteAlert, generation == self.voiceNoteAlertGeneration { self.pendingVoiceNoteAlert = true }
                PersistentLog.log(.diagnosticProbe(
                    component: "VoiceNote", instanceID: "island", action: "update-dropped",
                    details: "seq=\(sequence) alert=\(alert != nil) phase=\(self.currentPhase.rawValue)"
                ))
                settled?(false)
                return
            }
            // Read before the test hold, which stands for ActivityKit: content handed to it is fixed.
            var sent = current ? self.standbyState : state
            // The layout of an alert queued since goes with the alert, not ahead of it (#1428).
            if current, generation != self.voiceNoteAlertGeneration { sent.voiceNote?.isAlerting = false }
            #if DEBUG
            await Self.beforeVoiceNoteWriteForTests?(context)
            #endif
            if let alert {
                await activity.update(.init(state: sent, staleDate: staleDate), alertConfiguration: alert)
            } else {
                await activity.update(.init(state: sent, staleDate: staleDate))
            }
            if let slow = self.slowWritesForTests[context]?.first {
                self.slowWritesForTests[context]?.removeFirst()
                try? await Task.sleep(for: .seconds(slow))
            }
            // After the write (#532 review): a dwell or alert window started before it
            // could run out, and end the activity, while ActivityKit is still suspended.
            settled?(true)
        }
    }

    /// The alert a drained batch raises. Its words are the ring's status line, the
    /// same one the expanded island and the Lock Screen show (#620 decisions 10, 12).
    private var alertConfiguration: AlertConfiguration {
        let line = voiceNoteContent?.statusLine ?? String(localized: "Voice note transcribed")
        return AlertConfiguration(title: "Dictus", body: LocalizedStringResource(stringLiteral: line), sound: .default)
    }

    /// For the hosted tests: hold the voice note queue for `seconds`, as a slow
    /// ActivityKit would. Nothing in the app calls it.
    func delayVoiceNoteQueueForTests(_ seconds: TimeInterval) {
        let previous = voiceNoteUpdateChain
        voiceNoteUpdateChain = Task {
            await previous?.value
            try? await Task.sleep(for: .seconds(seconds))
        }
    }

    /// For the hosted tests: the next write of `context` sent from the queue (one per
    /// call, in order) returns `seconds` after it landed, as a suspended ActivityKit
    /// call would. Nothing in the app calls it.
    func slowNextVoiceNoteWriteForTests(_ seconds: TimeInterval, context: String) {
        slowWritesForTests[context, default: []].append(seconds)
    }

    /// Drop an alert deferred for an earlier batch (see `VoiceNoteIslandDriver.arrived`).
    func discardPendingVoiceNoteAlert() {
        pendingVoiceNoteAlert = false
        voiceNoteAlertGeneration += 1
        voiceNoteBatchGeneration += 1
    }

    /// The deferred alert, if one is waiting and there is still a ring to show.
    fileprivate func takePendingVoiceNoteAlert() -> AlertConfiguration? {
        guard pendingVoiceNoteAlert else { return nil }
        pendingVoiceNoteAlert = false
        guard let content = voiceNoteContent, content.readyCount > 0 else { return nil }
        voiceNoteContent?.isAlerting = true
        alertLog("fired-after-dictation")
        return alertConfiguration
    }

    /// The alert expands the island for a time the system chooses; afterwards a
    /// long-press must show the standby layout with the dictation buttons on top
    /// (decision 13), so the alert flag is cleared a few seconds later.
    fileprivate func scheduleAlertLayoutReset() {
        alertLayoutResetGeneration += 1
        let generation = alertLayoutResetGeneration
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 6_000_000_000)
            // A later alert scheduled its own reset (#532 review): the flag is its now.
            guard generation == alertLayoutResetGeneration, voiceNoteContent?.isAlerting == true else { return }
            voiceNoteContent?.isAlerting = false
            guard currentPhase == .standby, let activity = currentActivity else { return }
            enqueueVoiceNoteUpdate(activity, standbyState, alert: nil, context: "layoutReset", current: true)
        }
    }

    private func alertLog(_ action: String) {
        PersistentLog.log(.diagnosticProbe(component: "VoiceNote", instanceID: "island", action: "alert-\(action)",
                                           details: "phase=\(currentPhase.rawValue) ready=\(voiceNoteContent?.readyCount ?? 0)"))
    }
}

// MARK: - Audio interruption (#353)

/// WHY an extension in this file: like the voice notes above, it reads the manager's
/// private state, and the type body is at its length budget. The decisions are
/// `LiveActivityInterruptionPolicy`, tested in DictusCore.
extension LiveActivityManager {

    /// `.began`: pause the standby pill, or end a dictation's activity as before.
    /// Called by the engine's interruption teardown just before it posts
    /// `dictusAudioSessionInterrupted`; the observer of that post skips it.
    func handleInterruptionBegan() {
        handledInterruptionNotices += 1
        let action = LiveActivityInterruptionPolicy.atBegan(
            hasActivity: currentActivity != nil, phase: mapToStateMachinePhase(currentPhase)
        )
        switch action {
        case .pause:
            break
        case .none where currentActivity != nil:
            // A dictation's pill: the coordinator drives it from here (#851).
            return
        case .end where handoffHold.defersEnd(.audioInterrupted, phaseIsReady: currentPhase == .ready):
            // A refusal's notice, or the alert the hand-off deferred, is on screen
            // (#532): the audio stops now, the activity ends once it was read.
            PersistentLog.log(.liveActivityTransition(from: currentPhase.rawValue, to: "end-after-dwell"))
            beginDwellBackgroundTask()
            return
        default:
            endActivityForAudioInterruption()
            return
        }
        setPausedForInterruption(true)
        // An interruption that never posts `.ended` (or whose `.ended` is lost to a
        // suspended process) would leave the pill paused for good. The engine's window
        // is the longest a resume could still happen, so the pause ends there.
        // Batch resolution #803 × #807: the window is now the inactivity setting (#380);
        // Unlimited has none, so the former fixed 10 minutes stands in for it.
        let pauseLimit = WarmEngineTimeout.option().idleTimerInterval ?? 10 * 60
        interruptionPauseTimeout = Task { [weak self] in
            try? await Task.sleep(for: .seconds(pauseLimit))
            guard !Task.isCancelled, let self else { return }
            // #935: a warm engine by now (a dictation, or the app warmed it) unpauses.
            let action = LiveActivityInterruptionPolicy.atPauseTimeout(
                isPaused: self.isPausedForInterruption, hasActivity: self.currentActivity != nil,
                engineWarm: DictationCoordinator.shared.isEngineRunning
            )
            if self.settleOverReadyEnding(action) != nil { return }
            switch action {
            case .resume: self.setPausedForInterruption(false)
            case .end: self.endActivityForAudioInterruption(reason: "interruptionTimeout")
            case .pause, .none: break
            }
        }
    }

    /// A dictation reached recording: the audio is back even if `.ended` never came
    /// (#935). Clear the pause without pushing standby content, since the recording
    /// update follows, so the next return to standby shows the plain pill.
    private func clearPauseForDictation() {
        guard LiveActivityInterruptionPolicy.atDictationStarted(isPaused: isPausedForInterruption) == .resume else { return }
        isPausedForInterruption = false
        interruptionPauseTimeout?.cancel()
        PersistentLog.log(.liveActivityTransition(from: "paused", to: "standby"))
    }

    /// The dictation an interruption cut short failed (#851): end its pill, which
    /// `handleInterruptionBegan()` left to it. The paused standby pill is not a
    /// dictation's and is left alone.
    func endDictationActivityForAudioInterruption() {
        guard [.recording, .transcribing, .processing].contains(currentPhase) else { return }
        endActivityForAudioInterruption()
    }

    /// `.ended`, after the engine's resume was tried: resume the paused pill over a warm
    /// engine, end it over a cold one. Never requests an activity. Returns the log token.
    @discardableResult
    func settleAfterInterruption(engineWarm: Bool) -> String {
        let action = LiveActivityInterruptionPolicy.atEnded(
            isPaused: isPausedForInterruption, hasActivity: currentActivity != nil, engineWarm: engineWarm
        )
        if let token = settleOverReadyEnding(action) { return token }
        switch action {
        case .resume:
            setPausedForInterruption(false)
            return "resumed"
        case .end:
            endActivityForAudioInterruption(reason: "interruptionFailed")
            return "ended"
        case .pause, .none:
            return currentActivity == nil ? "none" : "unchanged"
        }
    }

    /// Whether the `dictusAudioSessionInterrupted` being observed is one
    /// `handleInterruptionBegan()` already answered.
    private func consumeHandledInterruptionNotice() -> Bool {
        guard handledInterruptionNotices > 0 else { return false }
        handledInterruptionNotices -= 1
        return true
    }

    /// Push the standby content with the pause flag. `Activity.update` is allowed from
    /// the background, where `Activity.request` is not.
    private func setPausedForInterruption(_ paused: Bool) {
        guard let activity = currentActivity else { return }
        isPausedForInterruption = paused
        if !paused { interruptionPauseTimeout?.cancel() }
        PersistentLog.log(.liveActivityTransition(from: paused ? "standby" : "paused", to: paused ? "paused" : "standby"))
        // During an alert's window the pause or resume content waits for it (#532 review).
        if holdsBehindAlert() { return }
        // Serialized with the refusal that may follow at once (refs #532): sent from its
        // own task, this standby write could land over the notice and erase it.
        enqueueVoiceNoteUpdate(activity, standbyState, alert: nil, context: paused ? "paused" : "resumed", current: true)
    }
}

// MARK: - The keyboard hand-off's Island (#532)

/// What the hand-off asks of the Island is `PolishHandoffIsland` (PolishHandoffIsland.swift).
extension LiveActivityManager: PolishHandoffIsland {
    /// The keyboard left for a document this dictation can no longer reach while the
    /// generation still runs (#532). The pill stops announcing "processing" and goes
    /// back to its neutral standby, with no "Done" and no notice: whether the text is
    /// typed is not known yet. The document can come back before the insertion gate
    /// runs. The final post then shows the real ending through `endWithResult(…,
    /// afterParking: true)`.
    ///
    /// A voice note alert stays deferred while parked, including one already waiting
    /// (#532 third review): it would ring in the middle of the polish, right before the
    /// refusal alert that may follow. It fires after the final ending's dwell, through
    /// the ordinary return to standby, or through `endParking`.
    func parkAwaitingOutcome() {
        handoffHold.park()
        recoverFromAbandonedStage(label: "awaitingOutcome", firesDeferredAlert: false)
    }

    /// The parked wait ended with no ending to show: the hand-off timed out, was
    /// cancelled or interrupted (`firePendingAlert`), or a newer dictation took the
    /// pill (not: its own return to standby fires the alert, #620 decision 5).
    ///
    /// The alert goes through `presentDeferredVoiceNoteAlert`, so the Immediately
    /// release that usually follows (the hand-off is over) waits for its window.
    func endParking(firePendingAlert: Bool) {
        guard handoffHold.unpark(firesDeferredAlert: firePendingAlert), currentPhase == .standby else { return }
        presentDeferredVoiceNoteAlert(thenEnd: nil)
    }

    /// Fire the voice note alert the hand-off deferred, through the same serialized
    /// update and hold window as an alert fired at once (#620): a ring update sent
    /// during the window is held, so it cannot take the expansion away. An activity
    /// end waiting for a refusal's dwell (`end`), or asked for during the window, is
    /// carried out when the window is over. Returns false when there was no alert.
    @discardableResult
    func presentDeferredVoiceNoteAlert(thenEnd end: HandoffIslandHold.ActivityEnd?) -> Bool {
        guard isEnabled, let activity = currentActivity, let configuration = takePendingVoiceNoteAlert() else {
            return false
        }
        if currentPhase != .standby {
            // The ready of a refusal whose dwell is over.
            PersistentLog.log(.liveActivityTransition(from: currentPhase.rawValue, to: "standby"))
            currentPhase = .standby
            syncStateMachine(to: .standby)
        }
        let window = handoffHold.alertPresented(thenEnd: end)
        if end != nil { beginDwellBackgroundTask() }
        // The window opens once the alert's write returned; a dropped alert closes it at once.
        let settleHold = holdForQueuedAlert()
        enqueueVoiceNoteUpdate(activity, standbyState, alert: configuration,
                               context: "alert-after-handoff") { [weak self] sent in
            settleHold(sent)
            guard let self else { return }
            guard sent else { return self.closeAlertWindow(window) }
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(Self.alertHoldInterval))
                self.closeAlertWindow(window)
            }
        }
        return true
    }

    /// The deferred alert's window is over: carry out the end that waited for it.
    private func closeAlertWindow(_ window: Int) {
        if let end = handoffHold.alertWindowEnded(window) {
            carryOut(end)
        }
    }

    /// End the activity for a reason that had to wait (#532).
    private func carryOut(_ end: HandoffIslandHold.ActivityEnd) {
        switch end {
        case .warmStateReleased:
            endActivityForWarmStateRelease()
        case .interruptionFailed:
            endActivityForAudioInterruption(reason: "interruptionFailed")
        case .audioInterrupted, .mediaServicesReset:
            endActivityForAudioInterruption()
        }
    }

    /// Return to standby after a ready ending's dwell, counted from when its update was
    /// sent: 1 s on a result (fast turnaround for chaining dictations), longer on a
    /// refused insertion the user must see (#532).
    fileprivate func scheduleReadyDwell(_ ending: LiveActivityReadyEnding) {
        autoDismissTask?.cancel()
        autoDismissTask = Task {
            try? await Task.sleep(for: .seconds(ending.displayDuration))
            guard !Task.isCancelled else { return }
            // WHY phase check after sleep: If user started a new recording during the
            // delay, the auto-dismiss must NOT fire -- it would flash DI back to standby
            // mid-recording, causing desync (#42).
            guard currentPhase == .ready else {
                DictusLogger.app.info("Auto-dismiss skipped -- phase changed to \(self.currentPhase.rawValue, privacy: .public)")
                return
            }
            await concludeReadyDwell()
        }
    }

    /// The end of a ready ending's dwell: back to standby, or, when the activity was
    /// asked to end during a refusal's notice (#532), the end of the activity, now that
    /// the notice was read rather than at its arrival.
    ///
    /// A background task held for a deferred end is released by the end itself, once
    /// `activity.end` has returned, not here: the app may not be suspended before that.
    func concludeReadyDwell() async {
        switch handoffHold.dwellEnded() {
        case .returnToStandby:
            // A voice note alert deferred behind the dictation fires with its hold
            // window (#620), so a ring update right behind cannot take its expansion away.
            if !presentDeferredVoiceNoteAlert(thenEnd: nil) {
                await returnToStandby()
            }
            endDwellBackgroundTask()
        case .endActivity(let end):
            // A voice note alert deferred behind the dictation fires first (#620
            // decision 5) and gets its window before the activity ends, whichever end
            // waited. A recording started meanwhile keeps the activity.
            if !presentDeferredVoiceNoteAlert(thenEnd: end) {
                carryOut(end)
            }
        }
    }

    /// The warm engine was released (#106, #380). The activity ends, unless a refused
    /// insertion's notice is on screen, or the alert the hand-off deferred: then it
    /// ends when that is over (#532). The audio is already off either way.
    func warmStateWasReleased() { endUnlessHandoffHolds(.warmStateReleased) }

    /// End the activity now, or, while a refused insertion's notice or the alert the
    /// hand-off deferred is on screen, once that is over (#532). Used by the engine
    /// release and by a media services reset (#1292), whose audio is already gone.
    func endUnlessHandoffHolds(_ end: HandoffIslandHold.ActivityEnd) {
        guard !handoffHold.defersEnd(end, phaseIsReady: currentPhase == .ready) else {
            PersistentLog.log(.liveActivityTransition(from: currentPhase.rawValue, to: "end-deferred"))
            beginDwellBackgroundTask()
            return
        }
        carryOut(end)
    }

    /// An interruption's settlement while a ready ending is on screen, or the alert the
    /// hand-off deferred (#532). A warm resume clears the pause without pushing standby
    /// over the result: the return to standby after its dwell is plain. A cold end waits
    /// for a refusal's dwell or the alert's window. Returns the log token, or nil when
    /// the ordinary settlement applies.
    func settleOverReadyEnding(_ action: LiveActivityInterruptionAction) -> String? {
        switch action {
        case .resume where currentPhase == .ready:
            isPausedForInterruption = false
            interruptionPauseTimeout?.cancel()
            PersistentLog.log(.liveActivityTransition(from: "paused", to: "ready"))
            return "resumed-under-ready"
        case .end where handoffHold.defersEnd(.interruptionFailed, phaseIsReady: currentPhase == .ready):
            PersistentLog.log(.liveActivityTransition(from: currentPhase.rawValue, to: "end-after-dwell"))
            beginDwellBackgroundTask()
            return "ended-after-dwell"
        default:
            return nil
        }
    }

    /// Whether the app holds a background task for a deferred end, including one whose
    /// `activity.end` is in flight. For the tests.
    var holdsDwellBackgroundTask: Bool { dwellBackgroundTask != .invalid || !dwellTasksEnding.isEmpty }

    /// Nothing is owed any more: a recording took the pill, or the activity went away.
    func resetHandoffHold() {
        handoffHold.reset()
        endDwellBackgroundTask()
    }

    private func beginDwellBackgroundTask() {
        guard dwellBackgroundTask == .invalid else { return }
        dwellBackgroundTask = UIApplication.shared.beginBackgroundTask(withName: "dictus.refusalDwell") { [weak self] in
            MainActor.assumeIsolated { self?.expireDwellBackgroundTasks() }
        }
    }

    /// Hand the held task to an activity end: it stays held until that end's
    /// `activity.end` returns, then `finishDwellBackgroundTask` releases exactly it,
    /// whatever was begun for another activity meanwhile.
    fileprivate func takeDwellBackgroundTask() -> UIBackgroundTaskIdentifier {
        let task = dwellBackgroundTask
        dwellBackgroundTask = .invalid
        if task != .invalid { dwellTasksEnding.insert(task) }
        return task
    }

    fileprivate func finishDwellBackgroundTask(_ task: UIBackgroundTaskIdentifier) {
        guard dwellTasksEnding.remove(task) != nil else { return }
        UIApplication.shared.endBackgroundTask(task)
    }

    /// iOS is taking the time back: release everything held, in flight or not.
    private func expireDwellBackgroundTasks() {
        endDwellBackgroundTask()
        for task in dwellTasksEnding { UIApplication.shared.endBackgroundTask(task) }
        dwellTasksEnding.removeAll()
    }

    fileprivate func endDwellBackgroundTask() {
        guard dwellBackgroundTask != .invalid else { return }
        UIApplication.shared.endBackgroundTask(dwellBackgroundTask)
        dwellBackgroundTask = .invalid
    }
}

// MARK: - Ending the activity

/// WHY an extension in this file: the class body is at its length budget (#146), and
/// these read the manager's private state. Moved unchanged by #532, which added the
/// hold's cleanup and the dwell's background task to both.
extension LiveActivityManager {

    /// Tear down the Live Activity because the audio session was interrupted.
    /// Force-syncs internal state before issuing the async `activity.end` so a
    /// concurrent `transitionToRecording` can't resurrect the dead activity.
    func endActivityForAudioInterruption(reason: String = "audioInterrupted") {
        guard let activity = currentActivity else {
            // No activity to end, but reset state in case it was leaked.
            currentPhase = .idle
            syncStateMachine(to: .idle)
            return
        }

        autoDismissTask?.cancel()
        autoDismissTask = nil
        cancelRecordingWatchdog()

        currentActivity = nil
        currentPhase = .idle
        syncStateMachine(to: .idle)
        handoffHold.reset()
        // The dwell's background task, if any, ends once this activity's end returned (#532).
        let dwellTask = takeDwellBackgroundTask()
        PersistentLog.log(.liveActivityEnded(reason: reason))

        Task {
            let finalState = DictusLiveActivityAttributes.ContentState(phase: .failed)
            await activity.end(
                .init(state: finalState, staleDate: nil),
                dismissalPolicy: .immediate
            )
            self.finishDwellBackgroundTask(dwellTask)
            DictusLogger.app.info("Live Activity ended -- audio session interrupted")
        }
    }

    /// Tear down the Live Activity because the warm-state engine was released.
    /// The DI is dismissed gracefully (.standby final state, not .failed) since
    /// nothing actually went wrong — the app simply went idle (issue #106).
    func endActivityForWarmStateRelease() {
        guard let activity = currentActivity else {
            currentPhase = .idle
            syncStateMachine(to: .idle)
            return
        }

        autoDismissTask?.cancel()
        autoDismissTask = nil
        cancelRecordingWatchdog()

        currentActivity = nil
        currentPhase = .idle
        syncStateMachine(to: .idle)
        handoffHold.reset()
        // The dwell's background task, if any, ends once this activity's end returned (#532).
        let dwellTask = takeDwellBackgroundTask()
        PersistentLog.log(.liveActivityEnded(reason: "warmStateReleased"))

        // A voice note ring outlives the engine (#620 decision 4): the activity ends
        // with the ring as its final content and stays until the ready deadline, so
        // "N voice notes ready" is not wiped by an unrelated ten-minute timer. With
        // no ring, the pill goes at once, as before.
        let ring = voiceNoteContent.flatMap { $0.isEmpty ? nil : $0 }
        let policy: ActivityUIDismissalPolicy = ring == nil
            ? .immediate
            : .after(voiceNoteReadyDeadline ?? Date().addingTimeInterval(VoiceNoteIsland.readyLifetime))
        Task {
            var finalState = DictusLiveActivityAttributes.ContentState(phase: .standby, voiceNote: ring)
            finalState.voiceNote?.isAlerting = false
            await activity.end(
                .init(state: finalState, staleDate: nil),
                dismissalPolicy: policy
            )
            self.finishDwellBackgroundTask(dwellTask)
            DictusLogger.app.info("Live Activity ended -- warm state released after idle timeout")
        }
    }
}
