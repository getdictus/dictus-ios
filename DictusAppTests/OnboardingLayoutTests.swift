import XCTest
@testable import DictusApp

/// Which frame the onboarding takes in a window, and how large its card is (#1352).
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
}
