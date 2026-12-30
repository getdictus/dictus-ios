// DictusCore/Tests/DictusCoreTests/ClearedDictationTests.swift
// What "Clear history" does to the dictated text shared with the keyboard (#1441).
import XCTest
@testable import DictusCore

/// A dictation on its way (handed over at most 5 s ago, or claimed and not expired) is typed
/// once, then goes. Any other text goes at once, and none comes back.
@MainActor
final class ClearedDictationTests: XCTestCase {

    private let dictated = "rendez-vous chez le dentiste"
    private let policy = TranscriptionLanguagePolicy(
        mode: .followKeyboard, keyboardLanguage: .french, engine: .parakeet, modelIdentifier: "parakeet-tdt-0.6b-v3")
    private let suite = "dictus.tests.clearedDictation.\(UUID().uuidString)"
    private var defaults: UserDefaults!

    override func setUpWithError() throws {
        defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suite)
    }

    /// Every shared value that holds the text: one added later is seen too.
    private func holdingTheText(_ text: String? = nil) -> [String] {
        var names: [String] = []
        for (name, value) in defaults.persistentDomain(forName: suite) ?? [:] {
            let stored = (value as? Data).map { String(bytes: $0, encoding: .utf8) ?? "" } ?? "\(value)"
            if stored.contains(text ?? dictated) { names.append(name) }
        }
        return names.sorted()
    }

    private func instant(_ seconds: TimeInterval, clock: TimeInterval = 0) -> SharedInstant {
        SharedInstant(date: start.date + seconds + clock, uptime: start.uptime + seconds)
    }

    private let start = SharedInstant.now

    /// As DictusApp hands a dictation over, at `start`.
    private func handOff(_ text: String? = nil, clearNumber: Int? = nil) throws {
        defaults.set(text ?? dictated, forKey: SharedKeys.lastTranscription)
        defaults.set(text ?? dictated, forKey: SharedKeys.lastTranscriptionEngineRaw)
        defaults.set(try JSONEncoder().encode(policy), forKey: SharedKeys.lastTranscriptionPolicy)
        defaults.set(start.date, forKey: SharedKeys.lastTranscriptionTimestamp)
        defaults.set(start.uptime, forKey: SharedKeys.lastTranscriptionUptime)
        defaults.set(clearNumber, forKey: SharedKeys.lastTranscriptionClearNumber)
    }

    /// As the keyboard claims it, at `start`.
    @discardableResult
    private func claim(_ text: String? = nil, clock: TimeInterval = 0) -> PendingDictation {
        let pending = PendingDictation(
            raw: text ?? dictated, policy: policy, recordingDuration: 3, documentIdentifier: "field",
            claimedAt: start.date + clock, claimedUptime: start.uptime, clearNumber: nil)
        PendingDictationChannel.store(pending, in: defaults)
        return pending
    }

    // MARK: - What goes at once

    func testATextOfAFinishedDictationGoesAtOnce() throws {
        let endings: [(name: String, finish: () throws -> Void)] = [
            ("dictated in the app", { self.defaults.set(self.dictated, forKey: SharedKeys.lastTranscription) }),
            ("typed by the keyboard", { PolishedTextChannel.record(.inserted(self.dictated), in: self.defaults) }),
            ("refused by the document", {
                PolishedTextChannel.record(.refused(self.dictated), in: self.defaults)
                RecoveredTranscriptionChannel.note(.refused(self.dictated), in: self.defaults)
            }),
            ("keyboard killed as it took the text", {
                self.defaults.set(try JSONEncoder().encode(self.policy), forKey: SharedKeys.lastTranscriptionPolicy)
                self.defaults.set(self.dictated, forKey: SharedKeys.lastTranscriptionEngineRaw)
            })
        ]
        for ending in endings {
            defaults.removePersistentDomain(forName: suite)
            try ending.finish()
            XCTAssertTrue(ClearHistory.hasDictatedText(in: defaults), "\(ending.name): the button must be available")

            ClearHistory.deleteDictatedText(in: defaults)

            XCTAssertEqual(holdingTheText(), [], ending.name)
        }
    }

    // MARK: - What is on its way

    func testAClaimedDictationIsTypedOnceThenGoes() {
        let pending = claim()
        ClearHistory.deleteDictatedText(in: defaults, now: instant(1))

        XCTAssertEqual(PendingDictationChannel.current(in: defaults), pending, "the keyboard may type it")
        PendingDictationChannel.clear(in: defaults)
        PolishedTextChannel.record(.inserted(dictated), clearNumber: pending.clearNumber, in: defaults)
        XCTAssertNil(PendingDictationChannel.current(in: defaults), "typed twice")
        XCTAssertFalse(ClearHistory.hasDictatedText(in: defaults), "it goes without being asked again")

        ClearHistory.deleteTextFromBeforeAClear(in: defaults, now: instant(2))
        XCTAssertEqual(holdingTheText(), [])
    }

    func testAHandOffIsLeftFiveSecondsThenGoes() throws {
        try handOff()
        ClearHistory.deleteDictatedText(in: defaults, now: instant(1))
        XCTAssertEqual(holdingTheText(), [SharedKeys.lastTranscription], "the engine's own text is never typed")

        ClearHistory.deleteTextFromBeforeAClear(in: defaults, now: instant(4))
        XCTAssertEqual(UnclaimedHandoff.waitingRaw(in: defaults), dictated)

        ClearHistory.deleteTextFromBeforeAClear(in: defaults, now: instant(6))
        XCTAssertEqual(holdingTheText(), [])
    }

    /// The keyboard polishes a long dictation for longer than the 30 s a recovery may take.
    func testAClaimIsLeftForAsLongAsItsPolishMayTake() {
        let long = String(repeating: "mot ", count: 500)
        for (text, stillGood, over) in [(dictated, 29.0, 31.0), (long, 84, 86)] {
            defaults.removePersistentDomain(forName: suite)
            claim(text)
            ClearHistory.deleteDictatedText(in: defaults, now: instant(1))
            ClearHistory.deleteTextFromBeforeAClear(in: defaults, now: instant(stillGood))
            XCTAssertNotNil(PendingDictationChannel.current(in: defaults), "after \(stillGood) s")

            ClearHistory.deleteTextFromBeforeAClear(in: defaults, now: instant(over))
            XCTAssertNil(PendingDictationChannel.current(in: defaults), "after \(over) s")
        }
    }

    /// PR #1449. iOS suspends the keyboard, and its timer or its generation comes back late. With
    /// `.held` it types the text; the slot is what the App Group holds afterwards.
    func testAKeyboardThatComesBackLateTypesNothingFromBeforeTheClear() {
        let newer = PendingDictation(raw: "acheter du pain", policy: policy, recordingDuration: 3,
                                     documentIdentifier: "field", claimedAt: start.date + 40,
                                     claimedUptime: start.uptime + 40, clearNumber: 1)
        let sweep = { ClearHistory.deleteTextFromBeforeAClear(in: self.defaults, now: self.instant(31)) }
        let store = { PendingDictationChannel.store(newer, in: self.defaults) }
        let cases: [(name: String, clears: Bool, before: () -> Void, at: TimeInterval,
                     state: PendingDictation.ClaimState, slot: PendingDictation?)] = [
            ("swept by DictusApp", true, { _ = sweep() }, 45, .gone, nil),
            ("over, not swept yet", true, {}, 31, .overAfterAClear, nil),
            ("replaced by a newer dictation", true, store, 45, .gone, newer),
            ("still good after the clear", true, {}, 29, .held, nil),
            ("no clear", false, {}, 1, .held, nil),
            ("no clear, an hour old", false, {}, 3_600, .held, nil),
            ("no clear, withdrawn by DictusApp", false, { PendingDictationChannel.clear(in: self.defaults) }, 45, .gone, nil)
        ]
        for (name, clears, before, at, state, slot) in cases {
            defaults.removePersistentDomain(forName: suite)
            let pending = claim()
            if clears { ClearHistory.deleteDictatedText(in: defaults, now: instant(1)) }
            before()

            XCTAssertEqual(PendingDictationChannel.end(pending, in: defaults, now: instant(at)), state, name)
            XCTAssertEqual(PendingDictationChannel.current(in: defaults), slot, name)
        }
    }

    /// The text of such a dictation is offered to paste when only DictusApp withdrew it, and never
    /// after a clear.
    func testAWithdrawnDictationIsOfferedOnlyWithoutAClear() {
        for clears in [false, true] {
            defaults.removePersistentDomain(forName: suite)
            let pending = claim()
            if clears { ClearHistory.deleteDictatedText(in: defaults, now: instant(1)) }
            PendingDictationChannel.clear(in: defaults)
            XCTAssertEqual(PendingDictationChannel.end(pending, in: defaults, now: instant(45)), .gone)

            RecoveredTranscriptionChannel.note(.refused(pending.raw), clearNumber: pending.clearNumber, in: defaults)

            XCTAssertEqual(RecoveredTranscriptionChannel.offer(in: defaults, pastes: true), clears ? .none : .paste)
            XCTAssertEqual(RecoveredTranscriptionChannel.current(in: defaults), clears ? nil : dictated)
        }
    }

    /// What a keyboard that finds the text does with it. Without the paste pill, one from no
    /// clear is typed whatever its age (#881).
    func testAKeyboardTypesATextFromBeforeTheClearForFiveSecondsOnly() throws {
        try handOff()
        ClearHistory.deleteDictatedText(in: defaults, now: instant(1))
        for pastes in [true, false] {
            XCTAssertEqual(UnclaimedHandoff.disposition(in: defaults, now: instant(4), pastes: pastes), .type)
            XCTAssertEqual(UnclaimedHandoff.disposition(in: defaults, now: instant(4, clock: -3_600), pastes: pastes), .type)
            XCTAssertEqual(UnclaimedHandoff.disposition(in: defaults, now: instant(6), pastes: pastes), .offer)
        }
    }

    // MARK: - Without a clear

    /// Number 0: what a text of the version before leaves, and what this one writes, are read
    /// as before #1441, and nothing deletes them.
    func testWithoutAClearNothingChanges() async throws {
        try handOff()
        defaults.removeObject(forKey: SharedKeys.lastTranscriptionUptime)
        for pastes in [true, false] {
            for age in [-3_600.0, -1, 0, 4, 6, 3_600] {
                XCTAssertEqual(
                    UnclaimedHandoff.disposition(in: defaults, now: instant(age), pastes: pastes),
                    UnclaimedHandoff.disposition(handedOffAt: Date(timeIntervalSince1970: start.date),
                                                 now: Date(timeIntervalSince1970: start.date + age), pastes: pastes),
                    "age=\(age) pastes=\(pastes)")
            }
        }
        // As the version before wrote it: no number, and no time since the start.
        let old = try JSONEncoder().encode(PendingDictation(
            raw: dictated, policy: policy, recordingDuration: 3, documentIdentifier: "field", claimedAt: start.date))
        XCTAssertFalse(try XCTUnwrap(String(bytes: old, encoding: .utf8)).contains("clear"))
        defaults.set(old, forKey: SharedKeys.pendingDictation)
        PolishedTextChannel.record(.refused(dictated), clearNumber: 0, in: defaults)
        RecoveredTranscriptionChannel.note(.refused(dictated), clearNumber: 0, in: defaults)
        let before = try XCTUnwrap(defaults.persistentDomain(forName: suite)) as NSDictionary
        XCTAssertFalse(before.allKeys.contains { "\($0)".lowercased().contains("clearnumber") }, "\(before.allKeys)")

        ClearHistory.deleteTextFromBeforeAClear(in: defaults, now: instant(3_600))

        XCTAssertEqual(try XCTUnwrap(defaults.persistentDomain(forName: suite)) as NSDictionary, before)
        XCTAssertEqual(PendingDictationChannel.current(in: defaults)?.raw, dictated)
        XCTAssertEqual(PolishedTextChannel.read(from: defaults), .refused(dictated))
        XCTAssertEqual(RecoveredTranscriptionChannel.offer(in: defaults, pastes: true), .paste)

        let journal = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).jsonl")
        defer { try? FileManager.default.removeItem(at: journal) }
        let sink = AppendOnlyPolishEventSink(url: journal, defaults: defaults)
        await AppendOnlyPolishEventSink.$clearNumber.withValue(0) { await sink.record(event(dictated)) }
        let line = try String(contentsOf: journal, encoding: .utf8)
        XCTAssertFalse(line.contains("clearNumber"))
        PolishEventStore.pruneOldEntries(at: journal, defaults: defaults)
        XCTAssertEqual(try String(contentsOf: journal, encoding: .utf8), line)
    }

    // MARK: - DictusApp dies during the clear

    /// The history went, and DictusApp died before the number moved.
    func testAClearCutShortLeavesTheButtonAndASecondOneFinishes() throws {
        let files = FileManager.default.temporaryDirectory
        let journal = files.appendingPathComponent("\(UUID().uuidString).jsonl")
        let saved = files.appendingPathComponent("\(UUID().uuidString).json")
        defer { [journal, saved].forEach { try? FileManager.default.removeItem(at: $0) } }
        for hasJournal in [true, false] {
            defaults.removePersistentDomain(forName: suite)
            let history = TranscriptionHistoryStore(fileURL: saved, isEntitled: { true })
            history.append(TranscriptionRecord(text: dictated, policy: policy, duration: 3))
            let ledger = VoiceNoteLedger(queue: VoiceNoteQueueStore(storage: nil), history: history, deliveries: nil)
            if hasJournal { PolishEventStore.append(event(dictated), to: journal) }
            PolishedTextChannel.record(.inserted(dictated), in: defaults)

            _ = try ledger.clearHistory()

            XCTAssertTrue(history.isEmpty)
            XCTAssertEqual(defaults.integer(forKey: SharedKeys.clearNumber), 0)
            XCTAssertTrue(ClearHistory.hasDictatedText(in: defaults), "the button must be available")

            XCTAssertEqual(try ClearHistory.run(ledger: ledger, journalURL: journal, defaults: defaults).left, [])

            XCTAssertEqual(holdingTheText(), [])
            XCTAssertFalse(ClearHistory.hasDictatedText(in: defaults))
            XCTAssertFalse(ClearHistory.hasSomethingToDelete(ledger: ledger, journalURL: journal))
        }
    }

    // MARK: - The clock, and a restart

    /// PR #1369, J-5mq. The clock is an hour ahead when the user dictates and
    /// clears, then set back.
    func testAClockSetBackAfterTheClearDoesNotBringTheTextBack() {
        claim(clock: 3_600)
        ClearHistory.deleteDictatedText(in: defaults, now: instant(1, clock: 3_600))

        RecoveredTranscriptionChannel.note(.refused(dictated), clearNumber: nil, in: defaults)

        XCTAssertNil(RecoveredTranscriptionChannel.current(in: defaults))
        XCTAssertEqual(holdingTheText(), [SharedKeys.pendingDictation], "only the claim, which the keyboard ends")
        ClearHistory.deleteTextFromBeforeAClear(in: defaults, now: instant(31))
        XCTAssertEqual(holdingTheText(), [])
    }

    /// J-5mq, the other way: dated before the clear, but handed over after it.
    func testAClockSetBackDoesNotCostTheNextDictation() throws {
        ClearHistory.deleteDictatedText(in: defaults, now: instant(-1, clock: 3_600))
        let number = defaults.integer(forKey: SharedKeys.clearNumber)
        XCTAssertEqual(number, 1)
        try handOff(clearNumber: number)
        ClearHistory.deleteTextFromBeforeAClear(in: defaults, now: instant(3_700))
        XCTAssertEqual(UnclaimedHandoff.waitingRaw(in: defaults), dictated)

        RecoveredTranscriptionChannel.note(.refused(dictated), clearNumber: number, in: defaults)
        XCTAssertEqual(RecoveredTranscriptionChannel.current(in: defaults), dictated)
    }

    /// The five seconds are real ones: the clock moving does not cost the user the text.
    func testAClockSetBackDuringTheFiveSecondsLeavesTheHandOff() throws {
        try handOff()
        ClearHistory.deleteDictatedText(in: defaults, now: instant(1, clock: -3_600))
        XCTAssertEqual(UnclaimedHandoff.waitingRaw(in: defaults), dictated)

        ClearHistory.deleteTextFromBeforeAClear(in: defaults, now: instant(6, clock: -3_600))
        XCTAssertEqual(holdingTheText(), [])
    }

    /// Started again since the hand-off: nobody waits for the text, whatever the clock says.
    func testARestartEndsTheFiveSeconds() throws {
        for clock in [40.0, 2] {
            try handOff()
            ClearHistory.deleteDictatedText(in: defaults, now: SharedInstant(date: start.date + clock, uptime: 20))
            XCTAssertEqual(holdingTheText(), [], "clock=\(clock)")
        }
    }

    // MARK: - Written at the same moment as the clear

    /// J-5mx. The keyboard had decided to offer the text, and iOS suspended it before it wrote.
    /// Its write lands after the clear.
    func testARefusalWrittenDuringTheClearIsNeverOffered() {
        RecoveredTranscriptionChannel.note(.refused(dictated), clearNumber: nil, in: defaults)
        let late = (defaults.persistentDomain(forName: suite) ?? [:]).filter { $0.0.contains("recovered") }
        XCTAssertFalse(late.isEmpty)
        ClearHistory.deleteDictatedText(in: defaults)
        for (name, value) in late { defaults.set(value, forKey: name) }

        XCTAssertNil(RecoveredTranscriptionChannel.current(in: defaults))
        XCTAssertEqual(RecoveredTranscriptionChannel.offer(in: defaults, pastes: true), .none)
        XCTAssertEqual(RecoveredTranscriptionChannel.offer(in: defaults, pastes: false), .none)
        ClearHistory.deleteTextFromBeforeAClear(in: defaults)
        XCTAssertEqual(holdingTheText(), [])
    }

    // MARK: - The next dictation

    /// By the keyboard or in the app, also while the one from before the clear is not over.
    func testTheNextDictationKeepsItsText() throws {
        let next = "acheter du pain"
        for isHandedOff in [true, false] {
            defaults.removePersistentDomain(forName: suite)
            ClearHistory.deleteDictatedText(in: defaults, now: instant(-1))
            let number = defaults.integer(forKey: SharedKeys.clearNumber)
            try handOff(next, clearNumber: number)
            if !isHandedOff { defaults.removeObject(forKey: SharedKeys.lastTranscriptionPolicy) }
            // The one from before the clear ends only now.
            PolishedTextChannel.record(.inserted(dictated), clearNumber: number - 1, in: defaults)

            ClearHistory.deleteTextFromBeforeAClear(in: defaults, now: instant(60))

            XCTAssertEqual(holdingTheText(), [], "handedOff=\(isHandedOff)")
            XCTAssertEqual(holdingTheText(next), [SharedKeys.lastTranscription, SharedKeys.lastTranscriptionEngineRaw],
                           "handedOff=\(isHandedOff)")

            PolishedTextChannel.record(.inserted(next), clearNumber: number, in: defaults)
            ClearHistory.deleteTextFromBeforeAClear(in: defaults, now: instant(60))
            XCTAssertEqual(PolishedTextChannel.read(from: defaults), .inserted(next))
        }
    }

    // MARK: - The polish journal

    private func event(_ text: String) -> PolishDebugEntry {
        PolishDebugEntry(raw: text, polished: text, metrics: PolishMetrics(
            engine: "apple-fm", mode: "natural", targetLanguage: .french, detectedLanguage: "fr",
            rawCharCount: 28, polishedCharCount: 28, latencyMs: 1, outcome: .success))
    }

    /// The keyboard writes the journal when the generation ends, which can be after the clear
    /// emptied it: the text would stay seven days.
    func testTheJournalKeepsNoDictationFromBeforeTheClear() async {
        let journal = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).jsonl")
        defer { try? FileManager.default.removeItem(at: journal) }
        let sink = AppendOnlyPolishEventSink(url: journal, defaults: defaults)
        ClearHistory.deleteDictatedText(in: defaults)
        let number = defaults.integer(forKey: SharedKeys.clearNumber)

        await AppendOnlyPolishEventSink.$clearNumber.withValue(number - 1) { await sink.record(event(dictated)) }
        XCTAssertFalse(PolishEventStore.hasEntries(at: journal))

        await AppendOnlyPolishEventSink.$clearNumber.withValue(number) { await sink.record(event("acheter du pain")) }
        XCTAssertEqual(PolishEventStore.readAll(applyingRetention: true, from: journal).last?.raw, "acheter du pain")
    }

    /// The clear comes between the keyboard's check and its write, which waits its turn on the
    /// file: the text must not land in the journal just emptied (#1448).
    func testAClearBetweenTheCheckAndTheWriteLeavesNoLine() async throws {
        let journal = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).jsonl")
        defer { try? FileManager.default.removeItem(at: journal) }
        try Data().write(to: journal)
        let sink = AppendOnlyPolishEventSink(url: journal, defaults: defaults)
        let line = event(dictated)
        var writing: Task<Void, Never>?
        NSFileCoordinator().coordinate(writingItemAt: journal, options: .forMerging, error: nil) { _ in
            writing = Task.detached {
                await AppendOnlyPolishEventSink.$clearNumber.withValue(0) { await sink.record(line) }
            }
            Thread.sleep(forTimeInterval: 0.5)
            ClearHistory.deleteDictatedText(in: defaults)
        }
        await writing?.value
        XCTAssertEqual(try String(contentsOf: journal, encoding: .utf8), "")
    }

    /// Written as the clear ran: the check came before it, the line after.
    func testAJournalLineWrittenDuringTheClearGoesAtTheNextPrune() async {
        let journal = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).jsonl")
        defer { try? FileManager.default.removeItem(at: journal) }
        let sink = AppendOnlyPolishEventSink(url: journal, defaults: defaults)
        await AppendOnlyPolishEventSink.$clearNumber.withValue(0) { await sink.record(event(dictated)) }
        XCTAssertTrue(PolishEventStore.hasEntries(at: journal))
        ClearHistory.deleteDictatedText(in: defaults)

        PolishEventStore.pruneOldEntries(at: journal, defaults: defaults)

        XCTAssertTrue(PolishEventStore.readAll(applyingRetention: false, from: journal).isEmpty)
    }

    /// The keyboard still reads the old number after the clear: the App Group's settings reach it
    /// late. Its line lands in the journal just emptied, DictusApp never shows it, and the next
    /// prune takes it off the disk (#1448).
    func testAKeyboardThatReadsTheNumberLateWritesALineThatIsNeverShownAndGoesAtTheNextPrune() async throws {
        let suiteOfTheKeyboard = "\(suite).keyboard"
        let late = try XCTUnwrap(UserDefaults(suiteName: suiteOfTheKeyboard))
        defer { late.removePersistentDomain(forName: suiteOfTheKeyboard) }
        for old in [nil, 4] as [Int?] {
            let journal = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).jsonl")
            defer { try? FileManager.default.removeItem(at: journal) }
            for settings in [defaults, late] { settings?.set(old, forKey: SharedKeys.clearNumber) }

            ClearHistory.deleteDictatedText(in: defaults)
            XCTAssertTrue(PolishEventStore.clear(at: journal))
            let sink = AppendOnlyPolishEventSink(url: journal, defaults: late)
            await AppendOnlyPolishEventSink.$clearNumber.withValue(old) { await sink.record(event(dictated)) }

            XCTAssertTrue(try String(contentsOf: journal, encoding: .utf8).contains(dictated), "old=\(String(describing: old))")
            for applyingRetention in [true, false] {
                XCTAssertTrue(PolishEventStore.readAll(applyingRetention: applyingRetention, from: journal, defaults: defaults)
                    .isEmpty, "old=\(String(describing: old))")
            }

            PolishEventStore.pruneOldEntries(at: journal, defaults: defaults)
            XCTAssertEqual(try String(contentsOf: journal, encoding: .utf8), "", "old=\(String(describing: old))")
        }
    }
}
