// DictusCore/Tests/DictusCoreTests/KeyboardExperimentsPageTests.swift
// The Experiments row in Settings › Keyboard: shown whatever the receipt says, since 2.1.
import XCTest
@testable import DictusCore

/// `KeyboardFeatureSettingsTests` covers Debug, TestFlight, the App Store and a missing
/// receipt URL. This adds the receipt file names StoreKit never uses: since 2.1 the page
/// is on every build (Pierre, 2026-12-02), so none of them hides it either.
final class KeyboardExperimentsPageTests: XCTestCase {

    func testAnUnknownReceiptNameStillShowsThePageInRelease() {
        let storeKit = URL(fileURLWithPath: "/var/mobile/Containers/Data/Application/X/StoreKit")
        for name in ["unexpected", "Receipt", "sandboxreceipt", ""] {
            let channel = BuildChannel.detect(isDebug: false, receiptURL: storeKit.appendingPathComponent(name))
            XCTAssertTrue(KeyboardFeatureSettings.isExperimentsPageVisible(on: channel), name)
        }
        XCTAssertTrue(KeyboardFeatureSettings.isExperimentsPageVisible(
            on: BuildChannel.detect(isDebug: false, receiptURL: URL(fileURLWithPath: "/"))))
    }
}
