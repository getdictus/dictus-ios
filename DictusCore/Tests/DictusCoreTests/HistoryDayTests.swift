// The days the iPad History column groups its list by (#1347).
import XCTest
@testable import DictusCore

final class HistoryDayTests: XCTestCase {

    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Paris") ?? .current
        return calendar
    }()

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12, _ minute: Int = 0) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(
            year: year, month: month, day: day, hour: hour, minute: minute
        )))
    }

    private func record(_ text: String, _ date: Date) -> TranscriptionRecord {
        TranscriptionRecord(text: text, language: "fr", durationSeconds: 3, createdAt: date, sttProvider: "PK")
    }

    private func texts(_ days: [HistoryDay]) -> [[String]] {
        days.map { $0.records.map(\.text) }
    }

    private func title(_ day: Date, now: Date, _ locale: String) throws -> String {
        let days = HistoryDay.days(of: [record("a", day)], calendar: calendar)
        return try XCTUnwrap(days.first).title(now: now, calendar: calendar, locale: Locale(identifier: locale))
    }

    // MARK: - Grouping

    func testAnEmptyHistoryHasNoDay() {
        XCTAssertTrue(HistoryDay.days(of: [], calendar: calendar).isEmpty)
    }

    func testRecordsAreGroupedByDayInTheirOwnOrder() throws {
        let days = HistoryDay.days(of: [
            record("today 2", try date(2026, 12, 24, 11)),
            record("today 1", try date(2026, 12, 24, 9)),
            record("yesterday", try date(2026, 12, 23)),
            record("older", try date(2026, 12, 6))
        ], calendar: calendar)
        XCTAssertEqual(texts(days), [["today 2", "today 1"], ["yesterday"], ["older"]])
    }

    /// Two minutes apart, on either side of the user's own midnight.
    func testTheDayChangesAtMidnightInTheCalendarsTimeZone() throws {
        let days = HistoryDay.days(of: [
            record("after", try date(2026, 12, 24, 0, 1)),
            record("before", try date(2026, 12, 23, 23, 59))
        ], calendar: calendar)
        XCTAssertEqual(texts(days), [["after"], ["before"]])
    }

    /// A voice note keeps the moment it was received, and is saved when it is transcribed.
    func testAVoiceNoteReceivedYesterdayDoesNotCutTodayInTwo() throws {
        let days = HistoryDay.days(of: [
            record("today 2", try date(2026, 12, 24, 11)),
            record("note received yesterday", try date(2026, 12, 23, 22)),
            record("today 1", try date(2026, 12, 24, 9))
        ], calendar: calendar)
        XCTAssertEqual(texts(days), [["today 2", "today 1"], ["note received yesterday"]])
    }

    // MARK: - Titles

    func testTodayAndYesterdayAreNamedInTheFourLanguages() throws {
        let now = try date(2026, 12, 24, 9)
        let today = try date(2026, 12, 24, 1)
        let yesterday = try date(2026, 12, 23, 23)
        for (locale, names) in [
            "fr": ["Aujourd’hui", "Hier"], "en": ["Today", "Yesterday"],
            "de": ["Heute", "Gestern"], "es": ["Hoy", "Ayer"]
        ] {
            XCTAssertEqual([try title(today, now: now, locale), try title(yesterday, now: now, locale)], names)
        }
    }

    func testAnOlderDayIsADateInEveryLanguage() throws {
        let now = try date(2026, 12, 24)
        let twoDaysAgo = try date(2026, 12, 22)
        XCTAssertEqual(try title(twoDaysAgo, now: now, "fr"), "22 décembre")
        XCTAssertEqual(try title(twoDaysAgo, now: now, "en_US"), "December 22")
        XCTAssertEqual(try title(twoDaysAgo, now: now, "de"), "22. Dezember")
        XCTAssertEqual(try title(twoDaysAgo, now: now, "es"), "22 de diciembre")
    }

    func testAnotherYearIsWritten() throws {
        XCTAssertEqual(try title(try date(2025, 12, 31), now: try date(2026, 1, 5), "fr"), "31 décembre 2025")
    }

    /// The last day of a year is still yesterday on the first day of the next.
    func testYesterdayWinsOverTheYear() throws {
        XCTAssertEqual(try title(try date(2025, 12, 31), now: try date(2026, 1, 1), "fr"), "Hier")
    }

    /// A record dated ahead of the clock (the user moved it back) is not called today.
    func testAFutureDayIsADate() throws {
        XCTAssertEqual(try title(try date(2026, 12, 25), now: try date(2026, 12, 24), "fr"), "25 décembre")
    }
}
