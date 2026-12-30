// DictusCore/Tests/DictusCoreTests/ClearHistoryTests.swift
// "Clear history" empties the polish journal too (#906).
//
// Temporary files for both stores, the seam TranscriptionHistoryStoreTests and
// PolishEventStoreTests already use.
import XCTest
@testable import DictusCore

@MainActor
final class ClearHistoryTests: XCTestCase {

    private var historyURL: URL!
    private var journalURL: URL!
    private let suite = "dictus.tests.clearHistory.\(UUID().uuidString)"
    private var defaults: UserDefaults!

    override func setUpWithError() throws {
        defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        let tmp = FileManager.default.temporaryDirectory
        historyURL = tmp.appendingPathComponent("history-\(UUID().uuidString).json")
        journalURL = tmp.appendingPathComponent("polish-events-\(UUID().uuidString).jsonl")
    }

    override func tearDownWithError() throws {
        defaults.removePersistentDomain(forName: suite)
        try? FileManager.default.removeItem(at: historyURL)
        try? FileManager.default.removeItem(at: journalURL)
    }

    private func makeHistory() -> TranscriptionHistoryStore {
        TranscriptionHistoryStore(fileURL: historyURL, isEntitled: { true })
    }

    /// No voice notes: their half is `VoiceNoteLedgerTests`.
    private func ledger(_ history: TranscriptionHistoryStore) -> VoiceNoteLedger {
        VoiceNoteLedger(queue: VoiceNoteQueueStore(storage: nil), history: history, deliveries: nil)
    }

    private func record(_ text: String) -> TranscriptionRecord {
        TranscriptionRecord(text: text, language: "fr", durationSeconds: 3,
                            createdAt: Date(), sttProvider: SpeechEngine.whisperKit.rawValue)
    }

    private func appendJournal(_ raw: String) {
        let entry = PolishDebugEntry(
            raw: raw,
            vocabularyCorrected: raw,
            polished: raw,
            metrics: PolishMetrics(
                engine: "apple-fm", mode: "natural", targetLanguage: .french,
                detectedLanguage: "fr", rawCharCount: raw.count, polishedCharCount: raw.count,
                latencyMs: 1, outcome: .success
            ),
            writer: "<KBD>"
        )
        PolishEventStore.append(entry, to: journalURL)
    }

    private func journalBytes() -> Int {
        (try? Data(contentsOf: journalURL).count) ?? 0
    }

    // MARK: - Clearing

    func testClearEmptiesTheHistoryAndTheJournal() throws {
        let history = makeHistory()
        history.append(record("rendez-vous chez le dentiste"))
        appendJournal("rendez-vous chez le dentiste")
        XCTAssertGreaterThan(journalBytes(), 0)

        try ClearHistory.run(ledger: ledger(history), journalURL: journalURL, defaults: defaults)

        XCTAssertTrue(history.isEmpty)
        XCTAssertTrue(TranscriptionHistoryStore(fileURL: historyURL, isEntitled: { true }).isEmpty,
                      "the history file itself is empty, not just the in-memory copy")
        XCTAssertEqual(journalBytes(), 0, "no dictated text left in the journal file")
        XCTAssertTrue(PolishEventStore.readAll(applyingRetention: false, from: journalURL).isEmpty)
    }

    /// The case #906 names: no history (no Dictus Pro), but a journal. The history
    /// store's own `clear()` returns early on an empty history; the journal must not.
    func testClearEmptiesTheJournalWhenTheHistoryIsEmpty() throws {
        let history = makeHistory()
        appendJournal("un")
        appendJournal("deux")

        try ClearHistory.run(ledger: ledger(history), journalURL: journalURL, defaults: defaults)

        XCTAssertEqual(journalBytes(), 0)
    }

    /// The history went, the journal did not: the caller is told, and the row stays (#1278).
    func testAJournalThatCannotBeClearedIsReportedAndCanBeRetried() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("journal-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        journalURL = folder.appendingPathComponent("polish_events.jsonl")
        func setWritable(_ writable: Bool) throws {
            try FileManager.default.setAttributes([.posixPermissions: writable ? 0o700 : 0o500], ofItemAtPath: folder.path)
        }
        defer {
            try? setWritable(true)
            try? FileManager.default.removeItem(at: folder)
        }
        let history = makeHistory()
        history.append(record("un"))
        appendJournal("un")
        try setWritable(false)

        XCTAssertEqual(try ClearHistory.run(ledger: ledger(history), journalURL: journalURL, defaults: defaults).left, [.journal])
        XCTAssertTrue(history.isEmpty)
        XCTAssertTrue(ClearHistory.hasSomethingToDelete(ledger: ledger(history), journalURL: journalURL))

        try setWritable(true)
        XCTAssertEqual(try ClearHistory.run(ledger: ledger(history), journalURL: journalURL, defaults: defaults).left, [])
        XCTAssertEqual(journalBytes(), 0)

        // Nothing there to delete, and nowhere to write: that is not a failure.
        try FileManager.default.removeItem(at: journalURL)
        try setWritable(false)
        XCTAssertEqual(try ClearHistory.run(ledger: ledger(history), journalURL: journalURL, defaults: defaults).left, [])
    }

    // MARK: - Whether the row has anything to delete

    func testNothingToDeleteWithoutHistoryOrJournal() {
        XCTAssertFalse(ClearHistory.hasSomethingToDelete(ledger: ledger(makeHistory()), journalURL: journalURL))
        XCTAssertFalse(ClearHistory.hasSomethingToDelete(ledger: ledger(makeHistory()), journalURL: nil))
    }

    func testAJournalAloneIsSomethingToDelete() {
        appendJournal("un")
        XCTAssertTrue(ClearHistory.hasSomethingToDelete(ledger: ledger(makeHistory()), journalURL: journalURL),
                      "a user without Dictus Pro still has dictated text to delete")
    }

    func testAHistoryAloneIsSomethingToDelete() {
        let history = makeHistory()
        history.append(record("un"))
        XCTAssertTrue(ClearHistory.hasSomethingToDelete(ledger: ledger(history), journalURL: journalURL))
    }

    func testNothingLeftAfterClearing() throws {
        let history = makeHistory()
        history.append(record("un"))
        appendJournal("un")

        try ClearHistory.run(ledger: ledger(history), journalURL: journalURL, defaults: defaults)

        XCTAssertFalse(ClearHistory.hasSomethingToDelete(ledger: ledger(history), journalURL: journalURL))
    }
}
