// DictusCore/Tests/DictusCoreTests/FailedRecordingStoreTests.swift
// The audio of a failed dictation survives until it is retried, deleted or expired (#933).
import Darwin
import XCTest
@testable import DictusCore

@MainActor
final class FailedRecordingStoreTests: XCTestCase {

    private var directory: URL!

    override func setUp() async throws {
        directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("FailedRecordingStoreTests-\(UUID().uuidString)", isDirectory: true)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: directory)
    }

    private func seconds(_ count: Double) -> [Float] {
        [Float](repeating: 0.25, count: Int(count * 16_000))
    }

    func testAKeptRecordingIsThereAfterARelaunchWithItsAudio() throws {
        let spoken: [Float] = [0, 0.5, -0.5, 1, -1, 1.7, -1.7]
        XCTAssertNotNil(FailedRecordingStore(directory: directory).keep(spoken))

        let relaunched = FailedRecordingStore(directory: directory)
        let id = try XCTUnwrap(relaunched.recordings.first?.id)
        guard case .samples(let read) = relaunched.audio(of: id) else { return XCTFail("not read back") }

        XCTAssertEqual(read.count, spoken.count)
        for (value, expected) in zip(read, [0, 0.5, -0.5, 1, -1, 1, -1] as [Float]) {
            XCTAssertEqual(value, expected, accuracy: 0.0001)
        }
    }

    func testItReportsTheDateAndTheLengthNewestFirst() {
        let store = FailedRecordingStore(directory: directory)
        let earlier = Date(timeIntervalSince1970: 1_800_000_000)
        store.keep(seconds(28), now: earlier)
        store.keep(seconds(2), now: earlier.addingTimeInterval(60))

        XCTAssertEqual(store.recordings.map(\.durationSeconds), [2, 28])
        XCTAssertEqual(store.recordings.last?.recordedAt, earlier)
    }

    /// A long dictation fails, then the user tests the mic a few times on the same broken model.
    func testShortTestsNeverPushOutTheLongDictation() {
        let store = FailedRecordingStore(directory: directory)
        store.keep(seconds(28))
        for _ in 0..<FailedRecordingStore.maxCount + 2 { store.keep(seconds(1)) }

        XCTAssertEqual(store.recordings.count, FailedRecordingStore.maxCount)
        XCTAssertTrue(store.recordings.contains { $0.durationSeconds == 28 })
    }

    /// The message says "kept" from this answer, so it must be nil when the new one is the
    /// one that went.
    func testARecordingShorterThanEveryKeptOneIsReportedAsNotKept() {
        let store = FailedRecordingStore(directory: directory)
        for _ in 0..<FailedRecordingStore.maxCount { store.keep(seconds(10)) }

        XCTAssertNil(store.keep(seconds(1)))
        XCTAssertEqual(store.recordings.count, FailedRecordingStore.maxCount)
    }

    func testARecordingLeavesAfterItsLifetimeAndNotBefore() {
        let store = FailedRecordingStore(directory: directory)
        let now = Date()
        store.keep(seconds(1), now: now.addingTimeInterval(-FailedRecordingStore.lifetime - 60))
        store.keep(seconds(2), now: now.addingTimeInterval(-FailedRecordingStore.lifetime + 60))

        store.deleteExpired(now: now)

        XCTAssertEqual(store.recordings.map(\.durationSeconds), [2])
    }

    func testADeleteRemovesTheFile() throws {
        let store = FailedRecordingStore(directory: directory)
        store.keep(seconds(1))
        store.delete(try XCTUnwrap(store.recordings.first?.id))

        XCTAssertTrue(store.recordings.isEmpty)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: directory.path), [])
    }

    func testAudioIsKeptOutOfBackups() throws {
        let store = FailedRecordingStore(directory: directory)
        store.keep(seconds(1))

        XCTAssertEqual(try XCTUnwrap(directory).resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup, true)
    }

    func testAnEmptyRecordingOrAnUnreachableDirectoryKeepsNothing() {
        XCTAssertNil(FailedRecordingStore(directory: directory).keep([]))
        XCTAssertNil(FailedRecordingStore(directory: nil).keep([0.1]))
    }

    /// Settings' « Effacer l'historique » promises that nothing dictated is left.
    func testClearHistoryDeletesTheRecordings() throws {
        let store = FailedRecordingStore(directory: directory)
        store.keep(seconds(1))
        XCTAssertTrue(store.deleteAll())
        XCTAssertTrue(FailedRecordingStore(directory: directory).recordings.isEmpty)
        XCTAssertTrue(store.deleteAll(), "nothing to delete is not a failure")
    }

    /// A file the system will not delete, until the test ends.
    private func makeUndeletable(_ id: FailedRecording.ID) throws {
        let path = directory.appendingPathComponent(id).path
        try FileManager.default.setAttributes([.immutable: true], ofItemAtPath: path)
        addTeardownBlock { try? FileManager.default.setAttributes([.immutable: false], ofItemAtPath: path) }
    }

    private func wavCount() throws -> Int {
        try FileManager.default.contentsOfDirectory(atPath: directory.path).filter { $0.hasSuffix(".wav") }.count
    }

    /// The cap holds whatever happens: PRIVACY.md promises five.
    func testRepeatedWritesNeverExceedTheCapWhenAFileCannotBeRemoved() throws {
        let store = FailedRecordingStore(directory: directory)
        try makeUndeletable(try XCTUnwrap(store.keep(seconds(1))?.id))
        for length in 2...12 {
            store.keep(seconds(Double(length)))
            XCTAssertLessThanOrEqual(try wavCount(), FailedRecordingStore.maxCount)
        }
        XCTAssertLessThanOrEqual(FailedRecordingStore(directory: directory).recordings.count, FailedRecordingStore.maxCount)
        XCTAssertTrue(store.recordings.contains { $0.durationSeconds == 12 }, "another file made room")
    }

    func testWithNoRoomToMakeTheNewRecordingIsReportedAsNotKept() throws {
        let store = FailedRecordingStore(directory: directory)
        for _ in 0..<FailedRecordingStore.maxCount { store.keep(seconds(1)) }
        for recording in store.recordings { try makeUndeletable(recording.id) }

        XCTAssertNil(store.keep(seconds(3)))
        XCTAssertEqual(try wavCount(), FailedRecordingStore.maxCount)
    }

    /// The app killed between a write and its eviction, or a folder from an earlier version.
    func testAnOverCapFolderIsBroughtBackWhenTheStoreOpens() throws {
        let store = FailedRecordingStore(directory: directory)
        store.keep(seconds(28))
        let long = directory.appendingPathComponent(try XCTUnwrap(store.recordings.first?.id))
        store.keep(seconds(1))
        let short = directory.appendingPathComponent(try XCTUnwrap(store.recordings.first { $0.id != long.lastPathComponent }?.id))
        for copy in 0..<7 { try FileManager.default.copyItem(at: short, to: directory.appendingPathComponent("copy\(copy).wav")) }

        let reopened = FailedRecordingStore(directory: directory)

        XCTAssertEqual(try wavCount(), FailedRecordingStore.maxCount)
        XCTAssertTrue(reopened.recordings.contains { $0.id == long.lastPathComponent })
    }

    func testAClearThatLeavesAFileDoesNotClaimSuccess() throws {
        let store = FailedRecordingStore(directory: directory)
        try makeUndeletable(try XCTUnwrap(store.keep(seconds(1))?.id))
        XCTAssertFalse(store.deleteAll())
    }

    /// The recording may go only when nothing can ever be read from it.
    func testOnlyAMissingOrCorruptFileIsLost() throws {
        let store = FailedRecordingStore(directory: directory)
        let id = try XCTUnwrap(store.keep(seconds(1))?.id)
        let path = directory.appendingPathComponent(id).path

        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: path)
        XCTAssertEqual(store.audio(of: id), .unreadable)

        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: path)
        try Data("not a wav".utf8).write(to: URL(fileURLWithPath: path))
        XCTAssertEqual(store.audio(of: id), .lost)
        XCTAssertEqual(store.audio(of: "gone.wav"), .lost)
    }

    func testAFailedDeleteIsSaidUntilARetryWorks() throws {
        let store = FailedRecordingStore(directory: directory)
        let id = try XCTUnwrap(store.keep(seconds(1))?.id)
        let path = directory.appendingPathComponent(id).path
        try makeUndeletable(id)

        XCTAssertFalse(store.delete(id))
        XCTAssertEqual(store.undeleted, [id])

        try FileManager.default.setAttributes([.immutable: false], ofItemAtPath: path)
        XCTAssertTrue(store.delete(id))
        XCTAssertEqual(store.undeleted, [])
    }

    func testARecoveredTextSurvivesARelaunchAndLeavesLikeTheAudio() {
        let store = FailedRecordingStore(directory: directory)
        let now = Date()
        XCTAssertFalse(store.keepText("  ", of: "a.wav"))
        XCTAssertTrue(store.keepText("Vieux", of: "a.wav", now: now.addingTimeInterval(-FailedRecordingStore.lifetime - 60)))
        XCTAssertTrue(store.keepText("Récent", of: "b.wav", now: now))

        let relaunched = FailedRecordingStore(directory: directory)
        XCTAssertEqual(relaunched.texts.map(\.text), ["Récent", "Vieux"])
        relaunched.deleteExpired(now: now)
        XCTAssertEqual(relaunched.texts.map(\.text), ["Récent"])
        XCTAssertFalse(relaunched.isEmpty)
        XCTAssertTrue(relaunched.deleteAll())
        XCTAssertTrue(relaunched.isEmpty)
    }

    /// The Smart Mode is in the name: one write, and nothing to lose apart from the audio.
    func testARecordingRemembersTheSmartModeItWasDictatedFor() throws {
        let store = FailedRecordingStore(directory: directory)
        for mode in ["translate.en", "translate.zh-Hant", "notes", nil] {
            let kept = try XCTUnwrap(store.keep(seconds(2), smartModeID: mode))
            let read = try XCTUnwrap(FailedRecordingStore(directory: directory).recordings.first { $0.id == kept.id })
            XCTAssertEqual(FailedRecordingStore.smartModeID(of: read.id), mode)
            XCTAssertNotNil(FailedRecordingStore.uuid(of: read.id))
            guard case .samples(let samples) = store.audio(of: read.id) else { return XCTFail("not read back") }
            XCTAssertEqual(samples.count, 32_000)
            XCTAssertTrue(store.keepText("Hello.", of: read.id))
            store.deleteTranscribed { _ in false }
            XCTAssertFalse(store.recordings.contains(read), "its text is still found by its name")
        }
    }

    /// A file named before the mode was part of it.
    func testARecordingKeptBeforeTheModeWasNamedIsStillRead() throws {
        let id = UUID()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try PCM16Wave.encode(seconds(2)).write(to: directory.appendingPathComponent("\(id.uuidString).wav"))

        let recording = try XCTUnwrap(FailedRecordingStore(directory: directory).recordings.first)

        XCTAssertEqual(recording.durationSeconds, 2)
        XCTAssertNil(FailedRecordingStore.smartModeID(of: recording.id))
        XCTAssertEqual(FailedRecordingStore.uuid(of: recording.id), id)
    }

    /// The app killed once the text of a retry was saved, before its audio went.
    func testTheNextLaunchDeletesTheAudioOfASavedText() throws {
        let store = FailedRecordingStore(directory: directory)
        let inText = try XCTUnwrap(store.keep(seconds(2)))
        let inHistory = try XCTUnwrap(store.keep(seconds(3)))
        let neither = try XCTUnwrap(store.keep(seconds(4)))
        XCTAssertTrue(store.keepText("Bonjour.", of: inText.id))

        let relaunched = FailedRecordingStore(directory: directory)
        relaunched.deleteTranscribed { $0 == FailedRecordingStore.uuid(of: inHistory.id) }

        XCTAssertEqual(relaunched.recordings.map(\.id), [neither.id])
        XCTAssertEqual(relaunched.texts.map(\.text), ["Bonjour."])
        XCTAssertEqual(FailedRecordingStore(directory: directory).recordings.map(\.id), [neither.id])
    }

    /// The app killed while it wrote the text, or a text that cannot be read back.
    func testTheAudioOfATextThatWasNotSavedStays() throws {
        let store = FailedRecordingStore(directory: directory) { _, _ in throw CocoaError(.fileWriteUnknown) }
        XCTAssertNil(store.keep(seconds(1)))
        let working = FailedRecordingStore(directory: directory)
        let unwritten = try XCTUnwrap(working.keep(seconds(2)))
        let unreadable = try XCTUnwrap(working.keep(seconds(3)))
        XCTAssertFalse(store.keepText("Bonjour.", of: unwritten.id))
        XCTAssertTrue(working.keepText("Bonjour.", of: unreadable.id))
        let text = (unreadable.id as NSString).deletingPathExtension + ".txt"
        try FileManager.default.setAttributes(
            [.posixPermissions: 0], ofItemAtPath: directory.appendingPathComponent(text).path)

        let relaunched = FailedRecordingStore(directory: directory)
        relaunched.deleteTranscribed { _ in false }

        XCTAssertEqual(Set(relaunched.recordings.map(\.id)), [unwritten.id, unreadable.id])
    }

    func testAtMostFiveTextsTheOldestGoesFirst() throws {
        let store = FailedRecordingStore(directory: directory)
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        for index in 0..<7 {
            XCTAssertTrue(store.keepText("\(index)", of: "\(index).wav", now: start.addingTimeInterval(Double(index))))
        }
        XCTAssertEqual(store.texts.map(\.text), ["6", "5", "4", "3", "2"])

        for text in store.texts { try makeUndeletable(text.id) }
        XCTAssertFalse(store.keepText("7", of: "7.wav"))
        XCTAssertEqual(store.texts.count, FailedRecordingStore.maxCount)
    }

    // MARK: - Nothing old goes before the new one is safe

    /// Writes past `bytes` fail for the length of `body`, as they do on a full disk, while
    /// deletions still work.
    private func withWritesFailing(past bytes: rlim_t, _ body: () -> Void) {
        var limit = rlimit()
        getrlimit(RLIMIT_FSIZE, &limit)
        let previous = limit
        let handler = signal(SIGXFSZ, SIG_IGN)
        limit.rlim_cur = bytes
        setrlimit(RLIMIT_FSIZE, &limit)
        body()
        var restored = previous
        setrlimit(RLIMIT_FSIZE, &restored)
        signal(SIGXFSZ, handler)
    }

    private func fileNames() throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: directory.path).sorted()
    }

    private func storeAtTheCap() -> FailedRecordingStore {
        let store = FailedRecordingStore(directory: directory)
        let start = Date().addingTimeInterval(-60)
        for index in 0..<FailedRecordingStore.maxCount {
            store.keep(seconds(1), now: start.addingTimeInterval(Double(index)))
            XCTAssertTrue(store.keepText("\(index)", of: "\(index).wav", now: start.addingTimeInterval(Double(index))))
        }
        return store
    }

    func testAWriteThatFailsAtTheCapLosesNoOldEntry() throws {
        let store = storeAtTheCap()
        let before = try fileNames()

        withWritesFailing(past: 4_000_000) {
            XCTAssertNil(store.keep(seconds(150)))
            XCTAssertFalse(store.keepText(String(repeating: "a", count: 5_000_000), of: "new.wav"))
        }

        XCTAssertEqual(try fileNames(), before)
        XCTAssertEqual(store.recordings.count, FailedRecordingStore.maxCount)
        XCTAssertEqual(store.texts.count, FailedRecordingStore.maxCount)
    }

    /// A folder already has the final name: the file cannot be moved there.
    func testATextThatCannotTakeItsNameAtTheCapLosesNoOldText() throws {
        let store = storeAtTheCap()
        try FileManager.default.createDirectory(
            at: directory.appendingPathComponent("new.txt/inside"), withIntermediateDirectories: true)
        let before = try fileNames()

        XCTAssertFalse(store.keepText("new", of: "new.wav"))

        XCTAssertEqual(try fileNames(), before)
        XCTAssertEqual(store.texts.map(\.text), ["4", "3", "2", "1", "0"])
    }

    func testARenameThatFailsAtTheCapLosesNoOldEntryAndLeavesNoFile() throws {
        _ = storeAtTheCap()
        let before = try fileNames()
        let store = FailedRecordingStore(directory: directory) { _, _ in throw CocoaError(.fileWriteUnknown) }

        XCTAssertNil(store.keep(seconds(3)))
        XCTAssertFalse(store.keepText("new", of: "new.wav"))

        XCTAssertEqual(try fileNames(), before)
        XCTAssertEqual(store.recordings.count, FailedRecordingStore.maxCount)
        XCTAssertEqual(store.texts.count, FailedRecordingStore.maxCount)
    }

    /// The old entries are all there when the new one takes its name.
    func testTheEvictionComesAfterTheRename() throws {
        _ = storeAtTheCap()
        var filesAtTheRename: [Int] = []
        let folder = try XCTUnwrap(directory)
        let store = FailedRecordingStore(directory: folder) { source, destination in
            let kept = try FileManager.default.contentsOfDirectory(atPath: folder.path)
            filesAtTheRename.append(kept.filter { $0.hasSuffix("." + destination.pathExtension) }.count)
            try FileManager.default.moveItem(at: source, to: destination)
        }

        XCTAssertNotNil(store.keep(seconds(3)))
        XCTAssertTrue(store.keepText("new", of: "new.wav"))

        XCTAssertEqual(filesAtTheRename, [FailedRecordingStore.maxCount, FailedRecordingStore.maxCount])
        XCTAssertEqual(store.recordings.count, FailedRecordingStore.maxCount)
        XCTAssertEqual(store.texts.map(\.text), ["new", "4", "3", "2", "1"])
    }

    /// A second retry of the same recording, when its audio could not be deleted.
    func testReplacingATextAtTheCapLosesNoOtherEntry() throws {
        let store = storeAtTheCap()
        let before = try fileNames()

        withWritesFailing(past: 4_000_000) {
            XCTAssertFalse(store.keepText(String(repeating: "a", count: 5_000_000), of: "2.wav"))
        }
        XCTAssertEqual(try fileNames(), before)
        XCTAssertEqual(store.texts.map(\.text), ["4", "3", "2", "1", "0"])
        XCTAssertEqual(store.recordings.count, FailedRecordingStore.maxCount)

        XCTAssertTrue(store.keepText("2 again", of: "2.wav"))
        XCTAssertEqual(try fileNames(), before)
        XCTAssertEqual(store.texts.map(\.text), ["2 again", "4", "3", "1", "0"])
        XCTAssertEqual(store.recordings.count, FailedRecordingStore.maxCount)
    }

    /// The app killed while writing: never an entry, gone at the next launch or clear.
    func testALeftoverTemporaryFileIsNeverListedAndIsCleaned() throws {
        let store = FailedRecordingStore(directory: directory)
        store.keep(seconds(1))
        let kept = try fileNames()
        func leaveUnfinishedFiles() throws {
            for name in ["a.wav.tmp", "b.txt.tmp"] {
                try Data("half".utf8).write(to: directory.appendingPathComponent(name))
            }
        }

        try leaveUnfinishedFiles()
        store.deleteExpired()
        XCTAssertEqual(store.recordings.count, 1)
        XCTAssertTrue(store.texts.isEmpty)

        let relaunched = FailedRecordingStore(directory: directory)
        XCTAssertEqual(try fileNames(), kept)
        XCTAssertEqual(relaunched.recordings.count, 1)

        try leaveUnfinishedFiles()
        XCTAssertTrue(relaunched.deleteAll())
        XCTAssertFalse(FileManager.default.fileExists(atPath: directory.path))
    }

    /// The app killed between a new text and the eviction of the oldest.
    func testTextsOverTheCapAreBroughtBackWhenTheStoreOpens() throws {
        _ = storeAtTheCap()
        try Data("new".utf8).write(to: directory.appendingPathComponent("new.txt"))

        XCTAssertEqual(FailedRecordingStore(directory: directory).texts.map(\.text), ["new", "4", "3", "2", "1"])
    }

    /// It takes one of the five places, so its row and its trash must stay.
    func testATextThatCannotBeReadStaysListedAndCanBeDeleted() throws {
        let store = FailedRecordingStore(directory: directory)
        XCTAssertTrue(store.keepText("Bonjour.", of: "a.wav"))
        XCTAssertEqual(store.texts.map(\.isReadable), [true])
        try FileManager.default.setAttributes(
            [.posixPermissions: 0], ofItemAtPath: directory.appendingPathComponent("a.txt").path)

        store.deleteExpired()

        XCTAssertEqual(store.texts.map(\.id), ["a.txt"])
        XCTAssertEqual(store.texts.map(\.isReadable), [false])
        XCTAssertTrue(store.delete("a.txt"))
        XCTAssertTrue(store.texts.isEmpty)
    }

    func testTwoTextsWithTheSameWordsAreDeletedOneByOne() {
        let store = FailedRecordingStore(directory: directory)
        XCTAssertTrue(store.keepText("Bonjour.", of: "a.wav"))
        XCTAssertTrue(store.keepText("Bonjour.", of: "b.wav"))

        XCTAssertTrue(store.delete("a.txt"))
        XCTAssertEqual(store.texts.map(\.id), ["b.txt"])
        XCTAssertTrue(store.delete("b.txt"))
        XCTAssertTrue(store.texts.isEmpty)
    }
}
