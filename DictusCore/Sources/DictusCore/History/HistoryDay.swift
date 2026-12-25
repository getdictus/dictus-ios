// DictusCore/Sources/DictusCore/History/HistoryDay.swift
// The days the iPad History column groups its list by (#1347, iPad plan #783).
import Foundation

/// One day of the iPad History list: its heading, and the records under it (#1347).
///
/// WHY the grouping sorts, when the store already keeps its records newest first: the store
/// keeps them in the order they were saved, and a shared voice note carries the moment it was
/// received. One received yesterday and transcribed today is saved between two of today's
/// dictations, so cutting the list where the day changes would show today twice. Within a day,
/// a note received at 9 and transcribed after an 11 o'clock dictation belongs under it.
public struct HistoryDay: Identifiable, Equatable, Sendable {

    /// The first moment of the day, in the calendar the list was grouped with.
    public let start: Date

    /// The day's records, the latest first. Never empty.
    public let records: [TranscriptionRecord]

    public var id: Date { start }

    /// `records` by calendar day, the latest day first and the latest record first in each.
    /// Records of the same moment keep the order they were given.
    public static func days(
        of records: [TranscriptionRecord],
        calendar: Calendar = .current
    ) -> [HistoryDay] {
        Dictionary(grouping: records) { calendar.startOfDay(for: $0.createdAt) }
            .map { start, records in HistoryDay(start: start, records: latestFirst(records)) }
            .sorted { $0.start > $1.start }
    }

    /// The position settles a tie: `sorted` does not promise to keep equal elements in order.
    private static func latestFirst(_ records: [TranscriptionRecord]) -> [TranscriptionRecord] {
        records.enumerated()
            .sorted { ($0.element.createdAt, $1.offset) > ($1.element.createdAt, $0.offset) }
            .map(\.element)
    }

    /// "Today", "Yesterday", then the date, with its year once it is not this year's.
    ///
    /// Written by Foundation in the user's language, as the cards' own dates are: the words
    /// for the two latest days, the order of the parts and the month are the locale's, not
    /// strings of the catalogue.
    public func title(
        now: Date,
        calendar: Calendar = .current,
        locale: Locale = .current
    ) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = locale
        formatter.formattingContext = .beginningOfSentence

        let age = calendar.dateComponents([.day], from: start, to: calendar.startOfDay(for: now)).day
        // Only these two: some languages also have a word for the day before yesterday
        // ("Avant-hier"), others do not, and the list should read the same in all of them.
        if let age, (0...1).contains(age),
           // The formatter counts from the real clock, not from `now`.
           let sameAge = calendar.date(byAdding: .day, value: -age, to: Date()) {
            formatter.dateStyle = .long
            formatter.timeStyle = .none
            formatter.doesRelativeDateFormatting = true
            return formatter.string(from: sameAge)
        }
        let isThisYear = calendar.isDate(start, equalTo: now, toGranularity: .year)
        formatter.setLocalizedDateFormatFromTemplate(isThisYear ? "dMMMM" : "dMMMMyyyy")
        return formatter.string(from: start)
    }
}
