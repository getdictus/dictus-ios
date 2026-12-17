// DictusCore/Tests/DictusCoreTests/DictationStatsTests.swift
// The figures of the dictation stats (#728): window, streaks, pace, time saved, languages.
//
// The days are given as a dictionary, never read from the App Group, and the calendar is
// pinned to UTC so a day boundary is where the test says it is (`DictationTallyTests`).
import XCTest
@testable import DictusCore

final class DictationStatsTests: XCTestCase {

    /// 2026-09-21 14:13:20 UTC.
    private let now = Date(timeIntervalSince1970: 1_790_000_000)
    private let day: TimeInterval = 86_400

    private var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        // swiftlint:disable:next force_unwrapping
        calendar.timeZone = TimeZone(identifier: "UTC")!  // A fixed, always-known identifier.
        return calendar
    }

    /// Days keyed as the tally keys them, `daysAgo` → (words, audio seconds).
    private func days(_ entries: [Int: (Int, Int)]) -> [String: DictationTally.Totals] {
        var result: [String: DictationTally.Totals] = [:]
        for (daysAgo, value) in entries {
            let dayKey = DictationTally.dayKey(for: now.addingTimeInterval(-Double(daysAgo) * day), calendar: utc)
            result[dayKey] = .init(words: value.0, audioSeconds: value.1)
        }
        return result
    }

    private func stats(_ entries: [Int: (Int, Int)]) -> DictationStats {
        DictationStats(days: days(entries), now: now, calendar: utc)
    }

    // MARK: - Window

    func testTheWindowIsTheLastSevenDaysTodayIncluded() {
        let stats = stats([0: (100, 40), 6: (50, 20), 7: (1_000, 400)])
        let dayKeys = stats.lastDays.map(\.key)

        XCTAssertEqual(dayKeys.count, 7)
        XCTAssertEqual(dayKeys.first, "2026-09-15", "six days ago, oldest first")
        XCTAssertEqual(dayKeys.last, "2026-09-21", "today, last")
        XCTAssertEqual(stats.lastDays.last?.totals, .init(words: 100, audioSeconds: 40))
        XCTAssertEqual(stats.window, .init(words: 150, audioSeconds: 60), "seven days ago is outside")
        XCTAssertEqual(stats.lifetime, .init(words: 1_150, audioSeconds: 460))
        XCTAssertTrue(stats.showsHomeFigure)
    }

    func testNothingInTheWindowHidesTheHomeFigure() {
        XCTAssertFalse(stats([8: (500, 200)]).showsHomeFigure, "older days only")
        XCTAssertFalse(stats([:]).showsHomeFigure, "nothing at all")
        XCTAssertEqual(stats([:]).lastDays.map(\.totals), Array(repeating: .zero, count: 7))
    }

    func testTimeSavedUsesTheStatedFormula() {
        // 2,340 words typed at 52.24 wpm = 2,687 s; minus 1,003 s spoken = 1,684 s = 28 min.
        XCTAssertEqual(TimeSavedEstimate.seconds(words: 2_340, audioSeconds: 1_003), 1_684)
        XCTAssertEqual(stats([0: (2_340, 1_003)]).windowTimeSaved, .minutes(28))
        XCTAssertNil(stats([0: (20, 10)]).windowTimeSaved, "under a minute says nothing")
    }

    // MARK: - Streaks

    func testTheCurrentStreakEndsToday() {
        let stats = stats([0: (10, 5), 1: (10, 5), 2: (10, 5), 4: (10, 5)])
        XCTAssertEqual(stats.currentStreak, 3)
        XCTAssertEqual(stats.activeDays, 4)
    }

    func testTheCurrentStreakSurvivesATodayWithNothingYet() {
        XCTAssertEqual(stats([1: (10, 5), 2: (10, 5)]).currentStreak, 2)
    }

    func testAWholeDayWithNothingBreaksTheCurrentStreak() {
        XCTAssertEqual(stats([2: (10, 5), 3: (10, 5)]).currentStreak, 0)
    }

    func testTheLongestStreakIsTheLongestRunEver() {
        let stats = stats([0: (10, 5), 1: (10, 5), 10: (1, 1), 11: (1, 1), 12: (1, 1), 13: (1, 1), 20: (1, 1)])
        XCTAssertEqual(stats.currentStreak, 2)
        XCTAssertEqual(stats.longestStreak, 4)
    }

    func testAStreakRunsAcrossAMonthEnd() {
        // Today is 2026-09-21: 20 to 22 days ago is 30 August to 1 September.
        XCTAssertEqual(stats([20: (1, 1), 21: (1, 1), 22: (1, 1)]).longestStreak, 3)
    }

    func testADayStoredWithZeroWordsIsNotActive() {
        let stats = stats([0: (0, 30), 1: (10, 5)])
        XCTAssertEqual(stats.activeDays, 1)
        XCTAssertEqual(stats.currentStreak, 1)
    }

    // MARK: - Pace

    func testSpeakingPaceIsWordsPerMinuteOfAudio() {
        XCTAssertEqual(stats([0: (300, 120), 3: (150, 60)]).speakingPace, 150)
    }

    func testSpeakingPaceNeedsAMinuteOfAudio() {
        XCTAssertNil(stats([0: (20, 59)]).speakingPace)
        XCTAssertEqual(stats([0: (20, 60)]).speakingPace, 20)
    }

    // MARK: - Languages

    func testLanguagesAreWordsPerLanguageMostFirst() {
        let records = [
            TranscriptionRecord(text: "un deux trois", language: "fr", durationSeconds: 2, sttProvider: "PK"),
            TranscriptionRecord(text: "quatre cinq", language: "fr", durationSeconds: 2, sttProvider: "PK"),
            TranscriptionRecord(text: "one two three", language: "en", durationSeconds: 2, sttProvider: "PK"),
            TranscriptionRecord(text: "someone else speaking here", language: "de", durationSeconds: 2,
                                sttProvider: "PK", source: .sharedFile)
        ]
        // The stub reads the setting so the arithmetic is tested alone; the real measure is
        // `DictationLanguageDetectorTests`.
        let languages = DictationStats.languages(in: records, language: \.language).shares

        XCTAssertEqual(languages.map(\.code), ["fr", "en"], "a shared voice note is not the user's dictation")
        XCTAssertEqual(languages.map(\.words), [5, 3])
        XCTAssertEqual(languages.first?.fraction ?? 0, 5.0 / 8.0, accuracy: 0.0001)
    }

    func testUndeterminedDictationsAreCountedApartAndLeftOutOfTheShares() {
        let records = [
            TranscriptionRecord(text: "un deux trois", language: "fr", durationSeconds: 2, sttProvider: "PK"),
            TranscriptionRecord(text: "ok", language: DictationLanguageDetector.undetermined,
                                durationSeconds: 1, sttProvider: "PK")
        ]
        let breakdown = DictationStats.languages(in: records, language: \.language)

        XCTAssertEqual(breakdown.shares.map(\.code), ["fr"])
        XCTAssertEqual(breakdown.shares.first?.fraction, 1, "the undetermined one is not in the denominator")
        XCTAssertEqual(breakdown.unclassifiedDictations, 1)
    }

    func testNoHistoryMeansNoLanguages() {
        XCTAssertEqual(DictationStats.languages(in: [], language: \.language), .empty)
    }

    // MARK: - Debug seed

    #if DEBUG
    func testTheDebugSeedGivesTheStreaksItsCommentPromises() {
        let seeded = DictationStats(days: DictationStats.debugSeedDays(now: now, calendar: utc), now: now, calendar: utc)
        XCTAssertEqual(seeded.currentStreak, 5)
        XCTAssertEqual(seeded.longestStreak, 15)
        XCTAssertEqual(seeded.activeDays, 20)
        XCTAssertEqual(seeded.window.words, 2_260)
    }
    #endif

    // MARK: - Switch

    func testTheSwitchIsOffByDefaultAndOffOutsideATestBuild() {
        let name = "dictus.tests.dictationStats.\(UUID().uuidString)"
        // swiftlint:disable:next force_unwrapping
        let defaults = UserDefaults(suiteName: name)!  // A fresh, non-App-Group suite name is always valid.
        defer { UserDefaults.standard.removePersistentDomain(forName: name) }

        XCTAssertFalse(KeyboardFeatureSettings(store: defaults, channel: .testBuild).isDictationStatsEffective)
        KeyboardFeatureSettings(store: defaults, channel: .testBuild).dictationStats = true
        XCTAssertTrue(KeyboardFeatureSettings(store: defaults, channel: .testBuild).isDictationStatsEffective)
        XCTAssertFalse(KeyboardFeatureSettings(store: defaults, channel: .appStore).isDictationStatsEffective,
                       "the App Store build never shows the stats")
    }
}
