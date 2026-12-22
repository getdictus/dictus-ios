import XCTest
@testable import DictusCore

/// #1327: a microphone picked while a voice note transcribes reaches the warm engine later.
final class PendingMicrophoneChangeTests: XCTestCase {

    func testAChangeDuringAVoiceNoteIsAppliedOnceTheQueueDrains() {
        var pending = PendingMicrophoneChange()
        pending.choiceChanged()
        XCTAssertFalse(pending.takeIfDue(engineIsFree: false, foreground: true), "the voice note still runs")
        XCTAssertTrue(pending.takeIfDue(engineIsFree: true, foreground: true), "the queue drained")
        XCTAssertFalse(pending.takeIfDue(engineIsFree: true, foreground: true), "once per change")
    }

    func testAQueueDrainedInTheBackgroundWaitsForTheForeground() {
        var pending = PendingMicrophoneChange()
        pending.choiceChanged()
        XCTAssertFalse(pending.takeIfDue(engineIsFree: true, foreground: false), "iOS would refuse it")
        XCTAssertTrue(pending.takeIfDue(engineIsFree: true, foreground: true))
    }

    func testNothingToApplyWithoutAChange() {
        var pending = PendingMicrophoneChange()
        XCTAssertFalse(pending.takeIfDue(engineIsFree: true, foreground: true))
    }
}
