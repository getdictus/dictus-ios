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

    override func setUpWithError() throws {
        let tmp = FileManager.default.temporaryDirectory
        historyURL = tmp.appendingPathComponent("history-\(UUID().uuidString).json")
        journalURL = tmp.appendingPathComponent("polish-events-\(UUID().uuidString).jsonl")
    }

    override func tearDownWithError() throws {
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

    private let journalMetrics = PolishMetrics(
        engine: "apple-fm", mode: "natural", targetLanguage: .french,
        detectedLanguage: "fr", rawCharCount: 28, polishedCharCount: 28,
        latencyMs: 1, outcome: .success
    )

    private func appendJournal(_ raw: String) {
        let entry = PolishDebugEntry(
            raw: raw,
            vocabularyCorrected: raw,
            polished: raw,
            metrics: journalMetrics,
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

        try ClearHistory.run(ledger: ledger(history), journalURL: journalURL)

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

        try ClearHistory.run(ledger: ledger(history), journalURL: journalURL)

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

        XCTAssertFalse(try ClearHistory.run(ledger: ledger(history), journalURL: journalURL).journalCleared)
        XCTAssertTrue(history.isEmpty)
        XCTAssertTrue(ClearHistory.hasSomethingToDelete(history: history, journalURL: journalURL))

        try setWritable(true)
        XCTAssertTrue(try ClearHistory.run(ledger: ledger(history), journalURL: journalURL).journalCleared)
        XCTAssertEqual(journalBytes(), 0)

        // Nothing there to delete, and nowhere to write: that is not a failure.
        try FileManager.default.removeItem(at: journalURL)
        try setWritable(false)
        XCTAssertTrue(try ClearHistory.run(ledger: ledger(history), journalURL: journalURL).journalCleared)
    }

    // MARK: - Whether the row has anything to delete

    func testNothingToDeleteWithoutHistoryOrJournal() {
        XCTAssertFalse(ClearHistory.hasSomethingToDelete(history: makeHistory(), journalURL: journalURL))
        XCTAssertFalse(ClearHistory.hasSomethingToDelete(history: makeHistory(), journalURL: nil))
    }

    func testAJournalAloneIsSomethingToDelete() {
        appendJournal("un")
        XCTAssertTrue(ClearHistory.hasSomethingToDelete(history: makeHistory(), journalURL: journalURL),
                      "a user without Dictus Pro still has dictated text to delete")
    }

    func testAHistoryAloneIsSomethingToDelete() {
        let history = makeHistory()
        history.append(record("un"))
        XCTAssertTrue(ClearHistory.hasSomethingToDelete(history: history, journalURL: journalURL))
    }

    func testNothingLeftAfterClearing() throws {
        let history = makeHistory()
        history.append(record("un"))
        appendJournal("un")

        try ClearHistory.run(ledger: ledger(history), journalURL: journalURL)

        XCTAssertFalse(ClearHistory.hasSomethingToDelete(history: history, journalURL: journalURL))
    }

    // MARK: - The keyboard's texts that were not typed (#933)

    func testEachUntypedTextIsSomethingToDeleteAndGoes() throws {
        let suite = "dictus.tests.clearHistory"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        let container = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer {
            defaults.removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: container)
        }
        let policy = TranscriptionLanguagePolicy(
            mode: .followKeyboard, keyboardLanguage: .french, engine: .parakeet, modelIdentifier: "parakeet-tdt-0.6b-v3")
        let pending = PendingDictation(raw: "bonjour", policy: policy, recordingDuration: 3, documentIdentifier: nil, claimedAt: 1_000)
        let leaveText: [String: () -> Void] = [
            "offered": { RecoveredTranscriptionChannel.note(.refused("bonjour"), in: defaults) },
            "expired": { PendingDictationChannel.store(pending, in: defaults) },
            "never taken": {
                defaults.set("bonjour", forKey: SharedKeys.lastTranscription)
                defaults.set(Data([1]), forKey: SharedKeys.lastTranscriptionPolicy)
            }
        ]
        for (name, leave) in leaveText {
            defaults.removePersistentDomain(forName: suite)
            XCTAssertFalse(ClearHistory.hasUntypedText(in: defaults), name)
            leave()
            XCTAssertTrue(ClearHistory.hasUntypedText(in: defaults), name)

            ClearHistory.deleteUntypedText(in: defaults, container: container)

            XCTAssertFalse(ClearHistory.hasUntypedText(in: defaults), name)
        }
        PendingDictationChannel.store(pending, in: defaults)
        XCTAssertFalse(PendingDictationChannel.conclude(pending, in: defaults, container: container),
                       "a keyboard that comes back to an expired one types nothing")
    }

    // MARK: - A dictation the keyboard is still finishing

    private let dictated = "rendez-vous chez le dentiste"
    private let sharedPolicy = TranscriptionLanguagePolicy(
        mode: .followKeyboard, keyboardLanguage: .french, engine: .parakeet, modelIdentifier: "parakeet-tdt-0.6b-v3")

    /// An App Group of its own, and a folder for the endings' markers.
    private struct SharedStorage {
        let defaults: UserDefaults
        let container: URL
        let suite: String
    }

    private func makeSharedStorage() throws -> SharedStorage {
        let suite = "dictus.tests.clearShared.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        let container = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        addTeardownBlock {
            defaults.removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: container)
        }
        return SharedStorage(defaults: defaults, container: container, suite: suite)
    }

    /// The keyboard took the text and is polishing it, in front of its field, when the user
    /// clears the history. It must still get the right to type it, once.
    func testADictationTheKeyboardIsFinishingIsStillTypedOnce() throws {
        let shared = try makeSharedStorage()
        let defaults = shared.defaults, container = shared.container
        let pending = PendingDictation(raw: dictated, policy: sharedPolicy, recordingDuration: 3, documentIdentifier: "field")
        PendingDictationChannel.store(pending, in: defaults)

        ClearHistory.deleteUntypedText(in: defaults, container: container)

        XCTAssertTrue(pending.mayInsert(into: "field", keyboardIsAttached: true))
        XCTAssertTrue(PendingDictationChannel.conclude(pending, in: defaults, container: container),
                      "the keyboard lost the right to type a dictation it was finishing")
        XCTAssertFalse(PendingDictationChannel.conclude(pending, in: defaults, container: container), "typed twice")
    }

    private func handOff(_ ago: TimeInterval, in defaults: UserDefaults) throws {
        defaults.set(dictated, forKey: SharedKeys.lastTranscription)
        defaults.set(try JSONEncoder().encode(sharedPolicy), forKey: SharedKeys.lastTranscriptionPolicy)
        defaults.set(Date().timeIntervalSince1970 - ago, forKey: SharedKeys.lastTranscriptionTimestamp)
    }

    /// DictusApp has just written the text and the keyboard has not read it yet. Past the time
    /// in which a keyboard types it by itself, nobody is waiting for it.
    func testATextJustHandedToTheKeyboardIsLeftForItToType() throws {
        let defaults = try makeSharedStorage().defaults
        for (age, isLeft) in [(0.0, true), (UnclaimedHandoff.autoTypeWindow + 1, false)] {
            try handOff(age, in: defaults)
            ClearHistory.deleteUntypedText(in: defaults, container: nil)
            XCTAssertEqual(UnclaimedHandoff.waitingRaw(in: defaults), isLeft ? dictated : nil, "age=\(age)")
            XCTAssertNil(RecoveredTranscriptionChannel.current(in: defaults))
        }
    }

    /// Left to the keyboard by the clear, which then cannot type it: killed just before, or no
    /// longer in front of its field. Whoever ends it offers nothing, now or at a later launch.
    func testADictationLeftToTheKeyboardIsNeverOfferedAfterTheClear() throws {
        let handedOffAt = Date().timeIntervalSince1970 - 2
        // Taken before the clear, or just after it.
        for claimedAt in [handedOffAt + 0.1, handedOffAt + 4] {
            let pending = PendingDictation(raw: dictated, policy: sharedPolicy, recordingDuration: 3,
                                           documentIdentifier: "field", claimedAt: claimedAt, handedOffAt: handedOffAt)
            let endings: [String: (UserDefaults, URL) -> Void] = [
                "DictusApp's timer or its next launch": {
                    XCTAssertTrue(PendingDictationChannel.offerUnfinished(pending, in: $0, container: $1))
                },
                "the keyboard, its field gone": {
                    XCTAssertTrue(PendingDictationChannel.conclude(pending, in: $0, container: $1))
                    RecoveredTranscriptionChannel.note(.refused(self.dictated), handedOffAt: handedOffAt, in: $0)
                },
                "the keyboard, out of time": {
                    XCTAssertTrue(PendingDictationChannel.conclude(pending, in: $0, container: $1))
                    RecoveredTranscriptionChannel.note(unfinished: pending, in: $0)
                }
            ]
            for (name, end) in endings {
                let shared = try makeSharedStorage()
                PendingDictationChannel.store(pending, in: shared.defaults)
                ClearHistory.deleteUntypedText(in: shared.defaults, container: shared.container)
                XCTAssertFalse(ClearHistory.hasUntypedText(in: shared.defaults), "nothing more to clear")

                end(shared.defaults, shared.container)

                XCTAssertNil(PendingDictationChannel.current(in: shared.defaults), name)
                XCTAssertNil(RecoveredTranscriptionChannel.current(in: shared.defaults), name)
            }
        }
    }

    /// The same for a text no keyboard ever took, with the paste pill on or off.
    func testATextNoKeyboardTookIsNeitherTypedLateNorOffered() throws {
        let defaults = try makeSharedStorage().defaults
        try handOff(1, in: defaults)
        ClearHistory.deleteUntypedText(in: defaults, container: nil)
        XCTAssertFalse(ClearHistory.hasUntypedText(in: defaults))

        let handedOffAt = try XCTUnwrap(UnclaimedHandoff.handedOffAt(in: defaults))
        let wasCleared = ClearHistory.wasCleared(handedOffAt: handedOffAt.timeIntervalSince1970, in: defaults)
        XCTAssertTrue(wasCleared)
        for pastes in [true, false] {
            for (wait, expected) in [(2.0, UnclaimedHandoff.Disposition.type), (60, .offer)] {
                XCTAssertEqual(UnclaimedHandoff.disposition(
                    handedOffAt: handedOffAt, now: handedOffAt.addingTimeInterval(wait), pastes: pastes, wasCleared: wasCleared
                ), expected, "pastes=\(pastes) wait=\(wait)")
            }
        }
        XCTAssertEqual(UnclaimedHandoff.withdraw(in: defaults), dictated)
        XCTAssertNil(RecoveredTranscriptionChannel.current(in: defaults))
    }

    /// A clear says nothing of the dictations that come after it, nor once the clock went back.
    func testADictationAfterTheClearIsOfferedAsUsual() throws {
        for clearedIn in [-1.0, 3_600] {
            let defaults = try makeSharedStorage().defaults
            defaults.set(Date().timeIntervalSince1970 + clearedIn, forKey: SharedKeys.historyClearedAt)
            let pending = PendingDictation(raw: dictated, policy: sharedPolicy, recordingDuration: 3, documentIdentifier: nil)

            RecoveredTranscriptionChannel.note(unfinished: pending, in: defaults)

            XCTAssertNotNil(RecoveredTranscriptionChannel.current(in: defaults), "clearedIn=\(clearedIn)")
        }
    }

    // MARK: - The last text shared with the keyboard (#1441)

    /// The name of every shared value that holds the dictated text: one added later is seen too.
    private func namesHoldingTheText(_ shared: SharedStorage) -> [String] {
        var names: [String] = []
        for (name, value) in shared.defaults.persistentDomain(forName: shared.suite) ?? [:] {
            let text = (value as? Data).map { String(bytes: $0, encoding: .utf8) ?? "" } ?? "\(value)"
            if text.contains(dictated) { names.append(name) }
        }
        return names.sorted()
    }

    /// What each way a dictation can finish leaves in the App Group, as the app and the
    /// keyboard write it.
    func testClearLeavesNoSharedTextOfAFinishedDictation() throws {
        let endings: [(name: String, finish: (UserDefaults) throws -> Void)] = [
            ("dictated in the app", { $0.set(self.dictated, forKey: SharedKeys.lastTranscription) }),
            ("typed by the keyboard", { PolishedTextChannel.record(.inserted(self.dictated), in: $0) }),
            ("refused by the document", {
                PolishedTextChannel.record(.refused(self.dictated), in: $0)
                RecoveredTranscriptionChannel.note(.refused(self.dictated), in: $0)
            }),
            ("keyboard killed as it took the text", {
                $0.set(try JSONEncoder().encode(self.sharedPolicy), forKey: SharedKeys.lastTranscriptionPolicy)
                $0.set(self.dictated, forKey: SharedKeys.lastTranscriptionEngineRaw)
            })
        ]
        for ending in endings {
            let shared = try makeSharedStorage()
            try ending.finish(shared.defaults)
            XCTAssertFalse(namesHoldingTheText(shared).isEmpty, ending.name)
            XCTAssertTrue(ClearHistory.hasUntypedText(in: shared.defaults), "\(ending.name): the button must be available")

            ClearHistory.deleteUntypedText(in: shared.defaults, container: shared.container)

            XCTAssertEqual(namesHoldingTheText(shared), [], ending.name)
        }
    }

    /// The keyboard's text of a dictation, as it leaves it for the app, in an App Group where
    /// the history was cleared while that dictation was under way.
    private func recordAfterTheClear(_ ending: PolishedTextChannel.Ending, handedOffAt: TimeInterval,
                                     in defaults: UserDefaults) {
        ClearHistory.deleteUntypedText(in: defaults, container: nil)
        PolishedTextChannel.record(ending, handedOffAt: handedOffAt, in: defaults)
    }

    /// Left to the keyboard by the clear, typed or refused, then DictusApp died before it read
    /// the answer. Its next launch finds the text and deletes it.
    func testTheTextOfADictationFinishedAfterTheClearIsDeletedLater() throws {
        let handedOffAt = Date().timeIntervalSince1970 - 2
        for ending in [PolishedTextChannel.Ending.inserted(dictated), .refused(dictated)] {
            let shared = try makeSharedStorage()
            recordAfterTheClear(ending, handedOffAt: handedOffAt, in: shared.defaults)
            XCTAssertFalse(ClearHistory.hasUntypedText(in: shared.defaults), "the app deletes it without being asked again")

            ClearHistory.deleteClearedText(in: shared.defaults)

            XCTAssertEqual(namesHoldingTheText(shared), [], ending.logOutcome)
        }
    }

    /// The same for a text no keyboard ever took: left alone while a keyboard may type it.
    func testATextNoKeyboardTookIsDeletedOnceNoneMayTypeIt() throws {
        let shared = try makeSharedStorage()
        let defaults = shared.defaults
        try handOff(1, in: defaults)
        defaults.set(dictated, forKey: SharedKeys.lastTranscriptionEngineRaw)
        ClearHistory.deleteUntypedText(in: defaults, container: nil)
        XCTAssertEqual(namesHoldingTheText(shared), [SharedKeys.lastTranscription], "the engine's text is never typed")

        ClearHistory.deleteClearedText(in: defaults)
        XCTAssertEqual(UnclaimedHandoff.waitingRaw(in: defaults), dictated)

        ClearHistory.deleteClearedText(in: defaults, now: Date(timeIntervalSinceNow: UnclaimedHandoff.autoTypeWindow))
        XCTAssertEqual(namesHoldingTheText(shared), [])
    }

    /// A dictation made after the clear, by the keyboard or in the app, keeps its text, also
    /// when the one before the clear ends after it. So does any dictation once the clock went back.
    func testADictationAfterTheClearKeepsItsSharedText() throws {
        let next = "acheter du pain"
        for (name, clearedIn, hasPolicy) in [("keyboard", -60.0, true), ("app", -60, false), ("clock set back", 3_600, true)] {
            let shared = try makeSharedStorage()
            let defaults = shared.defaults
            let now = Date().timeIntervalSince1970
            defaults.set(now + clearedIn, forKey: SharedKeys.historyClearedAt)
            defaults.set(next, forKey: SharedKeys.lastTranscription)
            defaults.set(next, forKey: SharedKeys.lastTranscriptionEngineRaw)
            defaults.set(now - 20, forKey: SharedKeys.lastTranscriptionTimestamp)
            if hasPolicy {
                defaults.set(try JSONEncoder().encode(sharedPolicy), forKey: SharedKeys.lastTranscriptionPolicy)
            }
            // The one from before the clear ends only now.
            PolishedTextChannel.record(.inserted(dictated), handedOffAt: now - 80, in: defaults)

            ClearHistory.deleteClearedText(in: defaults)

            XCTAssertEqual(defaults.string(forKey: SharedKeys.lastTranscription), next, name)
            XCTAssertEqual(defaults.string(forKey: SharedKeys.lastTranscriptionEngineRaw), next, name)
            XCTAssertEqual(namesHoldingTheText(shared).isEmpty, clearedIn < 0, name)

            PolishedTextChannel.record(.inserted(next), handedOffAt: now - 20, in: defaults)
            ClearHistory.deleteClearedText(in: defaults)
            XCTAssertEqual(PolishedTextChannel.read(from: defaults), .inserted(next), name)
        }
    }

    /// The keyboard writes the polish journal when the generation ends, which can be after the
    /// clear emptied it: the text would stay seven days.
    func testTheJournalDoesNotGetADictationFromBeforeTheClear() async throws {
        let shared = try makeSharedStorage()
        let journal = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).jsonl")
        defer { try? FileManager.default.removeItem(at: journal) }
        let sink = AppendOnlyPolishEventSink(url: journal, defaults: shared.defaults)
        let clearedAt = Date().timeIntervalSince1970
        shared.defaults.set(clearedAt, forKey: SharedKeys.historyClearedAt)

        for (handedOffAt, isKept) in [(clearedAt - 1, false), (clearedAt + 0.001, true)] {
            await AppendOnlyPolishEventSink.$handedOffAt.withValue(handedOffAt) {
                await sink.record(PolishDebugEntry(raw: self.dictated, polished: nil, metrics: self.journalMetrics))
            }
            XCTAssertEqual(PolishEventStore.hasEntries(at: journal), isKept)
        }
    }
}
