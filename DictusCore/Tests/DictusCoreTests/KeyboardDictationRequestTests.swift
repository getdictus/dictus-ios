import XCTest
@testable import DictusCore

/// #899, attempt 2 of the 2026-11-04 capture: a cancel tapped while DictusApp was suspended
/// ended the next tap's dictation when that tap's URL resumed the app.
///
/// The App Group is a private `UserDefaults` suite (never the real App Group container, which
/// hung `swift test` in #560), and each step runs the same DictusCore rule the two processes
/// run: the keyboard's `KeyboardDictationRequest`, the app's `KeyboardSignalPolicy` and
/// `ColdStartResolutionPolicy`.
final class KeyboardDictationRequestTests: XCTestCase {

    private var suiteName = ""
    private var defaults = UserDefaults()

    override func setUp() {
        super.setUp()
        suiteName = "KeyboardDictationRequestTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName) ?? UserDefaults()
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    /// The keyboard's ✕ (`KeyboardState.requestCancel`) with DictusApp suspended: the flag is
    /// written and nothing consumes it.
    private func tapCancelWhileTheAppIsSuspended() {
        defaults.set(true, forKey: SharedKeys.cancelRequested)
    }

    /// DictusApp resumes and handles the cancel notification queued while it was suspended,
    /// with its coordinator `idle` (the `statusChanged from=idle to=idle` line of the capture).
    /// Returns what the app did, and applies it the way `cancelDictation` would.
    @discardableResult
    private func appHandlesTheQueuedCancel() -> KeyboardSignalDecision {
        let decision = KeyboardSignalPolicy.decide(
            .cancel,
            flagRequested: defaults.bool(forKey: SharedKeys.cancelRequested),
            status: .idle)
        if decision == .honor {
            defaults.set(false, forKey: SharedKeys.cancelRequested)
            defaults.set(DictationStatus.idle.rawValue, forKey: SharedKeys.dictationStatus)
        }
        return decision
    }

    /// The `didBecomeActive` retry of the parked cold start (`coldStartRetry keyboardStatus=…`).
    private func parkedStartResolution() -> ColdStartResolution {
        let stored = defaults.string(forKey: SharedKeys.dictationStatus).flatMap(DictationStatus.init(rawValue:))
        return ColdStartResolutionPolicy.resolution(isPending: true, storedStatus: stored, coordinatorStatus: .idle)
    }

    func testTheCaptureTimelineNowKeepsTheNewTapAndRetriesTheParkedStart() {
        // Attempt 1 is cancelled while DictusApp is suspended.
        tapCancelWhileTheAppIsSuspended()

        // Attempt 2: the new tap.
        let cleared = KeyboardDictationRequest.markRequested(in: defaults)
        XCTAssertTrue(cleared, "the pending cancel is reported for the keyboard's log")
        XCTAssertFalse(defaults.bool(forKey: SharedKeys.cancelRequested))
        XCTAssertEqual(defaults.string(forKey: SharedKeys.dictationStatus), DictationStatus.requested.rawValue)

        // The URL resumes DictusApp, which handles attempt 1's cancel only now.
        XCTAssertEqual(appHandlesTheQueuedCancel(), .ignore(reason: "flagFalse status=idle"))
        XCTAssertEqual(defaults.string(forKey: SharedKeys.dictationStatus), DictationStatus.requested.rawValue,
                       "the keyboard keeps showing this tap as requested")

        // So the parked start runs instead of being dropped with `keyboardStatus=idle`.
        XCTAssertEqual(parkedStartResolution(), .retry)
    }

    func testWithoutClearingTheFlagTheOldCancelEndsTheNewTap() {
        // The capture's path, kept as a guard on the reasoning: write `requested` alone, as
        // `markRequested` did before, and the old cancel wins.
        tapCancelWhileTheAppIsSuspended()
        defaults.set(DictationStatus.requested.rawValue, forKey: SharedKeys.dictationStatus)

        XCTAssertEqual(appHandlesTheQueuedCancel(), .honor)
        XCTAssertEqual(defaults.string(forKey: SharedKeys.dictationStatus), DictationStatus.idle.rawValue)
        XCTAssertEqual(parkedStartResolution(), .dropped)
    }

    func testAnOrdinaryTapWritesRequestedAndReportsNothing() {
        XCTAssertFalse(KeyboardDictationRequest.markRequested(in: defaults))
        XCTAssertEqual(defaults.string(forKey: SharedKeys.dictationStatus), DictationStatus.requested.rawValue)
        XCTAssertFalse(defaults.bool(forKey: SharedKeys.cancelRequested))
    }

    func testAPendingStopIsLeftAlone() {
        defaults.set(true, forKey: SharedKeys.stopRequested)
        KeyboardDictationRequest.markRequested(in: defaults)
        XCTAssertTrue(defaults.bool(forKey: SharedKeys.stopRequested))
    }

    func testACancelTappedOnTheNewDictationIsStillHonoured() {
        // The fix only clears a cancel that predates the tap. A ✕ on this tap's own
        // dictation, after `markRequested`, reaches the app as before.
        KeyboardDictationRequest.markRequested(in: defaults)
        tapCancelWhileTheAppIsSuspended()

        XCTAssertEqual(appHandlesTheQueuedCancel(), .honor)
        XCTAssertEqual(parkedStartResolution(), .dropped)
    }
}
