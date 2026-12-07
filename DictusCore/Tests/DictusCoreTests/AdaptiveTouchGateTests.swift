// DictusCore/Tests/DictusCoreTests/AdaptiveTouchGateTests.swift
// Adaptive touch's activation gate, pinned: what the shipped keyboard waits for.
import XCTest
@testable import DictusCore

/// The values Adaptive touch ships with in 2.1 (Pierre, 2026-12-02): Hex's gate, 400
/// labelled taps over 3 keyboard sessions before a profile may be used, its first snapshot
/// from 100. A test build may lower them on a branch of its own; this fails if such a
/// change ever reaches develop.
final class AdaptiveTouchGateTests: XCTestCase {

    func testTheShippedGateIsHexs() {
        XCTAssertEqual(AdaptiveTouchModel.activeTaps, 400)
        XCTAssertEqual(AdaptiveTouchModel.activeSessions, 3)
        XCTAssertEqual(AdaptiveTouchModel.candidateTaps, 100)
        let touch = AdaptiveTouch(storage: .memory, defaults: nil)
        XCTAssertEqual(touch.activeTaps, 400, "the keyboard's runtime starts from the same gate")
        XCTAssertEqual(touch.activeSessions, 3)
    }

    func testAdaptiveTouchIsOffByDefault() {
        XCTAssertFalse(KeyboardFeatureSettings.Defaults.adaptiveTouch)
    }
}
