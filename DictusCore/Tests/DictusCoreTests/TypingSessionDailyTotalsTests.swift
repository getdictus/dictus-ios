// DictusCore/Tests/DictusCoreTests/TypingSessionDailyTotalsTests.swift
// The typing measurement's daily totals (#1250 review): the day boundary at midnight in
// Paris, a switch change the same day, an undo credited to its correction's day and state,
// the 14-day purge, a damaged file, the Clear, the export lines.
import XCTest
@testable import DictusCore

final class TypingSessionDailyTotalsTests: XCTestCase {

    /// A UTC instant, `2026-12-14T22:59:00Z` style.
    private func utc(_ text: String) throws -> Date {
        try XCTUnwrap(ISO8601DateFormatter().date(from: text))
    }

    private func session(keys: Int = 10, backspaces: Int = 1, adaptive: Bool = true, retro: Bool = false,
                         autocorrections: Int = 0, undone: Int = 0, picked: Int = 0,
                         retroRevisions: Int = 0, retroUndone: Int = 0) -> TypingSessionCounters {
        var counters = TypingSessionCounters()
        counters.configured(adaptive: adaptive, retro: retro)
        for _ in 0..<keys { counters.keyTyped() }
        for _ in 0..<backspaces { counters.backspaced() }
        for index in 0..<autocorrections {
            counters.correctionApplied(.autocorrection)
            if index < undone { counters.correctionUndone() }
        }
        for _ in 0..<picked { counters.suggestionPicked() }
        for index in 0..<retroRevisions {
            counters.correctionApplied(.retroRevision)
            if index < retroUndone { counters.correctionUndone() }
        }
        return counters
    }

    // MARK: - Day boundary (Europe/Paris)

    /// Paris is UTC+1 in December: 22:59Z is 23:59 on the 14th, 23:01Z is 00:01 on the 15th.
    func testSessionsJustBeforeAndAfterParisMidnightLandOnTwoDays() throws {
        var totals = TypingSessionDailyTotals()
        totals.add(session(keys: 10), endedAt: try utc("2026-12-14T22:59:00Z"))
        totals.add(session(keys: 20), endedAt: try utc("2026-12-14T23:01:00Z"))
        XCTAssertEqual(totals.entries.map(\.day), ["2026-12-14", "2026-12-15"])
        XCTAssertEqual(totals.entries.map(\.keys), [10, 20])
    }

    /// Summer time: Paris is UTC+2, so 22:30Z is already the next day.
    func testTheDayFollowsSummerTime() throws {
        XCTAssertEqual(TypingSessionDailyTotals.day(of: try utc("2026-07-01T21:59:00Z")), "2026-07-01")
        XCTAssertEqual(TypingSessionDailyTotals.day(of: try utc("2026-07-01T22:30:00Z")), "2026-07-02")
    }

    // MARK: - Switch state

    func testASwitchChangeTheSameDayMakesTwoEntries() throws {
        var totals = TypingSessionDailyTotals()
        let morning = try utc("2026-12-14T08:00:00Z")
        let evening = try utc("2026-12-14T19:00:00Z")
        totals.add(session(keys: 10, adaptive: true), endedAt: morning)
        totals.add(session(keys: 5, adaptive: true), endedAt: morning)
        totals.add(session(keys: 7, adaptive: false), endedAt: evening)
        XCTAssertEqual(totals.entries.count, 2)
        let off = try XCTUnwrap(totals.entries.first { !$0.adaptive })
        let on = try XCTUnwrap(totals.entries.first { $0.adaptive })
        XCTAssertEqual(on.sessions, 2)
        XCTAssertEqual(on.keys, 15)
        XCTAssertEqual(off.sessions, 1)
        XCTAssertEqual(off.keys, 7)
    }

    func testRetroStateSplitsEntriesToo() throws {
        var totals = TypingSessionDailyTotals()
        let now = try utc("2026-12-14T08:00:00Z")
        totals.add(session(retro: true), endedAt: now)
        totals.add(session(retro: false), endedAt: now)
        XCTAssertEqual(totals.entries.map(\.retro), [false, true])
    }

    func testEveryCounterIsSummed() throws {
        var totals = TypingSessionDailyTotals()
        let now = try utc("2026-12-14T08:00:00Z")
        totals.add(session(keys: 40, backspaces: 3, autocorrections: 2, undone: 1, picked: 1,
                           retroRevisions: 1, retroUndone: 1), endedAt: now)
        totals.add(session(keys: 60, backspaces: 2, autocorrections: 3, undone: 0, picked: 2), endedAt: now)
        let entry = try XCTUnwrap(totals.entries.first)
        XCTAssertEqual(entry.sessions, 2)
        XCTAssertEqual(entry.keys, 100)
        XCTAssertEqual(entry.backspaces, 5)
        XCTAssertEqual(entry.autocorrections, 5)
        XCTAssertEqual(entry.autocorrectionsUndone, 1)
        XCTAssertEqual(entry.suggestionsPicked, 3)
        XCTAssertEqual(entry.retroRevisions, 1)
        XCTAssertEqual(entry.retroUndone, 1)
    }

    // MARK: - Undo attribution

    /// The keyboard's order at a session end (`TypingSessionLog.end`): one date for the
    /// totals and for the chip that may outlive the session.
    private func endSession(_ counters: inout TypingSessionCounters, in totals: inout TypingSessionDailyTotals,
                            at date: Date) {
        let session = counters
        _ = counters.end(at: date)
        totals.add(session, endedAt: date)
    }

    /// A revision made on the 14th with retro on, undone on the 15th after both switches went
    /// off: the undoing session's row counts the tap, the 14th's row counts the undo of its
    /// own revision, the one its undo rate needs.
    func testAnUndoIsCreditedToTheDayAndStateOfItsCorrection() throws {
        var counters = TypingSessionCounters()
        counters.configured(adaptive: true, retro: true)
        for _ in 0..<5 { counters.keyTyped() }
        counters.correctionApplied(.retroRevision)
        var totals = TypingSessionDailyTotals()
        endSession(&counters, in: &totals, at: try utc("2026-12-14T22:00:00Z"))

        counters.configured(adaptive: false, retro: false)
        counters.keyTyped()
        counters.correctionUndone()
        endSession(&counters, in: &totals, at: try utc("2026-12-15T08:00:00Z"))

        let origin = try XCTUnwrap(totals.entries.first { $0.day == "2026-12-14" })
        let undoing = try XCTUnwrap(totals.entries.first { $0.day == "2026-12-15" })
        XCTAssertEqual([origin.adaptive, origin.retro, undoing.adaptive, undoing.retro], [true, true, false, false])
        XCTAssertEqual([origin.retroRevisions, origin.retroUndone, origin.originRetroUndone], [1, 0, 1])
        XCTAssertEqual([undoing.retroRevisions, undoing.retroUndone, undoing.originRetroUndone], [0, 1, 0])
    }

    /// Same day, a switch flipped between the autocorrection and its undo.
    func testAnUndoAfterASwitchChangeIsCreditedToTheFormerState() throws {
        var counters = TypingSessionCounters()
        counters.configured(adaptive: true, retro: false)
        counters.correctionApplied(.autocorrection)
        var totals = TypingSessionDailyTotals()
        endSession(&counters, in: &totals, at: try utc("2026-12-14T08:00:00Z"))

        counters.configured(adaptive: false, retro: false)
        counters.correctionUndone()
        endSession(&counters, in: &totals, at: try utc("2026-12-14T09:00:00Z"))

        let on = try XCTUnwrap(totals.entries.first { $0.adaptive })
        let off = try XCTUnwrap(totals.entries.first { !$0.adaptive })
        XCTAssertEqual([on.autocorrections, on.autocorrectionsUndone, on.originAutocorrectionsUndone], [1, 0, 1])
        XCTAssertEqual([off.autocorrections, off.autocorrectionsUndone, off.originAutocorrectionsUndone], [0, 1, 0])
    }

    /// One session across Paris midnight: an autocorrection at 23:59 on the 14th, undone at
    /// 00:01, the keyboard dismissed at 00:02. Correction and undo land in the same entry,
    /// the 15th's, where the session's counts go: the rate is 1 / 1, with no undo left on the
    /// 14th without its correction.
    func testASessionAcrossMidnightKeepsTheUndoWithItsCorrection() throws {
        var counters = TypingSessionCounters()
        counters.configured(adaptive: true, retro: false)
        counters.keyTyped()
        counters.correctionApplied(.autocorrection) // 22:59Z, 23:59 in Paris
        counters.correctionUndone() // 23:01Z, 00:01 in Paris
        var totals = TypingSessionDailyTotals()
        endSession(&counters, in: &totals, at: try utc("2026-12-14T23:02:00Z"))

        XCTAssertEqual(totals.entries.map(\.day), ["2026-12-15"])
        let entry = try XCTUnwrap(totals.entries.first)
        XCTAssertEqual([entry.autocorrections, entry.autocorrectionsUndone, entry.originAutocorrectionsUndone], [1, 1, 1])
    }

    /// The chip's entry is the one its session went to, even when a later session ends on
    /// another day: a correction counted on the 15th (its session ended after midnight) and
    /// undone in a session of the 15th stays with the 15th.
    func testACarriedChipFollowsItsSessionsEntryNotTheClock() throws {
        var counters = TypingSessionCounters()
        counters.configured(adaptive: true, retro: true)
        counters.correctionApplied(.retroRevision) // before midnight
        var totals = TypingSessionDailyTotals()
        endSession(&counters, in: &totals, at: try utc("2026-12-14T23:02:00Z")) // 00:02 in Paris
        counters.correctionUndone()
        endSession(&counters, in: &totals, at: try utc("2026-12-15T07:00:00Z"))

        XCTAssertEqual(totals.entries.map(\.day), ["2026-12-15"])
        let entry = try XCTUnwrap(totals.entries.first)
        XCTAssertEqual([entry.sessions, entry.retroRevisions, entry.retroUndone, entry.originRetroUndone], [2, 1, 1, 1])
    }

    func testAnEmptySessionAddsNothing() throws {
        var totals = TypingSessionDailyTotals()
        totals.add(TypingSessionCounters(), endedAt: try utc("2026-12-14T08:00:00Z"))
        XCTAssertTrue(totals.entries.isEmpty)
    }

    // MARK: - Retention

    /// Fourteen days are kept, today included: on the 28th, the 15th stays and the 14th goes.
    func testDaysOlderThanFourteenAreDroppedAtTheNextWrite() throws {
        var totals = TypingSessionDailyTotals()
        totals.add(session(), endedAt: try utc("2026-12-14T08:00:00Z"))
        totals.add(session(), endedAt: try utc("2026-12-15T08:00:00Z"))
        totals.add(session(), endedAt: try utc("2026-12-27T08:00:00Z"))
        XCTAssertEqual(totals.entries.map(\.day), ["2026-12-14", "2026-12-15", "2026-12-27"])
        totals.add(session(), endedAt: try utc("2026-12-28T08:00:00Z"))
        XCTAssertEqual(totals.entries.map(\.day), ["2026-12-15", "2026-12-27", "2026-12-28"])
    }

    // MARK: - File

    func testRoundTripThroughJSON() throws {
        var totals = TypingSessionDailyTotals()
        totals.add(session(keys: 12, retro: true), endedAt: try utc("2026-12-14T08:00:00Z"))
        let decoded = TypingSessionDailyTotals.decoded(from: totals.encoded())
        XCTAssertEqual(decoded, totals)
    }

    func testADamagedFileStartsOverEmpty() {
        XCTAssertTrue(TypingSessionDailyTotals.decoded(from: Data("{\"entries\": [{\"day\": 3".utf8)).entries.isEmpty)
        XCTAssertTrue(TypingSessionDailyTotals.decoded(from: Data([0xFF, 0x00, 0x13])).entries.isEmpty)
        XCTAssertTrue(TypingSessionDailyTotals.decoded(from: nil).entries.isEmpty)
    }

    /// The store end to end on a temp file: two writes add up, and a damaged file is replaced
    /// by the next write instead of stopping it.
    func testStoreRecordsAndRecoversFromADamagedFile() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("TypingSession/typing-session-daily.json")
        let now = try utc("2026-12-14T08:00:00Z")

        TypingSessionDailyStore.record(session(keys: 10), endedAt: now, url: url)
        TypingSessionDailyStore.record(session(keys: 5), endedAt: now, url: url)
        XCTAssertEqual(TypingSessionDailyStore.read(url: url).entries.first?.keys, 15)

        try Data("not json".utf8).write(to: url)
        XCTAssertTrue(TypingSessionDailyStore.read(url: url).entries.isEmpty)
        TypingSessionDailyStore.record(session(keys: 3), endedAt: now, url: url)
        XCTAssertEqual(TypingSessionDailyStore.read(url: url).entries.first?.keys, 3)
    }

    /// The log's Clear empties the totals too, and the next session starts from zero.
    func testClearDeletesTheTotals() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("TypingSession/typing-session-daily.json")
        let now = try utc("2026-12-14T08:00:00Z")

        TypingSessionDailyStore.record(session(keys: 10), endedAt: now, url: url)
        TypingSessionDailyStore.clear(url: url)
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
        XCTAssertTrue(TypingSessionDailyStore.read(url: url).entries.isEmpty)

        TypingSessionDailyStore.record(session(keys: 4), endedAt: now, url: url)
        XCTAssertEqual(TypingSessionDailyStore.read(url: url).entries.map(\.keys), [4])
        // Clearing a missing file is harmless.
        TypingSessionDailyStore.clear(url: dir.appendingPathComponent("missing.json"))
    }

    // MARK: - Export

    func testTheExportLine() throws {
        var totals = TypingSessionDailyTotals()
        totals.add(session(keys: 42, backspaces: 3, adaptive: true, retro: false, autocorrections: 2, undone: 1,
                           picked: 1, retroRevisions: 1), endedAt: try utc("2026-12-14T08:00:00Z"))
        XCTAssertEqual(
            totals.exportSection,
            "\n=== Typing session daily totals (Europe/Paris, 14 days kept) ===\n"
                + "typingSessionDaily day=2026-12-14 adaptive=on retro=off sessions=1 keys=42 backspaces=3 "
                + "autocorrections=2 autocorrectionsUndone=1 suggestionsPicked=1 retroRevisions=1 retroUndone=0 "
                + "originAutocorrectionsUndone=1 originRetroUndone=0\n"
        )
    }

    func testAnEmptyExportSaysNone() {
        XCTAssertTrue(TypingSessionDailyTotals().exportSection.hasSuffix("===\nnone\n"))
    }
}
