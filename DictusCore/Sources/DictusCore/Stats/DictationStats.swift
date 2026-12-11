// DictusCore/Sources/DictusCore/Stats/DictationStats.swift
// The figures the dictation stats show (#728), computed from what is already on the iPhone.
import Foundation

/// What the Home figure, the Pro stats screen and the share image say, from the per-day
/// counts of `DictationTally`.
///
/// Every figure is computed here, on the iPhone, from integers already stored for every
/// user since 2.0.0. Nothing is written and nothing leaves the device.
///
/// ### The rules, each in one place so it is easy to change (#728, decisions to confirm)
///
/// - **The window is the last `windowDays` days, today included**, not the calendar week:
///   a calendar week would read zero every Monday morning.
/// - **A streak is a run of consecutive days with at least one word dictated.** The
///   current one still counts when the user has not dictated *yet* today: it ends at
///   today or yesterday, and breaks only once a whole day has passed with nothing.
/// - **Speaking pace is words over minutes of audio**, all days together, shown only
///   from `minimumAudioSecondsForPace` of audio: two seconds of "ok" is not a pace.
/// - **Time saved is `TimeSavedEstimate`**: typing the words at 52.24 words per minute,
///   minus the time spent saying them. Its formula and its source are there.
public struct DictationStats: Equatable, Sendable {

    /// One calendar day of the window.
    public struct Day: Equatable, Sendable {
        /// `DictationTally.dayKey`, e.g. `"2026-11-29"`.
        public let key: String
        /// Noon of that day in the user's time zone: a date to format, safe from the
        /// daylight-saving edges a midnight can fall on.
        public let date: Date
        public let totals: DictationTally.Totals
    }

    /// Days in the Home figure's window, today included.
    public static let windowDays = 7

    /// Below this, `speakingPace` is nil.
    public static let minimumAudioSecondsForPace = 60

    /// The window, oldest first, today last. Always `windowDays` entries.
    public let lastDays: [Day]
    /// The window summed: the Home figure.
    public let window: DictationTally.Totals
    /// Every stored day summed.
    public let lifetime: DictationTally.Totals
    /// Consecutive active days ending today, or yesterday when today has nothing yet.
    public let currentStreak: Int
    /// The longest run of consecutive active days ever stored.
    public let longestStreak: Int
    /// Days with at least one word dictated.
    public let activeDays: Int

    /// - Parameters:
    ///   - days: `DictationTally.dailyTotals`, keyed by `DictationTally.dayKey`.
    ///   - now: the moment the figures are read at.
    ///   - calendar: the user's; only its time zone is used, as for `dayKey`.
    public init(days: [String: DictationTally.Totals], now: Date, calendar: Calendar) {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        let active = days.filter { $0.value.words > 0 }

        func noon(daysBefore offset: Int) -> Date {
            let day = gregorian.date(byAdding: .day, value: -offset, to: now) ?? now
            return gregorian.date(bySettingHour: 12, minute: 0, second: 0, of: day) ?? day
        }
        func key(daysBefore offset: Int) -> String {
            DictationTally.dayKey(for: noon(daysBefore: offset), calendar: gregorian)
        }

        lastDays = (0..<Self.windowDays).reversed().map { offset in
            let key = key(daysBefore: offset)
            return Day(key: key, date: noon(daysBefore: offset), totals: active[key] ?? .zero)
        }
        window = Self.sum(lastDays.map(\.totals))
        lifetime = Self.sum(Array(active.values))
        activeDays = active.count

        // Today may still be empty without breaking the run.
        var offset = active[key(daysBefore: 0)] == nil ? 1 : 0
        var current = 0
        while current < active.count, active[key(daysBefore: offset)] != nil {
            current += 1
            offset += 1
        }
        currentStreak = current
        longestStreak = max(current, Self.longestRun(of: Set(active.keys), calendar: gregorian))
    }

    /// The stats as they stand now, from the App Group.
    public static func current(now: Date = Date(), calendar: Calendar = .current) -> DictationStats {
        DictationStats(days: DictationTally.dailyTotals(), now: now, calendar: calendar)
    }

    // MARK: - Derived figures

    /// Whether Home shows the figure: only with something dictated in the window. A
    /// figure of zeros would read as a reproach, the recap's reason for hiding its own
    /// (`ProTrialUsage.Snapshot.isEmpty`).
    public var showsHomeFigure: Bool { window.words > 0 }

    /// Estimated time saved over the window, nil under a minute.
    public var windowTimeSaved: TimeSavedEstimate.Rounded? { Self.timeSaved(window) }

    /// Estimated time saved over every stored day, nil under a minute.
    public var lifetimeTimeSaved: TimeSavedEstimate.Rounded? { Self.timeSaved(lifetime) }

    /// Words per minute of audio, rounded, over every stored day. Nil below
    /// `minimumAudioSecondsForPace`.
    public var speakingPace: Int? {
        guard lifetime.audioSeconds >= Self.minimumAudioSecondsForPace else { return nil }
        return Int((Double(lifetime.words) / (Double(lifetime.audioSeconds) / 60)).rounded())
    }

    // MARK: - Languages

    /// One language's part of the dictations in the History.
    public struct LanguageShare: Equatable, Sendable {
        /// The language measured on the text (`DictationLanguageDetector`): `"fr"`, `"en"`,
        /// any code the recognizer knows. Never `TranscriptionRecord.autoDetectedCode`.
        public let code: String
        public let words: Int
        /// `words` over every classified dictation's words, 0 to 1.
        public let fraction: Double
    }

    /// The languages of the History's dictations, and how many were too short to tell.
    public struct LanguageBreakdown: Equatable, Sendable {
        /// Most dictated first. Empty when no dictation could be classified.
        public let shares: [LanguageShare]
        /// Dictations left out of `shares`: too short, or too unsure, to classify.
        public let unclassifiedDictations: Int

        public static let empty = LanguageBreakdown(shares: [], unclassifiedDictations: 0)
    }

    /// Words per language over `records`, most dictated first, the language being the one
    /// `language` gives for each record: measured on its text, never the language setting
    /// (`DictationLanguageCache`).
    ///
    /// From the History, because the tally stores no language: so the languages cover
    /// the dictations the History kept (Pro, History on, its last 200), not the tally's
    /// days. The screen says so. Shared voice notes are left out for the tally's reason:
    /// they are often someone else's voice. An undetermined dictation is counted apart,
    /// in neither the words nor the denominator.
    public static func languages(in records: [TranscriptionRecord],
                                 language: (TranscriptionRecord) -> String) -> LanguageBreakdown {
        var words: [String: Int] = [:]
        var unclassified = 0
        for record in records where record.source == .dictation {
            let code = language(record)
            guard code != DictationLanguageDetector.undetermined,
                  code != TranscriptionRecord.autoDetectedCode else {
                unclassified += 1
                continue
            }
            words[code, default: 0] += DictationTally.wordCount(of: record.text)
        }
        let total = words.values.reduce(0, +)
        guard total > 0 else { return LanguageBreakdown(shares: [], unclassifiedDictations: unclassified) }
        let shares = words
            .filter { _, count in count > 0 }
            .sorted { lhs, rhs in lhs.value != rhs.value ? lhs.value > rhs.value : lhs.key < rhs.key }
            .map { code, count in LanguageShare(code: code, words: count, fraction: Double(count) / Double(total)) }
        return LanguageBreakdown(shares: shares, unclassifiedDictations: unclassified)
    }

    #if DEBUG
    /// Debug only: 21 days of made-up counts ending today, for the seeded screenshots of
    /// #728 (`-DictusDebugSeedDictationStats YES`). A gap 5 days ago, so the current
    /// streak (5) and the longest (15, before the gap) differ from each other and from the
    /// 20 active days. Audio at about 140 words per minute.
    public static func debugSeedDays(now: Date, calendar: Calendar) -> [String: DictationTally.Totals] {
        let words = [385, 390, 520, 355, 330, 0, 280, 300, 450, 260, 340, 610, 340,
                     220, 180, 400, 350, 290, 310, 270, 330]
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        var days: [String: DictationTally.Totals] = [:]
        for (offset, count) in words.enumerated() where count > 0 {
            let date = gregorian.date(byAdding: .day, value: -offset, to: now) ?? now
            days[DictationTally.dayKey(for: date, calendar: gregorian)] =
                DictationTally.Totals(words: count, audioSeconds: count * 60 / 140)
        }
        return days
    }
    #endif

    // MARK: - Helpers

    private static func sum(_ totals: [DictationTally.Totals]) -> DictationTally.Totals {
        DictationTally.Totals(words: totals.reduce(0) { $0 + $1.words },
                              audioSeconds: totals.reduce(0) { $0 + $1.audioSeconds })
    }

    private static func timeSaved(_ totals: DictationTally.Totals) -> TimeSavedEstimate.Rounded? {
        TimeSavedEstimate.rounded(seconds: TimeSavedEstimate.seconds(words: totals.words,
                                                                     audioSeconds: totals.audioSeconds))
    }

    /// The longest run of keys that follow each other day by day.
    private static func longestRun(of keys: Set<String>, calendar: Calendar) -> Int {
        var longest = 0
        for key in keys {
            // Count only from the first day of a run.
            guard let date = noon(of: key, calendar: calendar),
                  let previous = calendar.date(byAdding: .day, value: -1, to: date),
                  !keys.contains(DictationTally.dayKey(for: previous, calendar: calendar)) else { continue }
            var length = 1
            var next = calendar.date(byAdding: .day, value: 1, to: date)
            while let day = next, keys.contains(DictationTally.dayKey(for: day, calendar: calendar)) {
                length += 1
                next = calendar.date(byAdding: .day, value: 1, to: day)
            }
            longest = max(longest, length)
        }
        return longest
    }

    /// Noon of a `dayKey` in `calendar`'s time zone, or nil for a key that is not one.
    private static func noon(of key: String, calendar: Calendar) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12))
    }
}
