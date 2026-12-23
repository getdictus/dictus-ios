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

    /// A held Return repeats on each page it opens; only its first press may continue.
    func testAHeldReturnCountsOnce() {
        let key = OnboardingReturnKey()
        XCTAssertTrue(key.isNewPress(at: 10))
        XCTAssertFalse(key.isNewPress(at: 10.5))
        for repeatIndex in 1...40 {
            XCTAssertFalse(key.isNewPress(at: 10.5 + Double(repeatIndex) * 0.1))
        }
        XCTAssertTrue(key.isNewPress(at: 15.5))
    }

    /// Return closing the popup must not also continue on the page under it.
    func testThePressThatClosesThePopupDoesNotContinue() {
        let key = OnboardingReturnKey()
        key.notePress(at: 10)
        XCTAssertFalse(key.isNewPress(at: 10.4))
        XCTAssertTrue(key.isNewPress(at: 11.5))
    }
}
