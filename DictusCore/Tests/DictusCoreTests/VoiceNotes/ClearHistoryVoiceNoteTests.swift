// DictusCore/Tests/DictusCoreTests/VoiceNotes/ClearHistoryVoiceNoteTests.swift
// "Clear history" deletes the voice notes too, text and audio, with History on or off (#1448).
//
// Real files, laid out as in the App Group. "A relaunch" is a new set of stores over the same
// files, which takes the inbox in first, as `VoiceNoteProcessor.start` does.
import XCTest
@testable import DictusCore

@MainActor
final class ClearHistoryVoiceNoteTests: XCTestCase {

    /// Where a note can be when the user clears.
    private enum Place: String, CaseIterable {
        case finished, failed, waiting, inbox
    }

    private var root: URL!
    private var storage: VoiceNoteStorage!
    private var deliveries: VoiceNoteKeyboardDeliveryStore!
    private var journalURL: URL!
    private let suite = "dictus.tests.clearVoiceNotes.\(UUID().uuidString)"
    private var defaults: UserDefaults!

    override func setUpWithError() throws {
        defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        root = FileManager.default.temporaryDirectory
            .appendingPathComponent("ClearHistoryVoiceNoteTests-\(UUID().uuidString)", isDirectory: true)
        storage = VoiceNoteStorage(root: root.appendingPathComponent("VoiceNotes", isDirectory: true))
        deliveries = VoiceNoteKeyboardDeliveryStore(
            root: storage.root.appendingPathComponent("KeyboardDelivery", isDirectory: true))
        journalURL = root.appendingPathComponent("polish_events.jsonl")
        try storage.ensureDirectories()
    }

    override func tearDownWithError() throws {
        defaults.removePersistentDomain(forName: suite)
        for folder in [storage.root, storage.audioDirectory, storage.inboxDirectory, deliveries.deliveriesDirectory] {
            try? setPermissions(0o700, folder)
        }
        try FileManager.default.removeItem(at: root)
    }

    // MARK: - Helpers

    private func setPermissions(_ permissions: Int, _ folder: URL) throws {
        try FileManager.default.setAttributes([.posixPermissions: permissions], ofItemAtPath: folder.path)
    }

    /// The stores of a process that just started, the inbox taken in.
    private func launch(history: Bool) -> VoiceNoteLedger {
        let app = VoiceNoteLedger(
            queue: VoiceNoteQueueStore(storage: storage),
            history: TranscriptionHistoryStore(fileURL: root.appendingPathComponent("history.json"),
                                               isEntitled: { history }),
            deliveries: deliveries)
        app.queue.ingestInbox()
        return app
    }

    /// The share extension's half.
    @discardableResult
    private func share() throws -> VoiceNoteDrop {
        let source = root.appendingPathComponent("src-\(UUID().uuidString).opus")
        try Data("OggS fake audio".utf8).write(to: source)
        return try VoiceNoteInbox.drop(copying: source, format: .ogg, durationSeconds: 3, storage: storage)
    }

    private func record(_ id: UUID) -> TranscriptionRecord {
        TranscriptionRecord(id: id, text: "On se voit demain", language: "fr", durationSeconds: 3,
                            sttProvider: SpeechEngine.parakeet.rawValue, source: .sharedFile)
    }

    /// A shared note, left where `place` says.
    @discardableResult
    private func leaveANote(_ place: Place, in app: VoiceNoteLedger) throws -> UUID {
        let id = try share().id
        guard place != .inbox else { return id }
        app.queue.ingestInbox()
        switch place {
        case .finished:
            XCTAssertNotNil(app.complete(record(id)))
            // The keyboard has shown it: a receipt, a marker and a use beside the transcript.
            deliveries.markPresented([id])
            XCTAssertTrue(deliveries.acknowledge(id, action: .shown))
            XCTAssertTrue(deliveries.noteUsed(id))
        case .failed:
            app.queue.mutate { $0.fail(id, .transcriptionFailed) }
        case .waiting, .inbox:
            break
        }
        return id
    }

    private func transcribing(in app: VoiceNoteLedger) throws -> UUID {
        let id = try leaveANote(.waiting, in: app)
        app.queue.mutate { $0.update(id) { $0.state = .transcribing(progress: 0.5) } }
        return id
    }

    @discardableResult
    private func clear(_ app: VoiceNoteLedger, now: Date = Date()) throws -> [ClearHistory.Place] {
        try ClearHistory.run(ledger: app, journalURL: journalURL, defaults: defaults, now: now).left
    }

    private func rowIsAvailable(_ app: VoiceNoteLedger, now: Date = Date()) -> Bool {
        ClearHistory.hasSomethingToDelete(ledger: app, journalURL: journalURL, now: now)
    }

    /// Every file left under `VoiceNotes/`, `queue.json` only when it holds a note.
    private func filesLeft() -> [String] {
        let paths = FileManager.default.enumerator(atPath: storage.root.path)?.compactMap { $0 as? String } ?? []
        return paths.filter { path in
            var isFolder: ObjCBool = false
            let url = storage.root.appendingPathComponent(path)
            guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isFolder), !isFolder.boolValue else {
                return false
            }
            guard path == "queue.json" else { return true }
            return !VoiceNoteQueueStore.read(from: url).notes.isEmpty
        }
        .map { ($0 as NSString).deletingLastPathComponent.isEmpty ? $0 : ($0 as NSString).deletingLastPathComponent }
        .sorted()
    }

    private func assertNothingLeft(_ app: VoiceNoteLedger, history: Bool, _ name: String, line: UInt = #line) {
        XCTAssertEqual(filesLeft(), [], "\(name): on disk after the clear", line: line)
        XCTAssertEqual(app.queue.queue.notes.map(\.state), [], "\(name): in memory", line: line)
        let relaunched = launch(history: history)
        XCTAssertEqual(filesLeft(), [], "\(name): on disk after a relaunch", line: line)
        XCTAssertEqual(relaunched.queue.queue.notes.map(\.state), [], "\(name): back after a relaunch", line: line)
        XCTAssertTrue(relaunched.history.isEmpty, "\(name): in History after a relaunch", line: line)
    }

    private func assertClearDeletes(_ place: Place, history: Bool, line: UInt = #line) throws {
        let app = launch(history: history)
        try leaveANote(place, in: app)
        XCTAssertNotEqual(filesLeft(), [], "the note is there before the clear", line: line)
        try clear(app)
        assertNothingLeft(app, history: history, place.rawValue, line: line)
    }

    private func assertRowIsAvailable(_ place: Place, history: Bool, line: UInt = #line) throws {
        let app = launch(history: history)
        XCTAssertFalse(rowIsAvailable(app), "nothing yet", line: line)
        try leaveANote(place, in: app)
        XCTAssertTrue(rowIsAvailable(app), "\(place.rawValue): the row is unavailable", line: line)
    }

    // MARK: - Nothing left after a clear, whatever the note's state

    func testClearDeletesAFinishedNoteWithHistoryOff() throws { try assertClearDeletes(.finished, history: false) }
    func testClearDeletesAFailedNoteWithHistoryOff() throws { try assertClearDeletes(.failed, history: false) }
    func testClearDeletesAWaitingNoteWithHistoryOff() throws { try assertClearDeletes(.waiting, history: false) }
    func testClearDeletesANoteInTheInboxWithHistoryOff() throws { try assertClearDeletes(.inbox, history: false) }

    func testClearDeletesAFinishedNoteWithHistoryOn() throws { try assertClearDeletes(.finished, history: true) }
    func testClearDeletesAFailedNoteWithHistoryOn() throws { try assertClearDeletes(.failed, history: true) }
    func testClearDeletesAWaitingNoteWithHistoryOn() throws { try assertClearDeletes(.waiting, history: true) }
    func testClearDeletesANoteInTheInboxWithHistoryOn() throws { try assertClearDeletes(.inbox, history: true) }

    // MARK: - The row stays available while a note is left

    func testTheRowIsAvailableForAFinishedNoteWithHistoryOff() throws { try assertRowIsAvailable(.finished, history: false) }
    func testTheRowIsAvailableForAFailedNoteWithHistoryOff() throws { try assertRowIsAvailable(.failed, history: false) }
    func testTheRowIsAvailableForAWaitingNoteWithHistoryOff() throws { try assertRowIsAvailable(.waiting, history: false) }
    func testTheRowIsAvailableForANoteInTheInboxWithHistoryOff() throws { try assertRowIsAvailable(.inbox, history: false) }

    func testTheRowIsAvailableForAFinishedNoteWithHistoryOn() throws { try assertRowIsAvailable(.finished, history: true) }
    func testTheRowIsAvailableForAFailedNoteWithHistoryOn() throws { try assertRowIsAvailable(.failed, history: true) }
    func testTheRowIsAvailableForAWaitingNoteWithHistoryOn() throws { try assertRowIsAvailable(.waiting, history: true) }
    func testTheRowIsAvailableForANoteInTheInboxWithHistoryOn() throws { try assertRowIsAvailable(.inbox, history: true) }

    // MARK: - A note being transcribed during the clear does not come back

    private func assertItDoesNotComeBack(history: Bool, _ name: String, line: UInt = #line,
                                         after end: (VoiceNoteLedger, UUID) -> Void) throws {
        let app = launch(history: history)
        let id = try transcribing(in: app)
        try clear(app)
        end(app, id)
        assertNothingLeft(app, history: history, name, line: line)
    }

    func testItsTranscriptIsNotSavedWithHistoryOff() throws {
        try assertItDoesNotComeBack(history: false, "complete") { XCTAssertNil($0.complete(self.record($1))) }
    }

    func testItsTranscriptIsNotSavedWithHistoryOn() throws {
        try assertItDoesNotComeBack(history: true, "complete") { XCTAssertNil($0.complete(self.record($1))) }
    }

    func testItsFailureIsNotKeptWithHistoryOff() throws {
        try assertItDoesNotComeBack(history: false, "fail") { app, id in app.queue.mutate { $0.fail(id, .transcriptionFailed) } }
    }

    func testItsFailureIsNotKeptWithHistoryOn() throws {
        try assertItDoesNotComeBack(history: true, "fail") { app, id in app.queue.mutate { $0.fail(id, .transcriptionFailed) } }
    }

    /// DictusApp dies before the transcription ends.
    func testItIsNotTranscribedAgainAtTheNextLaunchWithHistoryOff() throws {
        try assertItDoesNotComeBack(history: false, "killed") { _, _ in }
    }

    func testItIsNotTranscribedAgainAtTheNextLaunchWithHistoryOn() throws {
        try assertItDoesNotComeBack(history: true, "killed") { _, _ in }
    }

    /// The transcript was there, its Smart Mode still running: the two writes of
    /// `VoiceNoteProcessor.storeSummary`.
    private func assertTheSmartModeResultIsNotKept(history: Bool, line: UInt = #line) throws {
        let app = launch(history: history)
        let id = try leaveANote(.finished, in: app)
        try clear(app)
        if app.history.record(id: id) != nil {
            app.history.updateSummary(id: id, to: "Résumé", modeIdentifier: "summary")
        } else {
            app.queue.mutate { $0.update(id) { $0.summary = "Résumé" } }
        }
        assertNothingLeft(app, history: history, "smart mode", line: line)
    }

    func testItsSmartModeResultIsNotKeptWithHistoryOff() throws { try assertTheSmartModeResultIsNotKept(history: false) }
    func testItsSmartModeResultIsNotKeptWithHistoryOn() throws { try assertTheSmartModeResultIsNotKept(history: true) }

    // MARK: - A file that cannot be read or deleted

    /// The note cannot be read, so nobody can say its text is gone.
    func testAQueueThatCannotBeReadKeepsTheRowAvailableAndIsCleared() throws {
        let unreadable = Data("[{\"transcript\":\"On se voit demain\"".utf8)
        try unreadable.write(to: storage.queueFile)
        let app = launch(history: false)

        XCTAssertTrue(rowIsAvailable(app))
        try clear(app)

        let left = try? String(contentsOf: storage.queueFile, encoding: .utf8)
        XCTAssertFalse(left?.contains("demain") ?? false, "the text is still there")
    }

    /// The queue is what brings a note back: while it cannot be written, nothing goes.
    func testAQueueThatCannotBeWrittenKeepsEverythingAndTheRow() throws {
        for permissions in [0o500, 0] {
            let app = launch(history: false)
            try leaveANote(.finished, in: app)
            try leaveANote(.failed, in: app)
            try Data("{}\n".utf8).write(to: journalURL)
            let before = filesLeft()
            try setPermissions(permissions, storage.root)

            XCTAssertThrowsError(try clear(app)) {
                XCTAssertEqual($0 as? HistoryDeletionError, .queueNotWritten)
            }
            XCTAssertTrue(rowIsAvailable(app))
            try setPermissions(0o700, storage.root)
            XCTAssertEqual(filesLeft(), before)
            XCTAssertEqual(try Data(contentsOf: journalURL).count, 3)

            XCTAssertEqual(try clear(app), [])
            assertNothingLeft(app, history: false, "second clear")
        }
    }

    /// One folder that cannot be emptied, or not even looked into: it is named, everything else
    /// goes, the row stays, also after a relaunch, and a second clear finishes the work.
    private func assertAFolderThatStaysIsReported(_ folder: URL, _ place: ClearHistory.Place, holding note: Place,
                                                  line: UInt = #line) throws {
        for permissions in [0o500, 0] {
            let app = launch(history: true)
            for other in Place.allCases { try leaveANote(other, in: app) }
            // The inbox is taken in by the notes above: this one must still be there.
            try leaveANote(note, in: app)
            try Data("{}\n".utf8).write(to: journalURL)
            try setPermissions(permissions, folder)

            XCTAssertEqual(try clear(app), [place], line: line)

            XCTAssertTrue(rowIsAvailable(app), "the row is what a retry starts from", line: line)
            XCTAssertTrue(app.history.isEmpty, line: line)
            XCTAssertEqual(app.queue.queue.notes.map(\.state), [], line: line)
            XCTAssertEqual(try Data(contentsOf: journalURL).count, 0, line: line)
            try setPermissions(0o700, folder)
            XCTAssertTrue(filesLeft().allSatisfy { storage.root.appendingPathComponent($0).path.hasPrefix(folder.path) }
                            || place == .keyboard, "\(filesLeft())", line: line)
            XCTAssertNotEqual(filesLeft(), [], line: line)
            XCTAssertTrue(rowIsAvailable(app), line: line)

            XCTAssertEqual(try clear(app), [], line: line)
            assertNothingLeft(app, history: true, "second clear", line: line)
        }
    }

    func testAnAudioFolderThatStaysIsReportedAndClearedAgain() throws {
        try assertAFolderThatStaysIsReported(storage.audioDirectory, .audio, holding: .failed)
    }

    func testAnInboxThatStaysIsReportedAndClearedAgain() throws {
        try assertAFolderThatStaysIsReported(storage.inboxDirectory, .inbox, holding: .inbox)
    }

    func testAKeyboardFolderThatStaysIsReportedAndClearedAgain() throws {
        try assertAFolderThatStaysIsReported(deliveries.deliveriesDirectory, .keyboard, holding: .finished)
    }

    /// The history file could not be read at launch, so the history looks empty. The clear says
    /// that something is left: the row must be there to ask again.
    func testAHistoryThatCannotBeReadKeepsTheRowUntilASecondClear() throws {
        let file = root.appendingPathComponent("history.json")
        try leaveANote(.finished, in: launch(history: true))
        try setPermissions(0, file)
        let app = launch(history: true)
        XCTAssertTrue(app.history.isEmpty)
        try leaveANote(.failed, in: app)
        XCTAssertTrue(rowIsAvailable(app))

        XCTAssertEqual(try clear(app), [.history])
        XCTAssertTrue(rowIsAvailable(app), "asked to clear again, with no way to")
        XCTAssertTrue(rowIsAvailable(launch(history: true)), "after a relaunch")

        try setPermissions(0o600, file)
        XCTAssertTrue(rowIsAvailable(app), "the note can be read again")
        XCTAssertEqual(try clear(app), [])

        XCTAssertEqual(TranscriptionHistoryStore.read(from: file), [])
        XCTAssertFalse(rowIsAvailable(app))
        assertNothingLeft(app, history: true, "second clear")
    }

    /// An inbox note whose audio cannot be deleted for now.
    private func clearWithALockedInboxAudio(_ app: VoiceNoteLedger) throws -> () throws -> Void {
        let drop = try share()
        let audio = storage.inboxDirectory.appendingPathComponent(drop.audioFileName).path
        try FileManager.default.setAttributes([.immutable: true], ofItemAtPath: audio)
        XCTAssertEqual(try clear(app), [.inbox])
        // Tapped again at once: the audio is no share in progress.
        XCTAssertEqual(try clear(app), [.inbox], "said to be all deleted with the audio still there")
        XCTAssertTrue(rowIsAvailable(app))
        return { try FileManager.default.setAttributes([.immutable: false], ofItemAtPath: audio) }
    }

    /// The first clear could not delete the audio, and DictusApp is back before the second.
    func testAPartlyClearedShareIsNotTranscribedAtTheNextLaunch() throws {
        let app = launch(history: false)
        let unlock = try clearWithALockedInboxAudio(app)
        try unlock()

        let relaunched = launch(history: false)

        XCTAssertEqual(relaunched.queue.queue.notes.map(\.state), [], "it would be transcribed")
        XCTAssertTrue(rowIsAvailable(relaunched))
        XCTAssertEqual(try clear(relaunched), [])
        assertNothingLeft(relaunched, history: false, "second clear")
    }

    /// Nobody clears again: the sweep of the unfinished copies takes both files.
    func testAPartlyClearedShareGoesAfterAnHour() throws {
        let app = launch(history: false)
        let unlock = try clearWithALockedInboxAudio(app)
        try unlock()

        XCTAssertEqual(VoiceNoteInbox.ingest(storage: storage, now: Date().addingTimeInterval(3_700)), [])

        XCTAssertEqual(filesLeft(), [])
        XCTAssertFalse(rowIsAvailable(app))
    }

    /// The reader was open during the clear and still shows the note.
    func testTheKeyboardWritesNothingForANoteTheClearTook() throws {
        let app = launch(history: false)
        let id = try leaveANote(.finished, in: app)
        try clear(app)

        XCTAssertFalse(deliveries.noteUsed(id), "and the reader then leaves no receipt")

        XCTAssertEqual(filesLeft(), [])
        XCTAssertFalse(rowIsAvailable(app))
    }

    // MARK: - What does not change

    /// The share extension's first half: the audio is copied, its sidecar not written yet. The
    /// recording is from yesterday, and a copy keeps the dates of its original.
    private func startSharing() throws -> VoiceNoteDrop {
        let drop = VoiceNoteDrop(format: .ogg, durationSeconds: 3)
        let source = root.appendingPathComponent("yesterday.opus")
        try Data("OggS fake audio".utf8).write(to: source)
        try FileManager.default.setAttributes([.modificationDate: Date().addingTimeInterval(-86_400)], ofItemAtPath: source.path)
        try FileManager.default.copyItem(at: source, to: storage.inboxDirectory.appendingPathComponent(drop.audioFileName))
        return drop
    }

    private func finishSharing(_ drop: VoiceNoteDrop) throws {
        try JSONEncoder.voiceNotes.encode(drop)
            .write(to: storage.inboxDirectory.appendingPathComponent(drop.sidecarFileName), options: .atomic)
    }

    /// The note arrives after the clear, so it is a new one.
    func testANoteBeingSharedDuringTheClearIsKept() throws {
        let app = launch(history: false)
        try leaveANote(.failed, in: app)
        let drop = try startSharing()
        try clear(app)
        try finishSharing(drop)

        XCTAssertEqual(app.queue.ingestInbox().map(\.id), [drop.id])
    }

    /// The share died before its sidecar: the audio kept by the clear is not forgotten.
    func testAShareThatNeverEndsCanBeClearedAMinuteLater() throws {
        let app = launch(history: false)
        _ = try startSharing()
        XCTAssertFalse(rowIsAvailable(app), "a share in progress")
        XCTAssertEqual(try clear(app), [])
        XCTAssertEqual(filesLeft(), ["Inbox"])

        let later = Date().addingTimeInterval(VoiceNoteInbox.sharingTime + 1)
        XCTAssertTrue(rowIsAvailable(app, now: later))
        XCTAssertEqual(try clear(app, now: later), [])
        XCTAssertFalse(rowIsAvailable(app, now: later))
        assertNothingLeft(app, history: false, "a minute later")
    }

    /// The same copy, met by an ingest instead of a clear.
    func testANoteBeingSharedDuringAnIngestIsKept() throws {
        let app = launch(history: false)
        let drop = try startSharing()
        app.queue.ingestInbox()
        try finishSharing(drop)

        XCTAssertEqual(app.queue.ingestInbox().map(\.id), [drop.id])
    }

    func testANoteSharedAfterTheClearIsTranscribedAsUsual() throws {
        for history in [false, true] {
            let app = launch(history: history)
            try leaveANote(.finished, in: app)
            try clear(app)

            let id = try leaveANote(.waiting, in: app)

            XCTAssertEqual(app.queue.queue.note(id: id)?.state, .waiting)
            XCTAssertEqual(app.complete(record(id))?.savedToHistory, history)
            XCTAssertTrue(deliveries.allDeliveries().contains { $0.id == id })
            try clear(app)
        }
    }

    func testDeletingOneRecordLeavesTheOtherNotes() throws {
        let app = launch(history: true)
        let deleted = try leaveANote(.finished, in: app)
        let finished = try leaveANote(.finished, in: app)
        let failed = try leaveANote(.failed, in: app)
        let waiting = try leaveANote(.waiting, in: app)
        let inbox = try leaveANote(.inbox, in: app)

        try app.deleteFromHistory(deleted)

        XCTAssertEqual(app.history.records.map(\.id), [finished])
        XCTAssertEqual(deliveries.allDeliveries().map(\.id), [finished])
        XCTAssertEqual(Set(app.queue.queue.notes.map(\.id)), [failed, waiting])
        XCTAssertEqual(launch(history: true).queue.queue.note(id: inbox)?.state, .waiting)
    }
}
