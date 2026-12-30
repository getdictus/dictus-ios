// DictusCore/Sources/DictusCore/History/ClearHistory.swift
// What Settings' "Clear history" deletes: the history, the polish journal (#906), and the
// dictated text DictusApp and the keyboard share (#1441).
import Foundation

/// Everything on the device that holds what the user dictated or shared, and the one call that
/// empties it.
///
/// WHY more than the history: the confirmation promises that every transcription saved on this
/// device will be deleted. The history is one place. The polish journal (`PolishEventStore`) is
/// another: since #747 it keeps the raw, vocabulary-corrected and polished text of every
/// dictation for seven days, Pro or not. The voice notes are the third (#1448): text and audio,
/// most of them never in the history.
@MainActor
public enum ClearHistory {

    /// Where a clear can leave something. The names go to the log.
    public enum Place: String, Sendable {
        case audio, inbox, keyboard, history, journal
    }

    /// Whether the row has anything to delete. It stays available while any place holds
    /// something, so a user with no history but a journal (anyone without Dictus Pro who
    /// dictated this week) still has a visible way to clear it.
    public static func hasSomethingToDelete(ledger: VoiceNoteLedger,
                                            journalURL: URL? = PolishEventStore.fileURL,
                                            now: Date = Date()) -> Bool {
        guard !ledger.history.hasSomethingToClear, !ledger.hasVoiceNoteToClear(now: now) else { return true }
        guard let journalURL else { return false }
        return PolishEventStore.hasEntries(at: journalURL)
    }

    /// What a clear did.
    public struct Outcome {
        /// The voice notes taken out of the keyboard, for the log.
        public let withdrawnFromKeyboard: [UUID]
        /// What could not be deleted, or not be looked into. The rest is gone, and the row
        /// stays to ask again.
        public let left: [Place]
    }

    /// Empty the history, the voice notes (#1278, #1448), the dictated text shared with the
    /// keyboard (#1441) and the polish journal.
    ///
    /// When the voice note queue cannot be written it throws and nothing is deleted, so asking
    /// again does all of it.
    @discardableResult
    public static func run(ledger: VoiceNoteLedger,
                           journalURL: URL? = PolishEventStore.fileURL,
                           defaults: UserDefaults = AppGroup.defaults,
                           now: Date = Date()) throws -> Outcome {
        let cleared = try ledger.clearHistory(now: now)
        var left = cleared.left
        // Before the journal: the keyboard may write a line at this very moment, and only its
        // number tells that it is from before the clear.
        deleteDictatedText(in: defaults)
        if let journalURL, !PolishEventStore.clear(at: journalURL) { left.append(.journal) }
        return Outcome(withdrawnFromKeyboard: cleared.withdrawn, left: left)
    }

    // MARK: - The dictated text shared with the keyboard (#1441)

    /// The number a dictation handed over now carries, nil before the first clear: nothing is
    /// written then, and an absent number reads as 0.
    public nonisolated static func currentNumber(in defaults: UserDefaults = AppGroup.defaults) -> Int? {
        let number = defaults.integer(forKey: SharedKeys.clearNumber)
        return number > 0 ? number : nil
    }

    /// Whether a text was handed over before the last clear. It is neither offered, shown nor
    /// kept; one on its way to the keyboard is typed first, once.
    public nonisolated static func isFromBeforeAClear(_ number: Int?,
                                                      in defaults: UserDefaults = AppGroup.defaults) -> Bool {
        (number ?? 0) < defaults.integer(forKey: SharedKeys.clearNumber)
    }

    /// Whether the App Group holds the text of a dictation: typed, refused, still being
    /// polished, or never taken. One a clear has left to the keyboard is not counted: nothing
    /// more can be done about it.
    public static func hasDictatedText(in defaults: UserDefaults = AppGroup.defaults) -> Bool {
        if RecoveredTranscriptionChannel.current(in: defaults) != nil { return true }
        if let pending = PendingDictationChannel.current(in: defaults),
           !isFromBeforeAClear(pending.clearNumber, in: defaults) { return true }
        if PolishedTextChannel.read(from: defaults) != .nothing,
           !isFromBeforeAClear(PolishedTextChannel.clearNumber(in: defaults), in: defaults) { return true }
        return UnclaimedHandoff.holdsText(in: defaults)
            && !isFromBeforeAClear(UnclaimedHandoff.clearNumber(in: defaults), in: defaults)
    }

    /// Delete those texts, except one on its way to the keyboard, which goes once it is over.
    ///
    /// The number moves first and is on disk before anything goes: DictusApp can die right
    /// after, and its next launch finishes the work.
    public static func deleteDictatedText(in defaults: UserDefaults = AppGroup.defaults, now: SharedInstant = .now) {
        defaults.set(defaults.integer(forKey: SharedKeys.clearNumber) + 1, forKey: SharedKeys.clearNumber)
        defaults.synchronize()
        deleteTextFromBeforeAClear(in: defaults, now: now)
    }

    /// Delete what the App Group still holds from before the last clear, except a dictation a
    /// keyboard may still type.
    ///
    /// Only DictusApp calls it, and it writes the number: a keyboard that reads the number
    /// late can write an old text, never keep one.
    ///
    /// - Returns: in how many seconds to call it again, nil when nothing is left.
    @discardableResult
    public static func deleteTextFromBeforeAClear(in defaults: UserDefaults = AppGroup.defaults,
                                                  now: SharedInstant = .now) -> TimeInterval? {
        if defaults.string(forKey: SharedKeys.recoveredTranscription) != nil,
           isFromBeforeAClear(RecoveredTranscriptionChannel.clearNumber(in: defaults), in: defaults) {
            RecoveredTranscriptionChannel.clear(in: defaults)
        }
        if PolishedTextChannel.read(from: defaults) != .nothing,
           isFromBeforeAClear(PolishedTextChannel.clearNumber(in: defaults), in: defaults) {
            PolishedTextChannel.clear(in: defaults)
        }
        var next: TimeInterval?
        if UnclaimedHandoff.holdsText(in: defaults),
           isFromBeforeAClear(UnclaimedHandoff.clearNumber(in: defaults), in: defaults) {
            // No keyboard ever types the engine's own text.
            defaults.removeObject(forKey: SharedKeys.lastTranscriptionEngineRaw)
            next = UnclaimedHandoff.timeLeft(in: defaults, now: now)
            if next == nil { UnclaimedHandoff.remove(in: defaults) }
        }
        if let pending = PendingDictationChannel.current(in: defaults),
           isFromBeforeAClear(pending.clearNumber, in: defaults) {
            let left = pending.timeLeftAfterAClear(now: now)
            if left == nil { PendingDictationChannel.clear(in: defaults) }
            next = [next, left].compactMap { $0 }.min()
        }
        return next
    }
}
