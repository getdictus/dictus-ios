// DictusCore/Tests/DictusCoreTests/KeyBorderCushionTests.swift
// A tap that drifts a little past its key's border still types that key (#1089).
import CoreGraphics
import XCTest
@testable import DictusCore

final class KeyBorderCushionTests: XCTestCase {

    /// The Dictus « e » key on an iPhone 17, French AZERTY, as the bench measured it:
    /// x 82.7 to 122, y 583.2 to 637.2. « r » starts at x 122, « d » at y 637.2.
    private let e = CGRect(x: 82.7, y: 583.2, width: 39.3, height: 54)

    private func holds(_ x: CGFloat, _ y: CGFloat) -> Bool {
        KeyBorderCushion.holds(e, at: CGPoint(x: x, y: y))
    }

    func testAFingerOnTheKeyHoldsIt() {
        XCTAssertTrue(holds(e.midX, e.midY))
        XCTAssertTrue(holds(e.maxX, e.midY))
        XCTAssertTrue(holds(e.minX, e.minY))
    }

    /// The bench's slides, from 6 pt inside the right edge: 8, 12 and 16 pt typed the
    /// neighbour on Dictus before #1089, Apple's kept « e »; at 20 pt (14 past) Apple's
    /// typed « r ».
    func testASlideAFewPointsPastTheSideBorderKeepsTheKey() {
        let start = e.maxX - 6
        XCTAssertTrue(holds(start + 7, e.midY))   // 1 pt past
        XCTAssertTrue(holds(start + 8, e.midY))   // 2 pt past
        XCTAssertTrue(holds(start + 12, e.midY))  // 6 pt past
        XCTAssertTrue(holds(start + 16, e.midY))  // 10 pt past: Apple's kept it
        XCTAssertFalse(holds(start + 20, e.midY)) // 14 pt past: Apple's typed « r »
    }

    func testTheLeftBorderHoldsAlike() {
        XCTAssertTrue(holds(e.minX - 10, e.midY))
        XCTAssertTrue(holds(e.minX - 12, e.midY))
        XCTAssertFalse(holds(e.minX - 13, e.midY))
    }

    /// Down into the next row: Apple's kept the key 10 pt past its bottom edge and typed
    /// the row below 18 pt past.
    func testASlideDownPastTheBottomBorderKeepsTheKeyAsFarAsApplesDoes() {
        XCTAssertTrue(holds(e.midX, e.maxY + 3))
        XCTAssertTrue(holds(e.midX, e.maxY + 10))
        XCTAssertFalse(holds(e.midX, e.maxY + 18))
    }

    /// Past a corner the distance is the straight line to it: 9 pt across and 9 pt down is
    /// 12.7 pt away, past the cushion, though each alone is within it.
    func testACornerIsMeasuredInAStraightLine() {
        XCTAssertTrue(holds(e.maxX + 8, e.maxY + 8))   // 11.3 pt
        XCTAssertFalse(holds(e.maxX + 9, e.maxY + 9))  // 12.7 pt
    }

    /// A deliberate slide onto another key still moves to it: a full key away is far
    /// past the cushion.
    func testASlideOntoTheNextKeyStillLeavesIt() {
        XCTAssertFalse(holds(e.midX + e.width, e.midY))
        XCTAssertFalse(holds(e.midX, e.midY + e.height))
    }
}
