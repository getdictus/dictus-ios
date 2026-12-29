// DictusCore/Tests/DictusCoreTests/VoiceNotes/VoiceNoteLedgerTests.swift
// A voice note deleted from History stays deleted, and is never saved twice (#1278).
//
// Real files for the three stores. "A relaunch" is a new set of stores over the same files,
// and a failed write is a folder made read-only: the file there keeps its old content, as
// it does when the storage is full.
import XCTest
@testable import DictusCore

@MainActor
final class VoiceNoteLedgerTests: XCTestCase {

    private var root: URL!
    private var storage: VoiceNoteStorage!
    private var historyFolder: URL!
    private var journalURL: URL!
    private var deliveries: VoiceNoteKeyboardDeliveryStore!
    private let suite = "dictus.tests.voiceNoteLedger.\(UUID().uuidString)"
    private var defaults: UserDefaults!

    override func setUpWithError() throws {
        defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        root = FileManager.default.temporaryDirectory
            .appendingPathComponent("VoiceNoteLedgerTests-\(UUID().uuidString)", isDirectory: true)
        storage = VoiceNoteStorage(root: root.appendingPathComponent("VoiceNotes", isDirectory: true))
        historyFolder = root.appendingPathComponent("History", isDirectory: true)
        journalURL = root.appendingPathComponent("polish_events.jsonl")
        // Beside the queue, not under it: making the queue unwritable must not touch it.
        deliveries = VoiceNoteKeyboardDeliveryStore(root: root.appendingPathComponent("KeyboardDelivery"))
        for folder in [storage.inboxDirectory, storage.audioDirectory, historyFolder!] {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }
    }

    override func tearDownWithError() throws {
        defaults.removePersistentDomain(forName: suite)
        try setWritable(true, storage.root)
        try setWritable(true, historyFolder)
        try setWritable(true, storage.inboxDirectory)
        if FileManager.default.fileExists(atPath: deliveriesFolder.path) { try setWritable(true, deliveriesFolder) }
        try FileManager.default.removeItem(at: root)
    }

    // MARK: - Helpers

    private func setPermissions(_ permissions: Int, _ folder: URL) throws {
        try FileManager.default.setAttributes([.posixPermissions: permissions], ofItemAtPath: folder.path)
    }

    private func setWritable(_ writable: Bool, _ folder: URL) throws {
        try setPermissions(writable ? 0o700 : 0o500, folder)
    }

    private var deliveriesFolder: URL { deliveries.deliveriesDirectory }

    /// The stores of a process that just started.
    private func launch(entitled: Bool = true) -> VoiceNoteLedger {
        VoiceNoteLedger(
            queue: VoiceNoteQueueStore(storage: storage),
            history: TranscriptionHistoryStore(fileURL: historyFolder.appendingPathComponent("history.json"),
                                               isEntitled: { entitled }),
            deliveries: deliveries
        )
    }

    /// A note the share extension dropped, being transcribed by this process.
    @discardableResult
    private func transcribing(in app: VoiceNoteLedger) throws -> VoiceNote {
        let source = root.appendingPathComponent("src-\(UUID().uuidString).opus")
        try Data("OggS fake audio".utf8).write(to: source)
        try VoiceNoteInbox.drop(copying: source, format: .ogg, durationSeconds: 3, storage: storage)
        let note = try XCTUnwrap(app.queue.ingestInbox().first)
        app.queue.mutate { $0.update(note.id) { $0.state = .transcribing(progress: 0.5) } }
        return note
    }

    private func record(_ note: VoiceNote, _ text: String = "Salut") -> TranscriptionRecord {
        TranscriptionRecord(id: note.id, text: text, language: "fr", durationSeconds: 3,
                            createdAt: note.receivedAt, sttProvider: SpeechEngine.parakeet.rawValue, source: .sharedFile)
    }

    private func dictation() -> TranscriptionRecord {
        TranscriptionRecord(text: "dictée", language: "fr", durationSeconds: 3,
                            sttProvider: SpeechEngine.parakeet.rawValue)
    }

    /// The issue's starting point: in History, and still `.transcribing` in `queue.json`.
    private func savedWithAFailedQueueWrite(in app: VoiceNoteLedger) throws -> VoiceNote {
        let note = try transcribing(in: app)
        try setWritable(false, storage.root)
        let completion = try XCTUnwrap(app.complete(record(note)))
        XCTAssertTrue(completion.savedToHistory)
        try setWritable(true, storage.root)
        XCTAssertNil(app.queue.queue.note(id: note.id))
        XCTAssertNotNil(VoiceNoteQueueStore.read(from: storage.queueFile).note(id: note.id), "the file is behind")
        return note
    }

    /// What the processor does at a launch: take the inbox in, transcribe what is waiting.
    private func relaunchAndProcess() -> VoiceNoteLedger {
        let app = launch()
        app.queue.ingestInbox()
        while let next = app.queue.queue.next { _ = app.complete(record(next)) }
        return app
    }

    private func assertGone(_ note: VoiceNote, line: UInt = #line) {
        let app = relaunchAndProcess()
        XCTAssertNil(app.history.record(id: note.id), "the deleted note came back", line: line)
        XCTAssertTrue(deliveries.allDeliveries().isEmpty, "the keyboard offers the deleted note", line: line)
    }

    /// Ask for `work` from another thread and give it half a second to run. It cannot:
    /// this thread is the main one, and the caller is in the middle of an operation.
    private func tryToInterleave(_ work: @escaping @MainActor () throws -> Void) -> XCTestExpectation {
        let ran = expectation(description: "the other side ran")
        let attempted = DispatchSemaphore(value: 0)
        DispatchQueue.global().async {
            Task { @MainActor in
                do { try work() } catch { XCTFail("\(error)") }
                ran.fulfill()
                attempted.signal()
            }
        }
        XCTAssertEqual(attempted.wait(timeout: .now() + 0.5), .timedOut, "it ran inside the operation")
        return ran
    }

    // MARK: - After a failed queue write

    /// The note transcribed again gives back the record History already held, and the app
    /// then asks for its language (#728): the one measured the first time stays.
    func testANoteTranscribedAgainKeepsTheLanguageMeasuredTheFirstTime() throws {
        let app = launch()
        let note = try savedWithAFailedQueueWrite(in: app)
        app.history.storeMeasuredLanguage("fr", id: note.id)
        app.history.updateText(id: note.id, to: "Hello, see you tomorrow")

        let relaunched = launch()
        let completion = try XCTUnwrap(relaunched.complete(record(note, "Good morning")))
        XCTAssertEqual(completion.record.text, "Hello, see you tomorrow", "the record History held")
        XCTAssertEqual(completion.record.measuredLanguage, "fr")
        relaunched.history.storeMeasuredLanguage("en", id: completion.record.id)

        let reread = try XCTUnwrap(launch().history.record(id: note.id))
        XCTAssertEqual(reread.measuredLanguage, "fr", "measured once, never replaced")
        XCTAssertEqual(reread.text, "Hello, see you tomorrow")
    }

    func testANoteDeletedAfterAFailedQueueWriteDoesNotComeBack() throws {
        let app = launch()
        let note = try savedWithAFailedQueueWrite(in: app)

        XCTAssertEqual(try app.deleteFromHistory(note.id), [note.id])

        XCTAssertNil(app.history.record(id: note.id))
        assertGone(note)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: storage.audioDirectory.path), [],
                       "its audio goes with it")
    }

    func testClearingHistoryAfterAFailedQueueWriteBringsNothingBack() throws {
        let app = launch()
        let note = try savedWithAFailedQueueWrite(in: app)

        try ClearHistory.run(ledger: app, journalURL: journalURL, defaults: defaults)

        XCTAssertTrue(app.history.isEmpty)
        assertGone(note)
    }

    func testARecordKeptAfterAFailedQueueWriteIsNotSavedTwice() throws {
        let note = try savedWithAFailedQueueWrite(in: launch())

        let app = relaunchAndProcess()

        XCTAssertEqual(app.history.records.map(\.id), [note.id])
        XCTAssertNil(VoiceNoteQueueStore.read(from: storage.queueFile).note(id: note.id), "and the queue is repaired")
    }

    /// The queue was never written while the note was in it: its sidecar stays in the
    /// inbox with its audio, and the next launch would take it up again.
    func testANoteWhoseSidecarStayedInTheInboxDoesNotComeBack() throws {
        let app = launch()
        let source = root.appendingPathComponent("src.opus")
        try Data("OggS fake audio".utf8).write(to: source)
        let drop = try VoiceNoteInbox.drop(copying: source, format: .ogg, durationSeconds: 3, storage: storage)
        try setWritable(false, storage.root)
        XCTAssertTrue(app.queue.ingestInbox().isEmpty)
        let note = try XCTUnwrap(app.queue.queue.next)
        XCTAssertNotNil(app.complete(record(note)))
        XCTAssertTrue(VoiceNoteInbox.isPending(drop, storage: storage))

        // Still no room to write the queue, but nothing there to remove either.
        try app.deleteFromHistory(note.id)
        try setWritable(true, storage.root)

        assertGone(note)
    }

    /// The inbox cannot even be looked into, so nobody can say the sidecar is gone.
    func testASidecarThatCannotBeCheckedKeepsTheRecord() throws {
        let app = launch()
        let source = root.appendingPathComponent("src.opus")
        try Data("OggS fake audio".utf8).write(to: source)
        try VoiceNoteInbox.drop(copying: source, format: .ogg, durationSeconds: 3, storage: storage)
        try setWritable(false, storage.root)
        XCTAssertTrue(app.queue.ingestInbox().isEmpty)
        let note = try XCTUnwrap(app.queue.queue.next)
        XCTAssertNotNil(app.complete(record(note)))
        try setPermissions(0, storage.inboxDirectory)

        XCTAssertThrowsError(try app.deleteFromHistory(note.id))
        XCTAssertNotNil(app.history.record(id: note.id))

        try setPermissions(0o700, storage.inboxDirectory)
        try app.deleteFromHistory(note.id)
        try setWritable(true, storage.root)
        assertGone(note)
    }

    // MARK: - The transcript always has an owner on disk

    /// History cannot be written, the queue can: the queue keeps the transcript, as it
    /// does when History is off.
    func testATranscriptHistoryCouldNotWriteStaysInTheQueue() throws {
        let app = launch()
        let note = try transcribing(in: app)
        try setWritable(false, historyFolder)

        XCTAssertEqual(app.complete(record(note))?.savedToHistory, false)

        XCTAssertNil(app.history.record(id: note.id), "not on screen as saved when it is not")
        try setWritable(true, historyFolder)
        let reopened = launch()
        XCTAssertNil(reopened.history.record(id: note.id))
        XCTAssertEqual(reopened.queue.queue.note(id: note.id)?.transcript, "Salut")
    }

    /// Neither can be written: the queue on disk still has the note and its audio.
    func testANoteNeitherStoreCouldWriteIsTranscribedAgain() throws {
        let app = launch()
        let note = try transcribing(in: app)
        try setWritable(false, historyFolder)
        try setWritable(false, storage.root)
        XCTAssertEqual(app.complete(record(note))?.savedToHistory, false)
        try setWritable(true, historyFolder)
        try setWritable(true, storage.root)

        let reopened = launch()
        let waiting = try XCTUnwrap(reopened.queue.queue.next)
        let audio = try XCTUnwrap(reopened.queue.audioURL(for: waiting))
        XCTAssertTrue(FileManager.default.fileExists(atPath: audio.path))
        XCTAssertEqual(relaunchAndProcess().history.records.map(\.id), [note.id])
    }

    /// A second transcription can read the audio differently: the keyboard must offer the
    /// text History kept, or it would hold one no store has.
    func testTheKeyboardIsOfferedTheTextHistoryKept() throws {
        for entitled in [true, false] {
            let note = try savedWithAFailedQueueWrite(in: launch())
            let reopened = launch(entitled: entitled)
            XCTAssertEqual(reopened.queue.queue.next?.id, note.id)

            let completion = try XCTUnwrap(reopened.complete(record(note, "Salue")))

            XCTAssertTrue(completion.savedToHistory)
            XCTAssertEqual(completion.record.text, "Salut")
            XCTAssertEqual(reopened.history.record(id: note.id)?.text, "Salut")
            XCTAssertEqual(deliveries.allDeliveries().first { $0.id == note.id }?.transcript, "Salut")
        }
    }

    // MARK: - The keyboard's copy cannot be removed

    func testADeleteKeepsTheRecordWhenTheKeyboardStillHasTheNote() throws {
        let app = launch()
        let note = try transcribing(in: app)
        XCTAssertNotNil(app.complete(record(note)))
        try setWritable(false, deliveriesFolder)

        XCTAssertThrowsError(try app.deleteFromHistory(note.id))
        XCTAssertNotNil(app.history.record(id: note.id), "the row is what a retry starts from")

        try setWritable(true, deliveriesFolder)
        XCTAssertEqual(try app.deleteFromHistory(note.id), [note.id])
        assertGone(note)
    }

    /// The clear goes on past the keyboard (#1448) and says what is left; a retry no longer
    /// needs the records to find the note.
    func testAClearSaysTheKeyboardStillHasANoteAndASecondOneFinishes() throws {
        let app = launch()
        app.history.append(dictation())
        let note = try transcribing(in: app)
        XCTAssertNotNil(app.complete(record(note)))
        try setPermissions(0, deliveriesFolder)

        let first = try app.clearHistory()
        XCTAssertEqual(first.left, [.keyboard])
        XCTAssertEqual(first.withdrawn, [])
        XCTAssertTrue(app.history.isEmpty)
        XCTAssertTrue(app.hasVoiceNoteToClear(now: Date()), "the button is what a retry starts from")

        try setPermissions(0o700, deliveriesFolder)
        let second = try app.clearHistory()
        XCTAssertEqual(second.left, [])
        XCTAssertEqual(second.withdrawn, [note.id])
        XCTAssertTrue(app.history.isEmpty)
        assertGone(note)
    }

    // MARK: - The queue still cannot be written

    func testADeleteKeepsTheRecordWhenTheQueueCannotBeWritten() throws {
        let app = launch()
        let note = try savedWithAFailedQueueWrite(in: app)
        try setWritable(false, storage.root)

        XCTAssertThrowsError(try app.deleteFromHistory(note.id)) {
            XCTAssertEqual($0 as? HistoryDeletionError, .queueNotWritten)
        }
        XCTAssertNotNil(app.history.record(id: note.id))
        XCTAssertEqual(deliveries.allDeliveries().map(\.id), [note.id], "nothing was deleted, the keyboard included")

        // Space again: the same tap works.
        try setWritable(true, storage.root)
        try app.deleteFromHistory(note.id)
        assertGone(note)
    }

    func testAClearKeepsEverythingWhenTheQueueCannotBeWritten() throws {
        let app = launch()
        app.history.append(dictation())
        let note = try savedWithAFailedQueueWrite(in: app)
        try Data("{}\n".utf8).write(to: journalURL)
        try setWritable(false, storage.root)

        XCTAssertThrowsError(try ClearHistory.run(ledger: app, journalURL: journalURL, defaults: defaults)) {
            XCTAssertEqual($0 as? HistoryDeletionError, .queueNotWritten)
        }
        XCTAssertEqual(app.history.count, 2)
        XCTAssertNotNil(launch().history.record(id: note.id))
        XCTAssertEqual(try Data(contentsOf: journalURL).count, 3)
    }

    /// Only the polish journal is left: a queue without a note is not written, so it holds
    /// nothing back. One whose file still has a note does (#1448).
    func testAJournalAloneIsClearedWhenTheQueueHoldsNoNote() throws {
        let app = launch()
        try Data("{}".utf8).write(to: journalURL)
        try setWritable(false, storage.root)
        XCTAssertEqual(try ClearHistory.run(ledger: app, journalURL: journalURL, defaults: defaults).left, [])
        XCTAssertEqual(try Data(contentsOf: journalURL).count, 0)

        try setWritable(true, storage.root)
        try transcribing(in: app)
        try setWritable(false, storage.root)
        app.queue.mutate { $0 = VoiceNoteQueue() }
        try setPermissions(0, storage.root)
        try Data("{}".utf8).write(to: journalURL)
        XCTAssertThrowsError(try ClearHistory.run(ledger: app, journalURL: journalURL, defaults: defaults)) {
            XCTAssertEqual($0 as? HistoryDeletionError, .queueNotWritten)
        }
        XCTAssertEqual(try Data(contentsOf: journalURL).count, 2, "nothing was deleted, as the message says")
    }

    /// A dictation is in no queue, so an unwritable queue does not hold it back.
    func testADictationIsDeletedWhateverTheQueue() throws {
        let app = launch()
        let dictation = dictation()
        app.history.append(dictation)
        _ = try savedWithAFailedQueueWrite(in: app)
        try setWritable(false, storage.root)

        try app.deleteFromHistory(dictation.id)
        XCTAssertNil(app.history.record(id: dictation.id))
    }

    // MARK: - The history file cannot be written

    func testADeletionHistoryCannotWriteIsReportedAndKeepsTheRecords() throws {
        let app = launch()
        let dictation = dictation()
        app.history.append(dictation)
        try setWritable(false, historyFolder)

        XCTAssertThrowsError(try app.deleteFromHistory(dictation.id)) {
            XCTAssertEqual($0 as? HistoryDeletionError, .historyNotWritten)
        }
        XCTAssertEqual(try app.clearHistory().left, [.history])
        XCTAssertEqual(app.history.records.map(\.id), [dictation.id], "on screen as on disk")
    }

    /// An unreadable file would pass for an empty history, where there is nothing to delete.
    func testADeletionFromAHistoryThatCannotBeReadIsReported() throws {
        let app = launch()
        let dictation = dictation()
        app.history.append(dictation)
        let file = historyFolder.appendingPathComponent("history.json")
        try setPermissions(0, file)

        XCTAssertThrowsError(try app.deleteFromHistory(dictation.id))
        XCTAssertEqual(try app.clearHistory().left, [.history])
        XCTAssertEqual(app.history.records.map(\.id), [dictation.id])

        try setPermissions(0o600, file)
        try app.deleteFromHistory(dictation.id)
        XCTAssertTrue(launch().history.isEmpty)
    }

    /// A record only this process knows, because its write failed, is on screen: clearing
    /// must reach the note behind it.
    func testClearingReachesARecordThatNeverMadeItToTheFile() throws {
        let app = launch()
        let note = try transcribing(in: app)
        try setWritable(false, historyFolder)
        app.history.append(record(note))
        try setWritable(true, historyFolder)

        try app.clearHistory()

        XCTAssertTrue(app.history.isEmpty)
        assertGone(note)
    }

    // MARK: - Deleting while the processor works

    /// The note is being transcribed again, its record still there, when the user deletes it.
    func testANoteDeletedDuringItsTranscriptionIsNotSaved() throws {
        let note = try savedWithAFailedQueueWrite(in: launch())
        deliveries.withdraw(note.id)
        let app = launch()
        app.queue.mutate { $0.update(note.id) { $0.state = .transcribing(progress: 0.5) } }

        try app.deleteFromHistory(note.id)

        XCTAssertNil(app.complete(record(note)), "the transcription ends after the delete")
        XCTAssertTrue(app.history.isEmpty)
        XCTAssertTrue(app.queue.queue.notes.isEmpty)
        assertGone(note)
    }

    /// Review finding 1 on the Android fix: a delete that lands right after the processor
    /// checked that the note is still queued.
    func testADeleteAskedRightAfterTheMembershipCheckWins() throws {
        let note = try savedWithAFailedQueueWrite(in: launch())
        var app = launch()
        app.queue.mutate { $0.update(note.id) { $0.state = .transcribing(progress: 0.5) } }
        let deleter = app
        var deleted: XCTestExpectation?
        app.midOperation = {
            deleted = self.tryToInterleave { _ = try deleter.deleteFromHistory(note.id) }
        }

        XCTAssertNotNil(app.complete(record(note)))
        wait(for: [try XCTUnwrap(deleted)], timeout: 5)

        XCTAssertNil(app.history.record(id: note.id))
        XCTAssertTrue(deliveries.allDeliveries().isEmpty)
        assertGone(note)
    }

    /// Review finding 2: the screen drew its rows, then a note was saved, its queue write
    /// failing. The clear must take that one too, or keep everything.
    func testAClearTakesTheNoteSavedSinceTheScreenWasDrawn() throws {
        let app = launch()
        app.history.append(dictation())
        let drawn = app.history.records
        let note = try savedWithAFailedQueueWrite(in: app)
        XCTAssertFalse(drawn.contains { $0.id == note.id })

        try setWritable(false, storage.root)
        XCTAssertThrowsError(try app.clearHistory())
        XCTAssertEqual(app.history.count, 2, "nothing went, so nothing can come back alone")

        try setWritable(true, storage.root)
        try app.clearHistory()
        XCTAssertTrue(app.history.isEmpty)
        assertGone(note)
    }

    /// The same finding, from the inside: a save asked in the middle of a clear waits for
    /// its end. The note was shared before the clear, so it goes with it (#1448).
    func testASaveAskedDuringAClearWaitsForItsEnd() throws {
        var app = launch()
        app.history.append(dictation())
        let note = try transcribing(in: app)
        let processor = app
        var saved: XCTestExpectation?
        app.midOperation = {
            saved = self.tryToInterleave {
                XCTAssertNil(processor.complete(self.record(note)), "the clear took the note")
            }
        }

        try app.clearHistory()
        XCTAssertTrue(app.history.isEmpty)
        wait(for: [try XCTUnwrap(saved)], timeout: 5)

        XCTAssertTrue(app.history.isEmpty)
        assertGone(note)
    }

    // MARK: - What does not change

    func testAFinishedNoteIsSavedLeavesTheQueueAndReachesTheKeyboard() throws {
        let app = launch()
        let note = try transcribing(in: app)

        let completion = try XCTUnwrap(app.complete(record(note)))

        XCTAssertTrue(completion.savedToHistory)
        XCTAssertNil(completion.keyboardError)
        XCTAssertEqual(app.history.records.map(\.id), [note.id])
        XCTAssertTrue(app.queue.queue.notes.isEmpty)
        let delivery = try XCTUnwrap(deliveries.allDeliveries().first)
        XCTAssertEqual(delivery.id, note.id)
        XCTAssertEqual(delivery.transcript, "Salut")
        XCTAssertEqual(delivery.language, "fr")
        XCTAssertEqual(delivery.durationSeconds, 3)
    }

    func testWithHistoryOffTheQueueKeepsTheTranscript() throws {
        let app = launch(entitled: false)
        let note = try transcribing(in: app)

        XCTAssertEqual(app.complete(record(note))?.savedToHistory, false)

        XCTAssertTrue(app.history.isEmpty)
        XCTAssertEqual(app.queue.queue.note(id: note.id)?.transcript, "Salut")
        XCTAssertEqual(deliveries.allDeliveries().map(\.id), [note.id])
    }
}
