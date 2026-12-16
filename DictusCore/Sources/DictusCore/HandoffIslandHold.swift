// DictusCore/Sources/DictusCore/HandoffIslandHold.swift
// What the Live Activity still owes a keyboard hand-off between the keyboard's early
// signal and the end of the final ending's dwell (#532, third review).
import Foundation

/// What the Live Activity still owes a keyboard hand-off, which two other parts of the
/// app would otherwise cut short.
///
/// - **The parked pill.** After the keyboard's early signal the pill sits on standby
///   while the hand-off waits for its real ending. Standby is where a voice note's
///   alert normally fires (#620 decision 5), so a batch finishing then would ring in
///   the middle of the polish, and right before the refusal alert that may follow.
///   While parked, voice note alerts stay deferred. They fire after the final
///   ending's dwell, through the ordinary return to standby, or when the wait ends
///   with no ending to show (`unpark(firesDeferredAlert:)`).
/// - **The refusal's dwell.** With the inactivity timeout on Immediately, the end of
///   the hand-off releases the warm engine, and that release ends the activity (#106,
///   #380). It used to end it at once, which took « Non inséré » off the screen as it
///   arrived. The audio still stops at once. The activity now stays for the refusal's
///   dwell and ends when it is over, instead of returning to standby.
///
/// Pure, so the rules are tested on the Mac; `LiveActivityManager` owns one and asks
/// it at each of these moments.
public struct HandoffIslandHold: Equatable, Sendable {

    /// The pill is parked on standby, waiting for the hand-off's real ending.
    public private(set) var isParked = false

    /// The ready phase on screen is a refused insertion's notice.
    public private(set) var isShowingRefusal = false

    /// The warm engine was released during that notice: end the activity when its
    /// dwell is over.
    public private(set) var endsAfterDwell = false

    public init() {}

    /// Whether a voice note alert raised now must wait. The ready phase already makes
    /// it wait (#620 decision 5); parking is the standby that must too.
    public var defersVoiceNoteAlerts: Bool { isParked }

    /// The keyboard's early signal parked the pill.
    public mutating func park() {
        isParked = true
    }

    /// A ready ending reached the Island, from a parked pill or not.
    public mutating func show(_ ending: LiveActivityReadyEnding) {
        isParked = false
        isShowingRefusal = ending == .keptInDictus
        endsAfterDwell = false
    }

    /// The parked wait ended with no ending on the Island: the watchdog, a cancel, an
    /// interruption, a newer dictation, or a final post that found the pill taken.
    ///
    /// Returns whether a deferred voice note alert may fire now: only if the pill was
    /// parked and nothing else takes it. A newer dictation does take it, and the
    /// alert then fires at that dictation's return to standby, as #620 decided.
    public mutating func unpark(firesDeferredAlert: Bool) -> Bool {
        guard isParked else { return false }
        isParked = false
        return firesDeferredAlert
    }

    /// What the warm engine's release does to the activity.
    public enum WarmRelease: Equatable, Sendable {
        /// End it now, as before #532.
        case endNow
        /// Leave it up until the refusal's dwell is over, then end it.
        case endAfterDwell
    }

    /// The warm engine was released. `phaseIsReady` is whether a ready ending is
    /// still on screen: a notice whose dwell is over has nothing left to protect.
    public mutating func warmStateReleased(phaseIsReady: Bool) -> WarmRelease {
        guard phaseIsReady, isShowingRefusal else { return .endNow }
        endsAfterDwell = true
        return .endAfterDwell
    }

    /// What the end of a ready ending's dwell does.
    public enum DwellEnd: Equatable, Sendable {
        /// The ordinary path: back to the standby pill.
        case returnToStandby
        /// The engine was released during the notice: end the activity, so no warm
        /// standby pill claims an engine that is asleep.
        case endActivity
    }

    /// The ready ending's dwell is over.
    public mutating func dwellEnded() -> DwellEnd {
        let end: DwellEnd = endsAfterDwell ? .endActivity : .returnToStandby
        isShowingRefusal = false
        endsAfterDwell = false
        return end
    }

    /// A new recording took the pill, or the activity went away: nothing is owed. A
    /// recording restarts the engine, so a release that was waiting on the dwell no
    /// longer applies.
    public mutating func reset() {
        self = HandoffIslandHold()
    }
}
