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

    /// Two presses in quick succession, each let go: both continue, however close.
    @MainActor
    func testTwoQuickPressesOfReturnCountTwice() {
        let key = OnboardingReturnKey()
        XCTAssertTrue(key.isNewPress(canSeeRelease: true))
        key.released()
        XCTAssertTrue(key.isNewPress(canSeeRelease: true))
        key.released()
    }

    /// A held Return repeats on each page, sheet or popup it opens; only its first press
    /// may continue, and the key works again once let go.
    @MainActor
    func testAReturnHeldAcrossATransitionCountsOnce() {
        let key = OnboardingReturnKey()
        XCTAssertTrue(key.isNewPress(canSeeRelease: true))
        for _ in 1...40 {
            XCTAssertFalse(key.isNewPress(canSeeRelease: true))
        }
        key.released()
        XCTAssertTrue(key.isNewPress(canSeeRelease: true))
    }

    /// Nothing reports the release: Return must not stop working after its first press.
    @MainActor
    func testReturnKeepsWorkingWhenItsReleaseCannotBeSeen() {
        let key = OnboardingReturnKey()
        XCTAssertTrue(key.isNewPress(canSeeRelease: false))
        XCTAssertTrue(key.isNewPress(canSeeRelease: false))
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
