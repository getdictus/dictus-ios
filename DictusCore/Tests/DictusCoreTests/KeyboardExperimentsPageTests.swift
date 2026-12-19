// DictusCore/Tests/DictusCoreTests/KeyboardExperimentsPageTests.swift
// The Experiments page: hidden in a Release build whose receipt is not TestFlight's (#1203).
import XCTest
@testable import DictusCore

/// `KeyboardFeatureSettingsTests` covers Debug, TestFlight, the App Store and a missing
/// receipt URL. This adds the receipt file names StoreKit never uses: since #1203 the page
/// is in test builds only, and every doubt reads as the App Store, so none of them shows it.
final class KeyboardExperimentsPageTests: XCTestCase {

    func testAnUnknownReceiptNameHidesThePageInRelease() {
        let storeKit = URL(fileURLWithPath: "/var/mobile/Containers/Data/Application/X/StoreKit")
        for name in ["unexpected", "Receipt", "sandboxreceipt", ""] {
            let channel = BuildChannel.detect(isDebug: false, receiptURL: storeKit.appendingPathComponent(name))
            XCTAssertFalse(KeyboardFeatureSettings.isExperimentsPageVisible(on: channel), name)
        }
        XCTAssertFalse(KeyboardFeatureSettings.isExperimentsPageVisible(
            on: BuildChannel.detect(isDebug: false, receiptURL: URL(fileURLWithPath: "/"))))
    }
}
