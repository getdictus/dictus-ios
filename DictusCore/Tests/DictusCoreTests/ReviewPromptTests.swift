// DictusCore/Tests/DictusCoreTests/ReviewPromptTests.swift
// When DictusApp asks for an App Store rating (#448).
//
// Each test that touches storage gets its own `UserDefaults` suite, never the App Group
// or `.standard`, for the reason `ProTrialTests` gives (#560).
import XCTest
@testable import DictusCore

final class ReviewPromptTests: XCTestCase {

    private var suiteNames: [String] = []

    private func makeDefaults() -> UserDefaults {
        let name = "dictus.tests.reviewPrompt.\(UUID().uuidString)"
        suiteNames.append(name)
        // swiftlint:disable:next force_unwrapping
        return UserDefaults(suiteName: name)!  // A fresh, non-App-Group suite name is always valid.
    }

    override func tearDown() {
        suiteNames.forEach { UserDefaults.standard.removePersistentDomain(forName: $0) }
        suiteNames = []
        super.tearDown()
    }

    private let enough = ReviewPrompt.Usage(daysWithDictation: 3, words: 300)

    /// Every condition met except the ones a test changes.
    private func shouldRequest(usage: ReviewPrompt.Usage? = nil,
                               reason: ReviewPrompt.ForegroundReason = .voluntaryVisit,
                               dictationInProgress: Bool = false,
                               isFirstLaunch: Bool = false,
                               onboardingCompleted: Bool = true,
                               lastRequestedVersion: String? = nil,
                               currentVersion: String = "2.2.0") -> Bool {
        ReviewPrompt.shouldRequest(
            usage: usage ?? enough,
            moment: .init(
                foregroundReason: reason,
                dictationInProgress: dictationInProgress,
                isFirstLaunch: isFirstLaunch,
                onboardingCompleted: onboardingCompleted
            ),
            lastRequestedVersion: lastRequestedVersion,
            currentVersion: currentVersion
        )
    }

    // MARK: - Usage threshold

    func testAtTheThresholdItAsks() {
        XCTAssertTrue(shouldRequest())
    }

    func testAboveTheThresholdItAsks() {
        XCTAssertTrue(shouldRequest(usage: .init(daysWithDictation: 40, words: 12_000)))
    }

    func testOneDayShortItDoesNotAsk() {
        XCTAssertFalse(shouldRequest(usage: .init(daysWithDictation: 2, words: 5_000)))
    }

    func testOneWordShortItDoesNotAsk() {
        XCTAssertFalse(shouldRequest(usage: .init(daysWithDictation: 10, words: 299)))
    }

    func testANewUserIsNotAsked() {
        XCTAssertFalse(shouldRequest(usage: .init(daysWithDictation: 0, words: 0)))
    }

    // MARK: - Foreground reason

    func testAnAppOpenedByAKeyboardDictationIsNotAsked() {
        XCTAssertFalse(shouldRequest(reason: .keyboardDictation))
    }

    func testAnAppOpenedByAnotherLinkIsNotAsked() {
        XCTAssertFalse(shouldRequest(reason: .otherLink))
    }

    // MARK: - Moment

    func testADictationInProgressIsNeverInterrupted() {
        XCTAssertFalse(shouldRequest(dictationInProgress: true))
    }

    func testTheFirstLaunchIsNotAsked() {
        XCTAssertFalse(shouldRequest(isFirstLaunch: true))
    }

    func testOnboardingIsNotInterrupted() {
        XCTAssertFalse(shouldRequest(onboardingCompleted: false))
    }

    // MARK: - Once per version

    func testAlreadyAskedInThisVersionItDoesNotAskAgain() {
        XCTAssertFalse(shouldRequest(lastRequestedVersion: "2.2.0", currentVersion: "2.2.0"))
    }

    func testANewVersionAsksAgain() {
        XCTAssertTrue(shouldRequest(lastRequestedVersion: "2.1.0", currentVersion: "2.2.0"))
    }

    func testTheRecordedVersionIsReadBack() {
        let defaults = makeDefaults()
        XCTAssertNil(ReviewPrompt.lastRequestedVersion(in: defaults))
        ReviewPrompt.recordRequested(version: "2.2.0", in: defaults)
        XCTAssertEqual(ReviewPrompt.lastRequestedVersion(in: defaults), "2.2.0")
    }

    // MARK: - Reading DictationTally

    /// Written through `DictationTally`, read here: the two must agree on the store's shape.
    func testUsageCountsTheTallysDaysAndWords() {
        let defaults = makeDefaults()
        var utc = Calendar(identifier: .gregorian)
        // swiftlint:disable:next force_unwrapping
        utc.timeZone = TimeZone(identifier: "UTC")!  // A fixed, always-known identifier.
        let t0 = Date(timeIntervalSince1970: 1_790_000_000)
        let day: TimeInterval = 86_400
        DictationTally.record(words: 100, audioSeconds: 40, in: defaults, now: t0, calendar: utc)
        DictationTally.record(words: 50, audioSeconds: 20, in: defaults, now: t0 + 60, calendar: utc)
        DictationTally.record(words: 120, audioSeconds: 50, in: defaults, now: t0 + day, calendar: utc)
        DictationTally.record(words: 30, audioSeconds: 10, in: defaults, now: t0 + 5 * day, calendar: utc)

        XCTAssertEqual(ReviewPrompt.usage(in: defaults), .init(daysWithDictation: 3, words: 300))
    }

    func testAnEmptyTallyIsNoUsage() {
        XCTAssertEqual(ReviewPrompt.usage(in: makeDefaults()), .init(daysWithDictation: 0, words: 0))
    }

    // MARK: - Log

    func testTheRequestLineSaysOnlyThatItAsked() {
        let event = LogEvent.reviewPromptRequested(version: "2.2.0")
        XCTAssertEqual(event.name, "reviewPromptRequested")
        XCTAssertEqual(event.message, "version=2.2.0")
        XCTAssertEqual(event.level, .info)
        XCTAssertEqual(event.subsystem, .lifecycle)
    }
}
