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
/// - **The refusal's dwell.** Two things end the activity outright, and either could
///   take « Non inséré » off the screen as it arrived:
///   - With the inactivity timeout on Immediately, the end of the hand-off releases
///     the warm engine, and that release ends the activity (#106, #380).
///   - An audio interruption that paused the pill ends it when the engine comes back
///     cold (#353), and one that begins over the notice ends it at once.
///
///   The audio side still happens at once. The activity now stays for the refusal's
///   dwell, then ends instead of returning to standby.
/// - **The deferred alert's window.** A voice note alert the hand-off held back fires
///   either after the refusal's dwell, before a deferred end, or when the wait ends
///   with no ending (watchdog, cancel). It fires through the same serialized update and
///   hold window as an alert fired at once (#620), and an end asked for meanwhile, such
///   as the Immediately release that follows a watchdog, waits for that window.
///
/// Pure, so the rules are tested on the Mac; `LiveActivityManager` owns one and asks
/// it at each of these moments.
public struct HandoffIslandHold: Equatable, Sendable {

    /// The pill is parked on standby, waiting for the hand-off's real ending.
    public private(set) var isParked = false

    /// The ready phase on screen is a refused insertion's notice.
    public private(set) var isShowingRefusal = false

    /// What ended the activity during that notice, to be carried out when its dwell
    /// is over. Nil when nothing did.
    public private(set) var deferredEnd: ActivityEnd?

    /// A voice note alert the hand-off deferred is on screen, in its hold window.
    public private(set) var isPresentingAlert = false

    /// Which alert window is open, so the end of an older one closes nothing.
    public private(set) var alertWindow = 0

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
        deferredEnd = nil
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

    /// What asks for the activity to end.
    public enum ActivityEnd: Equatable, Sendable {
        /// The warm engine was released (#106, #380).
        case warmStateReleased
        /// An audio interruption ended over a cold engine (#353).
        case interruptionFailed
        /// An audio interruption began over the ready ending (#353).
        case audioInterrupted
        /// A media services reset must dismiss even a voice note ring (#1292).
        case mediaServicesReset
    }

    /// Something asks for the activity to end. Returns true when the end must wait for
    /// the refusal's dwell, false to end it now as before #532. `phaseIsReady` is
    /// whether a ready ending is still on screen: a notice whose dwell is over has
    /// nothing left to protect. The first request wins unless a reset supersedes a
    /// warm release, which would otherwise keep the ring on the Lock Screen.
    public mutating func defersEnd(_ end: ActivityEnd, phaseIsReady: Bool) -> Bool {
        guard (phaseIsReady && isShowingRefusal) || isPresentingAlert else { return false }
        if deferredEnd == nil || (deferredEnd == .warmStateReleased && end == .mediaServicesReset) {
            deferredEnd = end
        }
        return true
    }

    /// What the end of a ready ending's dwell does.
    public enum DwellEnd: Equatable, Sendable {
        /// The ordinary path: back to the standby pill.
        case returnToStandby
        /// The activity was asked to end during the notice: end it now that the notice
        /// was read, so no standby pill claims an engine that is asleep.
        case endActivity(ActivityEnd)
    }

    /// The ready ending's dwell is over.
    public mutating func dwellEnded() -> DwellEnd {
        let end: DwellEnd = deferredEnd.map { .endActivity($0) } ?? .returnToStandby
        isShowingRefusal = false
        deferredEnd = nil
        return end
    }

    /// The deferred voice note alert fired. `end` is the end that was waiting for the
    /// refusal's dwell, if any: it now waits for the alert's window instead. Returns the
    /// window's number, to hand back to `alertWindowEnded(_:)`.
    public mutating func alertPresented(thenEnd end: ActivityEnd?) -> Int {
        isPresentingAlert = true
        deferredEnd = deferredEnd ?? end
        alertWindow += 1
        return alertWindow
    }

    /// The alert's window is over. Returns the end to carry out now, if one was asked
    /// for during the window or before it. Nil for a window that is no longer the open
    /// one: a recording took the pill, or a later alert opened its own.
    public mutating func alertWindowEnded(_ window: Int) -> ActivityEnd? {
        guard isPresentingAlert, window == alertWindow else { return nil }
        isPresentingAlert = false
        defer { deferredEnd = nil }
        return deferredEnd
    }

    /// A new recording took the pill, or the activity went away: nothing is owed. A
    /// recording restarts the engine, so a release that was waiting on the dwell no
    /// longer applies.
    public mutating func reset() {
        let window = alertWindow
        self = HandoffIslandHold()
        alertWindow = window
    }
}
