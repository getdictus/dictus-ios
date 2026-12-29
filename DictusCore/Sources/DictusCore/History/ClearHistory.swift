// DictusCore/Sources/DictusCore/History/ClearHistory.swift
// What Settings' "Clear history" deletes (#906): the history and the polish journal.
import Foundation

/// The two stores on the device that hold what the user dictated, and the one call
/// that empties both.
///
/// WHY both: the confirmation promises that every transcription saved on this
/// device will be deleted. The history is one such store. The polish journal
/// (`PolishEventStore`) is the other: since #747 it keeps the raw, vocabulary-
/// corrected and polished text of every dictation for seven days, Pro or not.
/// Emptying only the history left that sentence false.
@MainActor
public enum ClearHistory {

    /// Whether the row has anything to delete. It stays available while either
    /// store holds something, so a user with no history but a journal (anyone
    /// without Dictus Pro who dictated this week) still has a visible way to clear it.
    public static func hasSomethingToDelete(history: TranscriptionHistoryStore,
                                            journalURL: URL? = PolishEventStore.fileURL) -> Bool {
        guard history.isEmpty else { return true }
        guard let journalURL else { return false }
        return PolishEventStore.hasEntries(at: journalURL)
    }

    /// Whether the App Group holds the text of a keyboard dictation that was not typed (#933):
    /// waiting for the user, still being polished, or handed to a keyboard that never took it.
    public static func hasUntypedText(in defaults: UserDefaults = AppGroup.defaults) -> Bool {
        RecoveredTranscriptionChannel.current(in: defaults) != nil
            || PendingDictationChannel.current(in: defaults) != nil
            || UnclaimedHandoff.waitingRaw(in: defaults) != nil
    }

    /// Delete those texts. The last step takes what the first may have moved there.
    public static func deleteUntypedText(in defaults: UserDefaults = AppGroup.defaults,
                                         container: URL? = AppGroup.containerURL) {
        UnclaimedHandoff.withdraw(in: defaults)
        PendingDictationChannel.discard(in: defaults, container: container)
        RecoveredTranscriptionChannel.clear(in: defaults)
    }

    /// What a clear that emptied the history did.
    public struct Outcome {
        /// The voice notes taken out of the keyboard, for the log.
        public let withdrawnFromKeyboard: [UUID]
        /// False when the polish journal could not be emptied: the history is gone, the
        /// last seven days of dictated text are not, and the row stays to ask again.
        public let journalCleared: Bool
    }

    /// Empty the history, the voice notes it came from (#1278) and the polish journal.
    ///
    /// When the history cannot be cleared it throws and the journal stays too, so asking
    /// again does all of it.
    @discardableResult
    public static func run(ledger: VoiceNoteLedger,
                           journalURL: URL? = PolishEventStore.fileURL) throws -> Outcome {
        let withdrawn = try ledger.clearHistory()
        return Outcome(withdrawnFromKeyboard: withdrawn,
                       journalCleared: journalURL.map(PolishEventStore.clear(at:)) ?? true)
    }
}
