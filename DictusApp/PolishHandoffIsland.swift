// DictusApp/PolishHandoffIsland.swift
// What a keyboard polish hand-off asks of the Live Activity, and the alert a refused
// insertion raises (#532). The manager's side is in LiveActivityManager.swift.
import ActivityKit
import DictusCore
import Foundation

/// What a keyboard polish hand-off asks of the Island. `DictationCoordinator` holds it
/// as a protocol so the hosted tests can read the sequence the hand-off sends (park,
/// then which ending, with or without the alert) without an ActivityKit activity.
@MainActor
protocol PolishHandoffIsland: AnyObject {
    func parkAwaitingOutcome()
    func endParking(firePendingAlert: Bool)
    func endWithResult(preview: String?, ending: LiveActivityReadyEnding, afterParking: Bool)
}

extension LiveActivityManager {

    /// The alert a ready update carries: the not-inserted one for a refused insertion,
    /// none for an ordinary result. One place, so the hand-off tests read what is sent.
    static func alert(for ending: LiveActivityReadyEnding) -> AlertConfiguration? {
        alertSentence(for: ending).map { AlertConfiguration(title: "Dictus", body: $0, sound: .default) }
    }

    /// The body of the alert of a refused insertion (#532): the sentence the expanded island
    /// and the Lock Screen show. The sound is the default, as for voice notes.
    static func alertSentence(for ending: LiveActivityReadyEnding) -> LocalizedStringResource? {
        guard ending.alertsUser else { return nil }
        if ending == .notKept {
            return LocalizedStringResource(
                "Text not inserted, history cleared",
                comment: "Live Activity alert when the keyboard refused to type a dictation and the user has cleared the history since, so the text is deleted. Same sentence as the expanded Dynamic Island (#1441)."
            )
        }
        return LocalizedStringResource(
            "Text kept in Dictus, not inserted",
            comment: "Live Activity alert when the keyboard refused to type a dictation (keyboard dismissed or field left during the polish). The text is waiting in the Dictus app. Same sentence as the expanded Dynamic Island (#532)."
        )
    }

    #if DEBUG
    /// For the hosted tests: runs right before each write sent from the update queue, with
    /// its context, so a test can hold one there. Nil, so without effect, unless a test sets
    /// it. Not in a Release build.
    static var beforeVoiceNoteWriteForTests: ((_ context: String) async -> Void)?
    /// Same, run when an update joins that queue.
    static var voiceNoteUpdateQueuedForTests: ((_ context: String) -> Void)?
    #endif
}
