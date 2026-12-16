// DictusCore/Sources/DictusCore/LiveActivityReadyEnding.swift
// What the Live Activity's `.ready` says about a dictation, and for how long (#532).
// Testable in isolation -- no ActivityKit dependency.

import Foundation

/// How a finished dictation shows on the Dynamic Island and the Lock Screen.
///
/// WHY THIS EXISTS: until #532 every keyboard dictation ended on the same one-second
/// green "Done", whether the document received the text or the keyboard refused it.
/// Measured on device 2026-09-08 (app 1.8.2 (30)): eighteen dictations `inserted`, one
/// `refused-with-text` after the user dismissed the keyboard during a 3.5 s polish. The
/// refused one got the same success flash, on an Island the user was not watching, and
/// they had to tap it to find out where their text had gone. The app already knew which
/// ending it was since #495 (`PolishedTextChannel.Ending`); the Island was the one
/// surface that did not.
///
/// WHY STILL `.ready` AND NOT A NEW PHASE: nothing failed. The polish succeeded and the
/// text is on DictusApp's card. A phase would also have to be added to the #42 state
/// machine, the #620 render owner and every switch in the widget, for a state that only
/// differs from `.ready` in its words and its dwell. One optional field on the `.ready`
/// content carries it instead.
///
/// WHY A NOTICE AND NOT AN ERROR (#313's axis): something the user asked for did not
/// happen, so green "Done" is wrong, but nothing is lost and nothing needs retrying, so
/// red is wrong too. The widget draws it in grey, like the keyboard's own messages.
public enum LiveActivityReadyEnding: String, Equatable, Sendable {
    /// The dictation ended the ordinary way: typed into the document, or finished in
    /// the app. The one-second success flash, exactly as before #532.
    case result
    /// The keyboard produced the text and refused to type it (#391). It is on
    /// DictusApp's card (#495) and in the keyboard's banner (#860); the Island says so.
    case keptInDictus

    /// The ending a keyboard hand-off reports.
    ///
    /// Only `.refused` becomes `keptInDictus`. `.inserted` is the case the one-second
    /// flash is tuned for. `.nothing` keeps the flash too: it is an armed mode that
    /// produced nothing, which the keyboard explains in its own toolbar. The keyboard
    /// leaving for another document mid-generation is not a `.nothing` any more: it has
    /// its own signal, `polishDisplayConcluded`, shown through `atDisplayConcluded`.
    public init(handoff ending: PolishedTextChannel.Ending) {
        switch ending {
        case .refused:
            self = .keptInDictus
        case .inserted, .nothing:
            self = .result
        }
    }

    /// How long `.ready` stays on screen before the activity returns to standby.
    ///
    /// `result` keeps its one second: it is tuned for chaining dictations, and #532 must
    /// not change it. `keptInDictus` stays four seconds. The user is elsewhere by
    /// definition of this ending (they dismissed the keyboard or left the field), so a
    /// one-second flash goes unseen, and the failure path's 3 s is already the
    /// shortest this app considers readable. Four is a choice, not a measurement. It
    /// costs nothing to chaining: the state machine lets a new recording start from
    /// `.ready`, and the auto-dismiss checks the phase before it fires (#42).
    public var displayDuration: TimeInterval {
        switch self {
        case .result:
            return 1
        case .keptInDictus:
            return 4
        }
    }

    /// The update that shows this ending carries a Live Activity alert, so the system
    /// expands the island by itself (and lights the Lock Screen) without a long press.
    ///
    /// WHY (#532 review): the compact pill has room for one fact, « Non inséré ». The
    /// other, that the text is in Dictus, needs the expanded island, and the user is
    /// by definition in another app. The alert is the only way to show the expanded
    /// layout unasked; voice notes use the same one for the same reason (#620). An
    /// ordinary result never alerts: it is a one-second flash tuned for chaining.
    public var alertsUser: Bool {
        self == .keptInDictus
    }

    /// The ending a keyboard hand-off's final post shows on the Island, or nil to leave
    /// the Island alone.
    ///
    /// Nil once the display was concluded early (`polishDisplayConcluded`, #532): the
    /// keyboard had already left for a document this dictation cannot reach, and the
    /// Island showed `keptInDictus` then. The final post still updates the card, the
    /// history and the log, but a second notice — or a "Done" for the rare document
    /// that becomes reachable again — would replay a dictation the Island has moved on
    /// from, from a phase the state machine does not allow it to leave that way.
    public static func atFinish(_ ending: PolishedTextChannel.Ending,
                                displayConcluded: Bool) -> LiveActivityReadyEnding? {
        displayConcluded ? nil : LiveActivityReadyEnding(handoff: ending)
    }

    /// What the Island shows when the keyboard concludes the display early (#532).
    ///
    /// `keptInDictus`, before the generation returns: the keyboard is in a document
    /// this dictation can no longer reach, so the insertion gate will refuse it, and
    /// the raw is already on DictusApp's card — the polished text replaces it there
    /// when the final post arrives. Waiting for that post would leave the Island on
    /// "processing" for seconds after the keyboard went back to a normal keyboard,
    /// which is the #352 defect the early signal exists to end.
    public static let atDisplayConcluded: LiveActivityReadyEnding = .keptInDictus

    /// The value of `ContentState.notInserted` for this ending. Nil rather than false
    /// on the ordinary ending, so the content a `.result` sends is byte-for-byte the one
    /// it sent before #532.
    public var notInsertedFlag: Bool? {
        self == .keptInDictus ? true : nil
    }
}
