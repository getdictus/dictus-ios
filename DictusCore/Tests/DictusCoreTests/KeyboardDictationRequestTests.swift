import XCTest
@testable import DictusCore

/// #899, attempt 2 of the 2026-11-04 capture: a cancel tapped while DictusApp was suspended
/// ended the next tap's dictation when that tap's URL resumed the app. And the two sequences
/// CodeRabbit raised on PR #1325, where a late cancel still has an earlier dictation to end.
///
/// The App Group is a private `UserDefaults` suite (never the real App Group container, which
/// hung `swift test` in #560). Each step runs the DictusCore rule the two processes run: the
/// keyboard's `KeyboardDictationRequest`, the app's `KeyboardSignalPolicy` and
/// `ColdStartResolutionPolicy`. What DictusApp's live dictation serves
/// (`DictationCoordinator.liveKeyboardRequestID`) is passed in as `live`.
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

    /// A mic tap (`KeyboardState.markRequested`).
    private func tapMic(_ requestID: String) {
        KeyboardDictationRequest.markRequested(in: defaults, requestID: requestID)
    }

    /// The keyboard's ✕ (`KeyboardState.requestCancel`). With DictusApp suspended, nothing
    /// consumes it until the process resumes.
    private func tapCancel() {
        KeyboardDictationRequest.markCancelled(in: defaults)
    }

    /// DictusApp handles the cancel notification (`mayActOnKeyboardSignal`) with its
    /// coordinator in `status`, its live dictation serving `live`.
    private func appHandlesCancel(status: DictationStatus, live: String?) -> KeyboardSignalDecision {
        KeyboardSignalPolicy.decide(
            .cancel,
            flagRequested: defaults.bool(forKey: SharedKeys.cancelRequested),
            status: status,
            cancelledRequestID: KeyboardDictationRequest.cancelledRequestID(in: defaults),
            latestRequestID: KeyboardDictationRequest.latestRequestID(in: defaults),
            liveRequestID: live)
    }

    /// Every status DictusApp publishes to the App Group, in order. The keyboard reads the
    /// shared status whenever `statusChanged` arrives, so each entry is a value it may adopt.
    private var publishedStatuses: [String] = []

    /// What an honoured cancel publishes: `cancelDictation(sharedStatus:)` writes one status,
    /// `requested` for a newer tap still waiting, otherwise `idle`, and posts `statusChanged`.
    private func applyHonouredCancel() {
        defaults.set(false, forKey: SharedKeys.cancelRequested)
        let published = KeyboardSignalPolicy.sharedStatusAfterHonouredCancel(
            cancelledRequestID: KeyboardDictationRequest.cancelledRequestID(in: defaults),
            latestRequestID: KeyboardDictationRequest.latestRequestID(in: defaults)) ?? .idle
        defaults.set(published.rawValue, forKey: SharedKeys.dictationStatus)
        publishedStatuses.append(published.rawValue)
    }

    /// The `didBecomeActive` retry of the parked cold start (`coldStartRetry keyboardStatus=…`).
    private func parkedStartResolution() -> ColdStartResolution {
        let stored = defaults.string(forKey: SharedKeys.dictationStatus).flatMap(DictationStatus.init(rawValue:))
        return ColdStartResolutionPolicy.resolution(isPending: true, storedStatus: stored, coordinatorStatus: .idle)
    }

    // MARK: - #899 attempt 2

    func testTheCaptureTimelineKeepsTheNewTap() {
        // Attempt 1 is cancelled while DictusApp is suspended, then attempt 2 is tapped.
        tapMic("A1")
        tapCancel()
        tapMic("A2")
        XCTAssertTrue(defaults.bool(forKey: SharedKeys.cancelRequested), "the flag is not the keyboard's to clear")

        // The URL resumes DictusApp: it parks attempt 2's start (live = A2), then handles
        // attempt 1's cancel, coordinator idle as in the capture.
        let decision = appHandlesCancel(status: .idle, live: "A2")
        XCTAssertEqual(decision, .ignore(reason: "superseded cancelled=A1 latest=A2"))
        XCTAssertEqual(defaults.string(forKey: SharedKeys.dictationStatus), DictationStatus.requested.rawValue)
        XCTAssertEqual(parkedStartResolution(), .retry, "the parked start is retried, not dropped on idle")
    }

    func testAnOldCancelHandledBeforeTheURLIsIgnoredToo() {
        tapMic("A1")
        tapCancel()
        tapMic("A2")
        // Nothing live yet: attempt 1 is over and attempt 2's URL not handled.
        XCTAssertEqual(appHandlesCancel(status: .idle, live: nil), .ignore(reason: "superseded cancelled=A1 latest=A2"))
        XCTAssertEqual(parkedStartResolution(), .retry)
    }

    func testWithoutRequestIDsTheOldCancelEndsTheNewTap() {
        // The capture's outcome, kept as a guard on the reasoning: before #899 the cancel
        // carried no request, and the raised flag won.
        defaults.set(true, forKey: SharedKeys.cancelRequested)
        defaults.set(DictationStatus.requested.rawValue, forKey: SharedKeys.dictationStatus)

        XCTAssertEqual(KeyboardSignalPolicy.decide(.cancel, flagRequested: true, status: .idle), .honor)
        applyHonouredCancel()
        XCTAssertEqual(parkedStartResolution(), .dropped)
    }

    // MARK: - A late cancel that still has work to end (CodeRabbit on PR #1325)

    func testStopThenCancelThenMicStillCancelsTheTranscription() {
        // ✓, ✕, mic, all queued while DictusApp could not act on them.
        tapMic("A1")
        tapCancel()
        tapMic("A2")
        // The stop is handled first: dictation A1 is transcribing, so it is live.
        let decision = appHandlesCancel(status: .transcribing, live: "A1")
        XCTAssertEqual(decision, .honor, "A1's text must not be inserted after its ✕")
        applyHonouredCancel()
        // The coordinator is back to idle, so A2's start is accepted rather than refused as a
        // duplicate, and the App Group still says A2 is requested, so its parked cold start is
        // retried rather than dropped on `idle` (CodeRabbit, second pass).
        XCTAssertTrue(ColdStartResolutionPolicy.canStartNewDictation(from: .idle))
        XCTAssertEqual(defaults.string(forKey: SharedKeys.dictationStatus), DictationStatus.requested.rawValue)
        XCTAssertEqual(parkedStartResolution(), .retry)
        // The keyboard can read the shared status at any `statusChanged`: A1's cancel never
        // shows it `idle`, which would clear A2's session and skip A2's URL fallback
        // (CodeRabbit, third pass).
        XCTAssertEqual(publishedStatuses, [DictationStatus.requested.rawValue])
    }

    func testACancelOnTheLatestRequestStillLeavesIdle() {
        tapMic("A1")
        tapCancel()
        XCTAssertNil(KeyboardSignalPolicy.sharedStatusAfterHonouredCancel(
            cancelledRequestID: "A1", latestRequestID: "A1"))
        applyHonouredCancel()
        XCTAssertEqual(parkedStartResolution(), .dropped, "a cancelled dictation does not come back")
        XCTAssertEqual(publishedStatuses, [DictationStatus.idle.rawValue])
    }

    func testUnknownIDsLeaveIdleAfterAnHonouredCancel() {
        XCTAssertNil(KeyboardSignalPolicy.sharedStatusAfterHonouredCancel(cancelledRequestID: nil, latestRequestID: "A2"))
        XCTAssertNil(KeyboardSignalPolicy.sharedStatusAfterHonouredCancel(cancelledRequestID: "A1", latestRequestID: nil))
    }

    func testACancelOnAStartStillPreparingItsMicrophoneIsHonoured() {
        // ✕ while A1 prepares its microphone, then a retap that may never reach the app
        // (diverted to model preparation): A1 must still be abandoned.
        tapMic("A1")
        tapCancel()
        tapMic("A2")
        XCTAssertEqual(appHandlesCancel(status: .idle, live: "A1"), .honor)
    }

    // MARK: - Unchanged cases

    func testACancelOnTheLatestRequestIsHonoured() {
        tapMic("A1")
        tapCancel()
        XCTAssertEqual(appHandlesCancel(status: .idle, live: nil), .honor)
        XCTAssertEqual(appHandlesCancel(status: .idle, live: "A1"), .honor)
    }

    func testACancelWithNoKnownRequestKeepsTheOldRule() {
        // An id left by an earlier cancel must not stand in for the unknown one.
        defaults.set("A0", forKey: SharedKeys.cancelledRequestID)
        tapCancel()
        tapMic("A2")
        XCTAssertNil(KeyboardDictationRequest.cancelledRequestID(in: defaults))
        XCTAssertEqual(appHandlesCancel(status: .idle, live: nil), .honor)
    }

    func testTheKeyboardGivingUpDoesNotEndTheNextTap() {
        tapMic("A1")
        KeyboardDictationRequest.markGivenUp(in: defaults)
        tapMic("A2")
        XCTAssertEqual(appHandlesCancel(status: .idle, live: "A2"), .ignore(reason: "superseded cancelled=A1 latest=A2"))
        XCTAssertEqual(parkedStartResolution(), .retry)
        // A1 still recording or transcribing is ended, and A2 goes on waiting.
        XCTAssertEqual(appHandlesCancel(status: .recording, live: "A1"), .honor)
        XCTAssertEqual(appHandlesCancel(status: .transcribing, live: "A1"), .honor)
        applyHonouredCancel()
        XCTAssertEqual(publishedStatuses, [DictationStatus.requested.rawValue])
    }

    // MARK: - A dictation that serves no keyboard request (#1457)

    func testAnOlderRequestStillCancelsARecordingStartedInTheApp() {
        // The keyboard only knows A1, long over, when it calls off a recording started in the app.
        tapMic("A1")
        tapCancel()
        tapMic("A2")
        XCTAssertEqual(appHandlesCancel(status: .recording, live: nil), .honor)
    }

    func testAnOutOfDateCancelKeepsATranscriptionOrARetryInTheApp() {
        // A1's cancel comes late or twice, its flag still raised: the text on its way is kept.
        tapMic("A1")
        tapCancel()
        tapMic("A2")
        for status in [DictationStatus.transcribing, .processing] {
            XCTAssertEqual(appHandlesCancel(status: status, live: nil),
                           .ignore(reason: "superseded cancelled=A1 latest=A2"), status.rawValue)
        }
    }

    func testAStaleReadOfEitherIDKeepsTheOldRule() {
        // A process launched before first unlock can read the App Group stale (#868).
        XCTAssertEqual(KeyboardSignalPolicy.decide(.cancel, flagRequested: true, status: .idle,
                                                   cancelledRequestID: "A1", latestRequestID: nil), .honor)
        XCTAssertEqual(KeyboardSignalPolicy.decide(.cancel, flagRequested: true, status: .idle,
                                                   cancelledRequestID: nil, latestRequestID: "A2"), .honor)
    }

    func testAStopIsNeverJudgedByRequestIDs() {
        XCTAssertEqual(KeyboardSignalPolicy.decide(.stop, flagRequested: true, status: .recording,
                                                   cancelledRequestID: "A1", latestRequestID: "A2"), .honor)
    }

    func testATapWritesItsIDAndRequested() {
        tapMic("A1")
        XCTAssertEqual(KeyboardDictationRequest.latestRequestID(in: defaults), "A1")
        XCTAssertEqual(defaults.string(forKey: SharedKeys.dictationStatus), DictationStatus.requested.rawValue)
        XCTAssertFalse(defaults.bool(forKey: SharedKeys.cancelRequested))
    }

    // MARK: - How long a request can be taken up (#1393)

    private let tappedAt = Date(timeIntervalSince1970: 1_800_000_000)

    private func mayTakeUp(after age: TimeInterval) -> Bool {
        KeyboardDictationRequest.mayTakeUp(in: defaults, now: tappedAt.addingTimeInterval(age))
    }

    func testARequestCanBeTakenUpForThirtySeconds() {
        KeyboardDictationRequest.markRequested(in: defaults, requestID: "A1", now: tappedAt)
        XCTAssertEqual(KeyboardDictationRequest.lifetime, 30)
        XCTAssertTrue(mayTakeUp(after: 0))
        XCTAssertTrue(mayTakeUp(after: 29.9))
        XCTAssertFalse(mayTakeUp(after: 30.1))
    }

    func testARequestDatedInTheFutureIsTooOld() {
        KeyboardDictationRequest.markRequested(in: defaults, requestID: "A1", now: tappedAt)
        XCTAssertFalse(mayTakeUp(after: -1))
    }

    func testARequestWithNoDateIsTooOld() {
        // What a version before #1393 left behind.
        defaults.set("A1", forKey: SharedKeys.keyboardRequestID)
        defaults.set(DictationStatus.requested.rawValue, forKey: SharedKeys.dictationStatus)
        XCTAssertFalse(mayTakeUp(after: 0))
    }

    func testACancelEndsItsOwnRequestAndNotTheNextOne() {
        // All at the same time: only the ids tell the two requests apart.
        KeyboardDictationRequest.markRequested(in: defaults, requestID: "A1", now: tappedAt)
        KeyboardDictationRequest.markCancelled(in: defaults)
        XCTAssertFalse(mayTakeUp(after: 0))
        KeyboardDictationRequest.markRequested(in: defaults, requestID: "A2", now: tappedAt)
        XCTAssertTrue(mayTakeUp(after: 0))
    }
}
