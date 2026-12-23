// DictusCore/Tests/DictusCoreTests/FailedRecordingStoreTests.swift
// The audio of a failed dictation survives until it is retried, deleted or expired (#933).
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
        let read = try XCTUnwrap(relaunched.samples(of: id))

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
        let file = directory.appendingPathComponent(try XCTUnwrap(store.recordings.first?.id))

        XCTAssertEqual(try file.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup, true)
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
    }
}
