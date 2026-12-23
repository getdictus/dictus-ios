import DictusCore
import XCTest
@testable import DictusApp

/// Which frame the onboarding takes in a window, and how large its card is, and what Return does there (#1352).
final class OnboardingLayoutTests: XCTestCase {
    private let miniUpright = CGSize(width: 744, height: 1133)
    private let miniTurned = CGSize(width: 1133, height: 744)

    func testNarrowWindowsAndIPhonesKeepTheFullPage() {
        XCTAssertEqual(OnboardingLayout.resolve(window: CGSize(width: 402, height: 874), isWide: false), .page)
        XCTAssertNil(OnboardingLayout.page.size(in: miniUpright))
    }

    func testIPadTakesTheCardUprightAndTheSplitTurned() {
        XCTAssertEqual(OnboardingLayout.resolve(window: miniUpright, isWide: true), .card)
        XCTAssertEqual(OnboardingLayout.resolve(window: miniTurned, isWide: true), .split)
        XCTAssertEqual(OnboardingLayout.card.size(in: miniUpright)?.width, 540)
        XCTAssertEqual(OnboardingLayout.split.size(in: miniTurned), CGSize(width: 880, height: 540))
    }

    /// A resized window can be wider than high and still too narrow for two halves.
    func testAWindowTooNarrowForTheSplitTakesTheCard() {
        XCTAssertEqual(OnboardingLayout.resolve(window: CGSize(width: 800, height: 600), isWide: true), .card)
    }

    /// Above an open keyboard the card gets shorter; it never runs under it.
    func testTheCardShrinksToTheRoomLeft() {
        XCTAssertEqual(
            OnboardingLayout.split.size(in: CGSize(width: 1133, height: 340)),
            CGSize(width: 880, height: 308)
        )
    }

    /// Two quick taps: both continue. A tap's release can come before its own shortcut, and
    /// the next shortcut before its own key-down, as measured on the simulator.
    @MainActor
    func testTwoQuickPressesOfReturnCountTwice() {
        let key = OnboardingReturnKey()
        var ran = 0
        key.pressed(at: 0)
        key.released()
        key.shortcut(canSeeKey: true, at: 0.05) { ran += 1 }
        XCTAssertEqual(ran, 1)
        key.shortcut(canSeeKey: true, at: 0.15) { ran += 1 }
        XCTAssertEqual(ran, 1, "Not known to be a press before the key is reported")
        key.pressed(at: 0.157)
        key.released()
        XCTAssertEqual(ran, 2)
    }

    /// A held Return repeats on each page, sheet or popup it opens; only its press may
    /// continue, and the key works again once let go.
    @MainActor
    func testAReturnHeldAcrossATransitionCountsOnce() {
        let key = OnboardingReturnKey()
        var ran: [String] = []
        key.pressed(at: 0)
        key.shortcut(canSeeKey: true, at: 0.05) { ran.append("first page") }
        for count in 1...40 {
            key.shortcut(canSeeKey: true, at: 0.4 + Double(count) * 0.1) { ran.append("repeat") }
        }
        key.released()
        XCTAssertEqual(ran, ["first page"])
        key.pressed(at: 4.5)
        XCTAssertEqual(ran, ["first page"], "The last repeat must not run on the next press")
        key.shortcut(canSeeKey: true, at: 4.55) { ran.append("second page") }
        XCTAssertEqual(ran, ["first page", "second page"])
    }

    /// The same hold when its first shortcut comes before the key is reported.
    @MainActor
    func testAHoldReportedLateCountsOnce() {
        let key = OnboardingReturnKey()
        var ran = 0
        key.shortcut(canSeeKey: true, at: 0) { ran += 1 }
        key.pressed(at: 0.01)
        key.shortcut(canSeeKey: true, at: 0.4) { ran += 1 }
        key.released()
        XCTAssertEqual(ran, 1)
    }

    /// Return typed in the practice field, or on a dimmed button, runs no shortcut. It must
    /// not count for a repeat later.
    @MainActor
    func testAPressThatWentElsewhereIsForgotten() {
        let key = OnboardingReturnKey()
        var ran = 0
        key.pressed(at: 0)
        key.released()
        key.shortcut(canSeeKey: true, at: 5) { ran += 1 }
        XCTAssertEqual(ran, 0)
    }

    /// Nothing reports the key: Return must still work.
    @MainActor
    func testReturnWorksWhenTheKeyCannotBeSeen() {
        let key = OnboardingReturnKey()
        var ran = 0
        key.shortcut(canSeeKey: false, at: 0) { ran += 1 }
        key.shortcut(canSeeKey: false, at: 0.4) { ran += 1 }
        XCTAssertEqual(ran, 2)
    }

    /// During a transition both pages are there, and each keeps its own action.
    func testThePageSlidingOutDoesNotReplaceTheNewPagesAction() {
        var ran: [String] = []
        var actions: [OnboardingStep?: () -> Void] = [.voiceNotesScene: { ran.append("new") }]
        OnboardingReturnAction.reduce(value: &actions) { [.smartModePick: { ran.append("old") }] }
        actions[.voiceNotesScene]?()
        XCTAssertEqual(ran, ["new"])
        XCTAssertNil(actions[.vocabularyScene])
    }
}
