// DictusCore/Sources/DictusCore/VoiceNotes/VoiceNoteQueueStore.swift
// The voice note queue on disk: one JSON file, DictusApp its only writer (#620).
import Foundation
import Combine

/// The persisted queue.
///
/// The shape `TranscriptionHistoryStore` had until it gained a second writer (#1056):
/// one small JSON file, read once, rewritten whole and atomically on every change, by
/// one process.
/// The share extension never writes it — see `VoiceNoteInbox`.
///
/// ### The queue survives the process
///
/// A note shared while DictusApp was suspended waits in the inbox; a note being
/// transcribed when iOS killed the app is `.transcribing` on disk. Both are picked
/// up the next time the app runs (`ingestInbox`, `VoiceNoteQueue.recoverInterrupted`),
/// which is #620's cold path: the queue starts when Dictus opens.
@MainActor
public final class VoiceNoteQueueStore: ObservableObject {

    public static let shared = VoiceNoteQueueStore(storage: VoiceNoteStorage.appGroup)

    @Published public private(set) var queue: VoiceNoteQueue

    public let storage: VoiceNoteStorage?

    /// Whether the last write failed, so `queue.json` may still hold notes `queue` dropped.
    private var hasUnwrittenChanges = false

    public init(storage: VoiceNoteStorage?) {
        self.storage = storage
        var loaded = Self.read(from: storage?.queueFile)
        loaded.recoverInterrupted()
        self.queue = loaded
    }

    /// Move whatever the share extension dropped into the queue. Returns the notes
    /// that were added, so the caller can tell a new arrival from a quiet launch.
    @discardableResult
    public func ingestInbox(now: Date = Date()) -> [VoiceNote] {
        guard let storage else { return [] }
        let arrived = VoiceNoteInbox.ingest(storage: storage, now: now)
        guard !arrived.isEmpty else { return [] }
        queue.add(arrived)
        // Only a note the queue holds on disk is acknowledged to the extension. If the
        // write fails, the sidecars stay and the next ingest takes the notes up again.
        guard persist(queue) else { return [] }
        VoiceNoteInbox.acknowledge(arrived, storage: storage)
        return arrived
    }

    /// Change the queue and write it.
    public func mutate(_ change: (inout VoiceNoteQueue) -> Void) {
        change(&queue)
        // Sweep only what the queue on disk no longer references: after a failed
        // write the previous `queue.json` still points at audio the in-memory queue
        // dropped, and deleting it would lose a note on the next launch.
        guard persist(queue) else { return }
        sweepUnreferencedAudio()
    }

    /// Make sure none of these notes can be transcribed again, whatever their state: the
    /// half of a History deletion that belongs to the queue (#1278).
    ///
    /// A note saved to History has left `queue`, but not `queue.json` when that write
    /// failed, and the next launch would transcribe it again. Its inbox sidecar can be in
    /// the same position, if the write that failed was the one that took it in.
    ///
    /// Returns false when a file could not be changed. The note can then still come back,
    /// so the caller keeps the History record. Notes neither the queue nor the disk holds
    /// write nothing, so deleting a dictation never depends on the queue.
    func forget(_ ids: Set<UUID>) -> Bool {
        // Nothing to forget can always be done, even with a queue that cannot be read: a
        // clear with only the polish journal left must reach the journal.
        guard !ids.isEmpty else { return true }
        var remaining = queue
        ids.forEach { remaining.remove($0) }
        guard let storage else {
            queue = remaining
            return true
        }
        if remaining != queue || hasUnwrittenChanges {
            if persist(remaining) {
                queue = remaining
                sweepUnreferencedAudio()
            } else if remaining != queue || queueFileMayHold(ids) {
                return false
            }
        }
        return VoiceNoteInbox.discard(ids, storage: storage)
    }

    // MARK: - "Clear history" (#1448)

    /// Whether the queue, its audio or the inbox holds, or may hold, something to delete.
    func hasSomethingToClear(now: Date) -> Bool {
        if !queue.notes.isEmpty { return true }
        guard let storage else { return false }
        return queueFileMayHoldANote
            || FileManager.default.itemsChecked(in: storage.audioDirectory)?.isEmpty != true
            || VoiceNoteInbox.hasSomethingToClear(storage: storage, now: now)
    }

    /// Forget every note, whatever its state. The one being transcribed is dropped when its
    /// run ends, as it no longer finds it here.
    ///
    /// Returns false, having changed nothing, when `queue.json` could not be written. It is
    /// not written when it holds no note, so a clear with none never depends on it.
    func forgetAll() -> Bool {
        if !queue.notes.isEmpty || queueFileMayHoldANote {
            guard storage == nil || persist(VoiceNoteQueue()) else { return false }
        }
        queue = VoiceNoteQueue()
        return true
    }

    /// Delete the audio and the inbox, once `forgetAll` emptied the queue. Returns what is left.
    func clearFiles(now: Date) -> [ClearHistory.Place] {
        guard let storage else { return [] }
        var left: [ClearHistory.Place] = []
        if !FileManager.default.emptyChecked(storage.audioDirectory) { left.append(.audio) }
        if !VoiceNoteInbox.clear(storage: storage, now: now) { left.append(.inbox) }
        return left
    }

    /// A file that is there but cannot be read, or not understood, may hold the text of a note.
    private var queueFileMayHoldANote: Bool {
        guard let url = storage?.queueFile else { return false }
        if FileManager.default.isUnreadable(url) { return true }
        guard let data = try? Data(contentsOf: url) else { return false }
        return (try? JSONDecoder.voiceNotes.decode([VoiceNote].self, from: data))?.isEmpty != true
    }

    // MARK: - One note

    /// Delete a note and its audio, whatever its state — except the one being
    /// transcribed, which the processor owns until it hands it back.
    public func delete(_ id: UUID) {
        guard queue.note(id: id).map({ note in
            if case .transcribing = note.state { return false } else { return true }
        }) ?? false else { return }
        mutate { $0.remove(id) }
    }

    /// The decoded-audio file a note points at.
    public func audioURL(for note: VoiceNote) -> URL? {
        storage?.audioURL(for: note)
    }

    // MARK: - Disk

    /// Write `queue`, and remember whether the file is behind.
    private func persist(_ queue: VoiceNoteQueue) -> Bool {
        guard let url = storage?.queueFile else { return false }
        do {
            let data = try JSONEncoder.voiceNotes.encode(queue.notes)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: url, options: .atomic)
            hasUnwrittenChanges = false
            return true
        } catch {
            hasUnwrittenChanges = true
            return false
        }
    }

    /// Whether the next launch could read one of these notes from `queue.json`. A file
    /// that is there but cannot be read now might be readable then.
    private func queueFileMayHold(_ ids: Set<UUID>) -> Bool {
        guard let url = storage?.queueFile else { return false }
        return FileManager.default.isUnreadable(url) || Self.read(from: url).notes.contains { ids.contains($0.id) }
    }

    static func read(from url: URL?) -> VoiceNoteQueue {
        guard let url, let data = try? Data(contentsOf: url),
              let notes = try? JSONDecoder.voiceNotes.decode([VoiceNote].self, from: data) else {
            return VoiceNoteQueue()
        }
        return VoiceNoteQueue(notes: notes)
    }

    /// Audio no note points at any more: a note deleted, trimmed, or finished. The
    /// one rule that keeps "no audio kept after transcription" true whichever path
    /// removed the reference.
    func sweepUnreferencedAudio() {
        guard let directory = storage?.audioDirectory,
              let files = try? FileManager.default.contentsOfDirectory(atPath: directory.path) else { return }
        let referenced = Set(queue.notes.compactMap(\.audioFileName))
        for file in files where !referenced.contains(file) {
            try? FileManager.default.removeItem(at: directory.appendingPathComponent(file))
        }
    }
}
