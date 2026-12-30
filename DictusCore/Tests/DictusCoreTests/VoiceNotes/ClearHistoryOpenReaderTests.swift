// DictusCore/Tests/DictusCoreTests/VoiceNotes/ClearHistoryOpenReaderTests.swift
// "Clear history" while the keyboard's voice note reader is open, as on an iPad with Dictus
// beside the app being typed in (#1448).
import XCTest
@testable import DictusCore

@MainActor
final class ClearHistoryOpenReaderTests: XCTestCase {

    private var root: URL!
    private var deliveries: VoiceNoteKeyboardDeliveryStore!
    private var ledger: VoiceNoteLedger!
    private let suite = "dictus.tests.openReader.\(UUID().uuidString)"
    private var defaults: UserDefaults!

    override func setUpWithError() throws {
        defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        root = FileManager.default.temporaryDirectory
            .appendingPathComponent("ClearHistoryOpenReaderTests-\(UUID().uuidString)", isDirectory: true)
        let storage = VoiceNoteStorage(root: root.appendingPathComponent("VoiceNotes", isDirectory: true))
        try storage.ensureDirectories()
        deliveries = VoiceNoteKeyboardDeliveryStore(root: storage.root.appendingPathComponent("KeyboardDelivery"))
        ledger = VoiceNoteLedger(
            queue: VoiceNoteQueueStore(storage: storage),
            history: TranscriptionHistoryStore(fileURL: root.appendingPathComponent("history.json"), isEntitled: { true }),
            deliveries: deliveries)
    }

    override func tearDownWithError() throws {
        defaults.removePersistentDomain(forName: suite)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: root.path)
        try FileManager.default.removeItem(at: root)
    }

    private func offer(_ text: String) throws -> VoiceNoteKeyboardDelivery {
        let note = VoiceNoteKeyboardDelivery(id: UUID(), transcript: text, sharedAt: Date(), transcribedAt: Date(),
                                             language: "fr", durationSeconds: 3)
        try deliveries.publish(note)
        return note
    }

    private func openReader() -> VoiceNoteKeyboardReader {
        let number = ClearHistory.currentNumber(in: defaults)
        return VoiceNoteKeyboardReader(pages: deliveries.pending(), clearNumber: number)
    }

    private func shown(_ id: UUID, in reader: VoiceNoteKeyboardReader) -> (used: Bool, receipt: Bool) {
        deliveries.pageShown(id, openedUnder: reader.clearNumber, in: defaults)
    }

    @discardableResult
    private func clear() throws -> ClearHistory.Outcome {
        try ClearHistory.run(ledger: ledger, journalURL: nil, defaults: defaults)
    }

    // MARK: - The reader

    func testAReaderOpenDuringTheClearCloses() throws {
        _ = try offer("On se voit demain")
        for number in 1...2 {
            let reader = openReader()
            try clear()
            XCTAssertEqual(ClearHistory.currentNumber(in: defaults), number)
            XCTAssertNil(reader.signalled(fresh: [], in: defaults), "the deleted text is still on screen")
        }
    }

    /// The signal of the clear was missed: the next one closes it, before anything is added.
    func testANoteThatArrivesAfterTheClearDoesNotBringTheDeletedPageBack() throws {
        _ = try offer("On se voit demain")
        let reader = openReader()
        try clear()
        let next = try offer("Acheter du pain")

        XCTAssertNil(reader.signalled(fresh: [next], in: defaults))

        XCTAssertEqual(openReader().pages.map(\.id), [next.id])
        XCTAssertEqual(openReader().signalled(fresh: [], in: defaults), openReader())
    }

    /// Past its 15 minutes: the reader still shows the note, and the clear takes nothing out of
    /// the keyboard.
    func testAReaderOnACopyAlreadyGoneCloses() throws {
        let note = try offer("On se voit demain")
        let reader = openReader()
        deliveries.withdraw(note.id)

        XCTAssertEqual(try clear().withdrawnFromKeyboard, [])

        XCTAssertNil(reader.signalled(fresh: [], in: defaults))
    }

    /// Something is left, and what the reader shows may be gone all the same.
    func testAPartialClearClosesTheReaderToo() throws {
        _ = try offer("On se voit demain")
        let reader = openReader()
        let folder = deliveries.deliveriesDirectory.path
        try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: folder)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder) }

        XCTAssertEqual(try clear().left, [.keyboard])

        XCTAssertNil(reader.signalled(fresh: [], in: defaults))
    }

    func testWithoutAClearANewNoteIsTheLastPage() throws {
        let first = try offer("On se voit demain")
        let reader = openReader()
        let next = try offer("Acheter du pain")
        XCTAssertEqual(reader.signalled(fresh: [first, next], in: defaults)?.pages.map(\.id), [first.id, next.id])
        XCTAssertEqual(reader.signalled(fresh: [], in: defaults), reader)
    }

    // MARK: - The receipt

    /// The note was on screen, so it is read, whatever became of its 15 minutes.
    func testAUseThatCannotBeWrittenLeavesTheReceipt() throws {
        let note = try offer("On se voit demain")
        // A file where the folder of the uses goes.
        try Data().write(to: deliveries.usesDirectory)

        let written = shown(note.id, in: openReader())

        XCTAssertFalse(written.used)
        XCTAssertTrue(written.receipt)
        XCTAssertEqual(deliveries.acknowledgements().map(\.id), [note.id])
    }

    /// The copy went after its 15 minutes, the note is still in DictusApp.
    func testANoteWhoseCopyHasExpiredLeavesTheReceipt() throws {
        let note = try offer("On se voit demain")
        let reader = openReader()
        deliveries.withdraw(note.id)

        XCTAssertTrue(shown(note.id, in: reader).receipt)
        XCTAssertEqual(deliveries.acknowledgements().map(\.id), [note.id])
    }

    func testAReaderFromBeforeTheClearWritesNothing() throws {
        let note = try offer("On se voit demain")
        let reader = openReader()
        try clear()

        let written = shown(note.id, in: reader)

        XCTAssertFalse(written.used)
        XCTAssertFalse(written.receipt)
        XCTAssertFalse(deliveries.hasSomethingToClear())
    }
}
