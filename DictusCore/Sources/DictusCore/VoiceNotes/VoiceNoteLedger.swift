// DictusCore/Sources/DictusCore/VoiceNotes/VoiceNoteLedger.swift
// The one place a voice note is saved to History, and the one place History is deleted from (#1278).
import Foundation

/// Why a deletion from History did not happen. Nothing was removed from History.
public enum HistoryDeletionError: Error, Equatable {
    /// The voice note queue could not be written, so the note could come back.
    case queueNotWritten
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
/// first, and keeps the record when it cannot.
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
        /// Whether History holds the transcript. When it does not, the queue keeps it.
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
    /// `clearHistory`, between reading the records and removing them: the points where the
    /// tests try to make the other side run.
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
        let saved = history.append(record) != nil
        var evicted: [UUID] = []
        queue.mutate {
            evicted = $0.complete(record.id, transcript: record.text, language: record.language,
                                  languageWasAssumed: record.languageWasAssumed, savedToHistory: saved)
        }
        // History off: the queue's cap may have pushed an older transcript out, and the
        // keyboard must not keep offering it (#639, decision C).
        let withdrawn = deliveries?.withdrawPublished(evicted) ?? []
        return Completion(savedToHistory: saved, withdrawnFromKeyboard: withdrawn,
                          keyboardError: offerToKeyboard(record, now: now))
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
        guard queue.forget([id]) else { throw HistoryDeletionError.queueNotWritten }
        guard history.delete(id: id) else { throw HistoryDeletionError.historyNotWritten }
        return deliveries?.withdrawPublished([id]) ?? []
    }

    /// Delete every History record, with the voice notes they came from.
    /// Returns the notes taken out of the keyboard, for the log.
    ///
    /// The records are read here and not taken from the caller: a screen's copy can miss a
    /// note saved since it was drawn, and that one would come back.
    @discardableResult
    public func clearHistory() throws -> [UUID] {
        let ids = history.currentIDs()
        midOperation?()
        guard queue.forget(ids) else { throw HistoryDeletionError.queueNotWritten }
        guard history.clear() else { throw HistoryDeletionError.historyNotWritten }
        return deliveries?.withdrawPublished(Array(ids)) ?? []
    }
}
