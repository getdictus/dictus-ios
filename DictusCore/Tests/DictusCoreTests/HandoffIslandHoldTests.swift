// DictusCore/Tests/DictusCoreTests/HandoffIslandHoldTests.swift
// What the Live Activity still owes a keyboard hand-off (#532, third review).
import XCTest
@testable import DictusCore

final class HandoffIslandHoldTests: XCTestCase {

    // MARK: - Immediately, a refusal, no voice notes

    /// The review's case. With the inactivity timeout on Immediately the hand-off's end
    /// releases the engine while the refusal is on screen. The activity stays up for
    /// the notice's dwell, then ends rather than returning to a warm standby pill.
    func testAnEngineReleasedDuringARefusalEndsTheActivityAfterItsDwell() {
        var hold = HandoffIslandHold()
        hold.show(.keptInDictus)

        XCTAssertTrue(hold.defersEnd(.warmStateReleased, phaseIsReady: true))
        XCTAssertEqual(hold.dwellEnded(), .endActivity(.warmStateReleased))
        XCTAssertEqual(hold, HandoffIslandHold(), "nothing left owed after the end")
    }

    /// Same from a parked pill: the early signal, then the refusal.
    func testAParkedRefusalIsHeldThroughItsDwellToo() {
        var hold = HandoffIslandHold()
        hold.park()
        hold.show(.keptInDictus)

        XCTAssertTrue(hold.defersEnd(.warmStateReleased, phaseIsReady: true))
        XCTAssertEqual(hold.dwellEnded(), .endActivity(.warmStateReleased))
    }

    /// The ordinary result keeps what it had: the release ends the activity at once.
    func testAnEngineReleasedDuringAnOrdinaryResultEndsTheActivityNow() {
        var hold = HandoffIslandHold()
        hold.show(.result)

        XCTAssertFalse(hold.defersEnd(.warmStateReleased, phaseIsReady: true))
        XCTAssertEqual(hold.dwellEnded(), .returnToStandby)
    }

    /// A notice whose dwell is over has nothing left to protect.
    func testAnEngineReleasedAfterTheNoticeEndsTheActivityNow() {
        var hold = HandoffIslandHold()
        hold.show(.keptInDictus)
        XCTAssertEqual(hold.dwellEnded(), .returnToStandby)

        XCTAssertFalse(hold.defersEnd(.warmStateReleased, phaseIsReady: false))
    }

    /// Without a release, the refusal's dwell returns to standby as before.
    func testWithoutAReleaseTheRefusalReturnsToStandby() {
        var hold = HandoffIslandHold()
        hold.show(.keptInDictus)

        XCTAssertEqual(hold.dwellEnded(), .returnToStandby)
    }

    /// A recording started during the notice restarts the engine: the release that
    /// was waiting no longer applies.
    func testANewRecordingCancelsAWaitingRelease() {
        var hold = HandoffIslandHold()
        hold.show(.keptInDictus)
        XCTAssertTrue(hold.defersEnd(.warmStateReleased, phaseIsReady: true))

        hold.reset()

        XCTAssertNil(hold.deferredEnd)
        XCTAssertEqual(hold.dwellEnded(), .returnToStandby)
    }

    // MARK: - An interruption during a refusal (#532, CodeRabbit)

    /// An interruption that paused the pill ends over a cold engine during the notice:
    /// the activity ends after the dwell, not under the notice.
    func testAColdInterruptionEndDuringARefusalWaitsForItsDwell() {
        var hold = HandoffIslandHold()
        hold.park()
        hold.show(.keptInDictus)

        XCTAssertTrue(hold.defersEnd(.interruptionFailed, phaseIsReady: true))
        XCTAssertEqual(hold.dwellEnded(), .endActivity(.interruptionFailed))
    }

    /// Both ends during one notice: the first one asked for is carried out, once.
    func testTheFirstEndAskedForIsTheOneCarriedOut() {
        var hold = HandoffIslandHold()
        hold.show(.keptInDictus)

        XCTAssertTrue(hold.defersEnd(.warmStateReleased, phaseIsReady: true))
        XCTAssertTrue(hold.defersEnd(.interruptionFailed, phaseIsReady: true))
        XCTAssertEqual(hold.dwellEnded(), .endActivity(.warmStateReleased))
        XCTAssertEqual(hold.dwellEnded(), .returnToStandby)
    }

    // MARK: - The deferred alert's window (#532, fourth review)

    /// After a refusal's dwell, the deferred alert fires first and the end that waited
    /// for the dwell waits for the alert's window, whichever end it is.
    func testADeferredEndWaitsForTheAlertWindowToo() {
        for end: HandoffIslandHold.ActivityEnd in [.warmStateReleased, .interruptionFailed, .audioInterrupted, .mediaServicesReset] {
            var hold = HandoffIslandHold()
            hold.show(.keptInDictus)
            XCTAssertTrue(hold.defersEnd(end, phaseIsReady: true))
            guard case .endActivity(let waiting) = hold.dwellEnded() else { return XCTFail("\(end)") }

            let window = hold.alertPresented(thenEnd: waiting)

            XCTAssertEqual(hold.alertWindowEnded(window), end)
            XCTAssertEqual(hold, HandoffIslandHold(alertWindowAfter: window), "nothing left owed")
        }
    }

    /// The watchdog or a cancel fires the alert with no end waiting; the Immediately
    /// release that follows then waits for the window instead of cutting the alert.
    func testAnEndAskedForDuringTheAlertWindowWaitsForIt() {
        var hold = HandoffIslandHold()
        hold.park()
        XCTAssertTrue(hold.unpark(firesDeferredAlert: true))
        let window = hold.alertPresented(thenEnd: nil)

        XCTAssertTrue(hold.defersEnd(.warmStateReleased, phaseIsReady: false))
        XCTAssertEqual(hold.alertWindowEnded(window), .warmStateReleased)
    }

    func testResetOverridesWarmReleaseWithoutRestartingTheAlertWindow() {
        var hold = HandoffIslandHold()
        let window = hold.alertPresented(thenEnd: nil)
        XCTAssertTrue(hold.defersEnd(.warmStateReleased, phaseIsReady: false))
        XCTAssertTrue(hold.defersEnd(.mediaServicesReset, phaseIsReady: false))
        XCTAssertTrue(hold.defersEnd(.warmStateReleased, phaseIsReady: false))
        XCTAssertEqual(hold.alertWindowEnded(window), .mediaServicesReset)
        XCTAssertNil(hold.alertWindowEnded(window))
    }

    /// A window with no end asked for closes on nothing.
    func testAnAlertWindowWithNoEndClosesOnNothing() {
        var hold = HandoffIslandHold()
        let window = hold.alertPresented(thenEnd: nil)

        XCTAssertNil(hold.alertWindowEnded(window))
        XCTAssertFalse(hold.isPresentingAlert)
    }

    /// A recording took the pill during the window: the old window's end closes nothing,
    /// and nothing ends the activity the recording now uses.
    func testARecordingDuringTheAlertWindowCancelsItsEnd() {
        var hold = HandoffIslandHold()
        let window = hold.alertPresented(thenEnd: .warmStateReleased)

        hold.reset()

        XCTAssertNil(hold.alertWindowEnded(window))
        XCTAssertFalse(hold.defersEnd(.warmStateReleased, phaseIsReady: false))
    }

    /// A later alert's window is not closed by the earlier one's end.
    func testAnOlderWindowDoesNotCloseANewerOne() {
        var hold = HandoffIslandHold()
        let first = hold.alertPresented(thenEnd: nil)
        let second = hold.alertPresented(thenEnd: .warmStateReleased)

        XCTAssertNil(hold.alertWindowEnded(first))
        XCTAssertTrue(hold.isPresentingAlert)
        XCTAssertEqual(hold.alertWindowEnded(second), .warmStateReleased)
    }

    // MARK: - Voice note alerts while parked

    /// Parked on standby, a voice note alert waits: it would ring mid-polish, right
    /// before the refusal alert that may follow.
    func testAParkedPillDefersVoiceNoteAlerts() {
        var hold = HandoffIslandHold()
        XCTAssertFalse(hold.defersVoiceNoteAlerts)

        hold.park()

        XCTAssertTrue(hold.defersVoiceNoteAlerts)
    }

    /// The final ending takes over. The ready phase defers the alert from there, and
    /// the return to standby after the dwell fires it (#620 decision 5).
    func testTheFinalEndingEndsTheParkedDeferral() {
        var hold = HandoffIslandHold()
        hold.park()

        hold.show(.keptInDictus)

        XCTAssertFalse(hold.defersVoiceNoteAlerts)
        XCTAssertFalse(hold.isParked)
    }

    /// The watchdog, a cancel or an interruption: the wait ends with no ending to
    /// show, and the deferred alert fires.
    func testAWaitThatEndsWithoutAnEndingReleasesTheAlert() {
        var hold = HandoffIslandHold()
        hold.park()

        XCTAssertTrue(hold.unpark(firesDeferredAlert: true))
        XCTAssertFalse(hold.defersVoiceNoteAlerts)
    }

    /// A newer dictation takes the pill: the alert waits for its return to standby.
    func testANewerDictationKeepsTheAlertForItsOwnReturnToStandby() {
        var hold = HandoffIslandHold()
        hold.park()

        XCTAssertFalse(hold.unpark(firesDeferredAlert: false))
        XCTAssertFalse(hold.defersVoiceNoteAlerts)
    }

    /// Nothing parked, nothing to release.
    func testUnparkingAPillThatIsNotParkedFiresNothing() {
        var hold = HandoffIslandHold()

        XCTAssertFalse(hold.unpark(firesDeferredAlert: true))
    }
}

private extension HandoffIslandHold {
    /// A hold with nothing owed, its alert window counter at `window`.
    init(alertWindowAfter window: Int) {
        self.init()
        for _ in 0..<window { _ = alertPresented(thenEnd: nil) }
        _ = alertWindowEnded(window)
    }
}
