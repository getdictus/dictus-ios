import XCTest
@testable import DictusCore

/// #1327: the keyboard waits for a microphone switch instead of opening DictusApp at 500 ms.
final class MicrophoneSwitchClaimTests: XCTestCase {
    private var defaults: UserDefaults!
    private let suite = "MicrophoneSwitchClaimTests"

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
        KeyboardDictationRequest.markRequested(in: defaults, requestID: "tap1")
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suite)
        super.tearDown()
    }

    private func step(_ elapsed: TimeInterval, now: Date = Date()) -> MicrophoneSwitchClaim.KeyboardStep {
        MicrophoneSwitchClaim.keyboardStep(in: defaults, elapsed: elapsed, now: now)
    }

    func testUnclaimedRequestOpensTheAppAsBefore() {
        XCTAssertEqual(step(0.5), .openApp)
    }

    func testClaimedRequestWaitsUntilTheCeiling() {
        MicrophoneSwitchClaim.claim(in: defaults)
        XCTAssertEqual(step(0.5), .wait)
        XCTAssertEqual(step(MicrophoneSwitchClaim.maximumWaitSeconds - 0.1), .wait)
        XCTAssertEqual(step(MicrophoneSwitchClaim.maximumWaitSeconds), .openApp)
        XCTAssertLessThan(MicrophoneSwitchClaim.maximumWaitSeconds, 5, "the keyboard's watchdog drops the request at 5 s")
    }

    func testRefusedSwitchOpensTheAppAtTheNextCheck() {
        MicrophoneSwitchClaim.claim(in: defaults)
        MicrophoneSwitchClaim.end(in: defaults)
        XCTAssertEqual(step(0.75), .openApp)
    }

    func testClaimLeftByAnEarlierTapDoesNotHoldANewOne() {
        MicrophoneSwitchClaim.claim(in: defaults)
        KeyboardDictationRequest.markRequested(in: defaults, requestID: "tap2")
        XCTAssertEqual(step(0.5), .openApp)
    }

    /// 18:05:13 in the 2026-12-21 log: a tap in the second of the hand-off.
    func testTapDuringTheReturnToTheBuiltInMicrophoneWaits() {
        let start = Date()
        var clock = start
        MicrophoneSwitchClaim.whileReleasing(in: defaults, now: { clock }) {
            XCTAssertEqual(step(0.5, now: start.addingTimeInterval(0.5)), .wait)
            XCTAssertEqual(step(0.5, now: start.addingTimeInterval(10)), .openApp, "a killed release must expire")
            clock = start.addingTimeInterval(1.3)
        }
        // The tap queued behind the release has not claimed yet: still no app opening.
        XCTAssertEqual(step(0.75, now: start.addingTimeInterval(1.35)), .wait)
        XCTAssertEqual(step(1.5, now: start.addingTimeInterval(1.9)), .openApp, "nobody claimed it")
    }

    // MARK: - The ceiling against a microphone that comes up just after it

    func testASwitchReadyJustAfterTheCeilingGivesWayToTheOpeningApp() {
        MicrophoneSwitchClaim.claim(in: defaults)
        XCTAssertFalse(MicrophoneSwitchClaim.isOvertaken(in: defaults), "still waiting: the switch may record")

        XCTAssertEqual(step(MicrophoneSwitchClaim.maximumWaitSeconds), .openApp)
        XCTAssertTrue(MicrophoneSwitchClaim.overtake(in: defaults), "nothing records yet: open DictusApp")

        // The microphone is up a moment later: DictusApp asks before it records.
        XCTAssertTrue(MicrophoneSwitchClaim.isOvertaken(in: defaults))
    }

    func testTheKeyboardDoesNotOpenTheAppOverADictationAlreadyRecording() {
        MicrophoneSwitchClaim.claim(in: defaults)
        defaults.set(DictationStatus.recording.rawValue, forKey: SharedKeys.dictationStatus)
        XCTAssertFalse(MicrophoneSwitchClaim.overtake(in: defaults))
        XCTAssertFalse(MicrophoneSwitchClaim.isOvertaken(in: defaults))
    }

    func testAnOvertakenRequestDoesNotStopTheNextTap() {
        XCTAssertTrue(MicrophoneSwitchClaim.overtake(in: defaults))
        KeyboardDictationRequest.markRequested(in: defaults, requestID: "tap2")
        XCTAssertFalse(MicrophoneSwitchClaim.isOvertaken(in: defaults))
    }
}
