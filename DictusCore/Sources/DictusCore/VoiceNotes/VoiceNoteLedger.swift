// DictusCore/Sources/DictusCore/VoiceNotes/VoiceNoteLedger.swift
// The one place a voice note is saved to History, and the one place History is deleted from (#1278).
import Foundation

/// Why a deletion from History did not happen. Nothing was removed from History, so the
/// record is still there to try again from. "Clear history" only throws the first.
public enum HistoryDeletionError: Error, Equatable {
    /// The voice note queue could not be written, so the note could come back.
    case queueNotWritten
    /// The keyboard's copy of the transcript could not be removed.
    case keyboardNotCleared
    /// The history file could not be written.
    case historyNotWritten
}

/// The three places a finished voice note lives, changed together: the queue, History and
/// the keyboard's deliveries.
///
/// ### Why one type
///
/// A note is saved to History, then leaves the queue. When that second write fails, the
/// queue on disk still holds the note, and the next launch transcribes it again: deleting
/// its History record alone brings it back. So a deletion removes the note from the queue
/// first, then from the keyboard, and keeps the record when it cannot.
///
/// The other way round, a note leaves the queue only once its record is in the history
/// **file**. Until then the queue keeps the transcript, as it does when History is off.
///
/// ### Why every method is synchronous
///
/// Saving and deleting must not interleave: a deletion that ran between the processor's
/// "is the note still queued?" and its save would be undone by that save. On the main actor,
/// work can only interleave at an `await`. These methods have none, so each one runs whole,
/// and the main actor is the lock both sides share. **Do not make any of them `async`.**
/// Decoding and transcription stay outside, in `VoiceNoteProcessor`.
@MainActor
public struct VoiceNoteLedger {

    /// What saving a finished note did.
    public struct Completion {
        /// What was kept and offered to the keyboard. Not the new transcript when History
        /// already held this note: a second transcription can read it differently.
        public let record: TranscriptionRecord
        /// Whether the history file holds the transcript. When it does not, the queue keeps it.
        public let savedToHistory: Bool
        /// Notes the queue's cap pushed out, that the keyboard was offering.
        public let withdrawnFromKeyboard: [UUID]
        /// Nil when the keyboard was offered the note.
        public let keyboardError: Error?
    }

    let queue: VoiceNoteQueueStore
    let history: TranscriptionHistoryStore
    /// Nil when the App Group container is unreachable.
    let deliveries: VoiceNoteKeyboardDeliveryStore?

    /// Called inside `complete`, between the membership check and the save, and inside
    /// `clearHistory`, between emptying the queue and the rest: the points where the tests try
    /// to make the other side run.
    var midOperation: (() -> Void)?

    public init(queue: VoiceNoteQueueStore, history: TranscriptionHistoryStore,
                deliveries: VoiceNoteKeyboardDeliveryStore?) {
        self.queue = queue
        self.history = history
        self.deliveries = deliveries
    }

    /// The stores of this process.
    public static var shared: VoiceNoteLedger {
        VoiceNoteLedger(queue: .shared, history: .shared, deliveries: .appGroup)
    }

    // MARK: - Saving

    /// Save a transcribed note to History, take it out of the queue, offer it to the keyboard.
    ///
    /// Returns nil, having done nothing, when the queue no longer holds the note: the user
    /// deleted it while it was being transcribed.
    ///
    /// The keyboard comes last, once the transcript is in History or the queue, so it can
    /// never hold the only copy (#637).
    public func complete(_ record: TranscriptionRecord, now: Date = Date()) -> Completion? {
        guard queue.queue.note(id: record.id) != nil else { return nil }
        midOperation?()
        let saved = history.saveToFile(record)
        let kept = saved ?? record
        var evicted: [UUID] = []
        queue.mutate {
            evicted = $0.complete(record.id, transcript: record.text, language: record.language,
                                  languageWasAssumed: record.languageWasAssumed, savedToHistory: saved != nil)
        }
        // History off: the queue's cap may have pushed an older transcript out, and the
        // keyboard must not keep offering it (#639, decision C).
        let withdrawn = deliveries?.withdrawPublished(evicted) ?? []
        return Completion(record: kept, savedToHistory: saved != nil, withdrawnFromKeyboard: withdrawn,
                          keyboardError: offerToKeyboard(kept, now: now))
    }

    private func offerToKeyboard(_ record: TranscriptionRecord, now: Date) -> Error? {
        guard let deliveries else { return CocoaError(.fileNoSuchFile) }
        do {
            try deliveries.publish(VoiceNoteKeyboardDelivery(
                id: record.id, transcript: record.text, sharedAt: record.createdAt, transcribedAt: now,
                language: record.language, durationSeconds: record.durationSeconds
            ))
            return nil
        } catch {
            return error
        }
    }

    // MARK: - Deleting

    /// Delete one History record, with the voice note it came from if it is one.
    /// Returns the notes taken out of the keyboard, for the log.
    @discardableResult
    public func deleteFromHistory(_ id: UUID) throws -> [UUID] {
        let withdrawn = try removeEverywhereButHistory([id])
        guard history.delete(id: id) else { throw HistoryDeletionError.historyNotWritten }
        return withdrawn
    }

    /// Delete every History record and every voice note, whatever its state (#1448).
    /// Returns the notes taken out of the keyboard, for the log, and what is left.
    ///
    /// It empties each place and follows no list of notes: a failed one, a waiting one or one
    /// still in the inbox is in no History, and none is when History is off.
    ///
    /// The queue goes first: while a note is in it, the note can be transcribed again. When it
    /// cannot be written this throws, and nothing was deleted. After that every place is
    /// tried, whatever became of the others, and clearing again finishes the work.
    @discardableResult
    public func clearHistory(now: Date = Date()) throws -> (withdrawn: [UUID], left: [ClearHistory.Place]) {
        guard queue.forgetAll() else { throw HistoryDeletionError.queueNotWritten }
        midOperation?()
        var left = queue.clearFiles(now: now)
        let offered = deliveries?.allDeliveries().map(\.id) ?? []
        if let deliveries, !deliveries.clear() { left.append(.keyboard) }
        let stillOffered = Set(deliveries?.allDeliveries().map(\.id) ?? [])
        if !history.clear() { left.append(.history) }
        return (offered.filter { !stillOffered.contains($0) }, left)
    }

    /// Whether a voice note, or its text, is left anywhere but in History. A place that cannot
    /// be looked into counts: nobody can say it is empty.
    func hasVoiceNoteToClear(now: Date) -> Bool {
        queue.hasSomethingToClear(now: now) || deliveries?.hasSomethingToClear() == true
    }

    /// The part of a deletion that comes before History, whose record is what a retry
    /// starts from. Returns the notes the keyboard was offering.
    private func removeEverywhereButHistory(_ ids: Set<UUID>) throws -> [UUID] {
        guard queue.forget(ids) else { throw HistoryDeletionError.queueNotWritten }
        guard let deliveries else { return [] }
        return try ids.filter {
            switch deliveries.withdrawChecked($0) {
            case .removed: return true
            case .absent: return false
            case .failed: throw HistoryDeletionError.keyboardNotCleared
            }
        }
    }
}
