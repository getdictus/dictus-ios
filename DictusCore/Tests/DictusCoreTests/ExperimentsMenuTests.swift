// DictusCore/Tests/DictusCoreTests/ExperimentsMenuTests.swift
// The Experiments menu in Settings: Debug and TestFlight show it, the App Store never (#1203).
import XCTest
@testable import DictusCore

final class ExperimentsMenuTests: XCTestCase {

    private let storeKit = URL(fileURLWithPath: "/var/mobile/Containers/Data/Application/X/StoreKit")

    func testDebugAndTestFlightShowTheMenuAndTheAppStoreHidesIt() {
        XCTAssertTrue(ExperimentsMenu.isVisible(on: .debug))
        XCTAssertTrue(ExperimentsMenu.isVisible(on: .testFlight))
        XCTAssertFalse(ExperimentsMenu.isVisible(on: .appStore))
    }

    /// End to end from the binary's facts, through `AppDistribution.detect`: Debug whatever
    /// its receipt, TestFlight's `sandboxReceipt`, the App Store's `receipt`.
    func testTheMenuFollowsEachDistributionChannel() {
        func visible(isDebug: Bool, receipt: String?) -> Bool {
            ExperimentsMenu.isVisible(on: AppDistribution.detect(
                isDebug: isDebug, receiptURL: receipt.map { storeKit.appendingPathComponent($0) }))
        }
        XCTAssertTrue(visible(isDebug: true, receipt: nil), "Debug")
        XCTAssertTrue(visible(isDebug: true, receipt: "receipt"), "Debug, whatever its receipt")
        XCTAssertTrue(visible(isDebug: false, receipt: "sandboxReceipt"), "TestFlight")
        XCTAssertFalse(visible(isDebug: false, receipt: "receipt"), "App Store")
    }

    /// A failed detection lands on the App Store's side: no receipt URL, or a file name
    /// StoreKit never uses, hides the menu in a Release build.
    func testAnyDoubtHidesTheMenuInRelease() {
        XCTAssertFalse(ExperimentsMenu.isVisible(on: AppDistribution.detect(isDebug: false, receiptURL: nil)))
        for name in ["unexpected", "Receipt", "sandboxreceipt", "SandboxReceipt", ""] {
            let distribution = AppDistribution.detect(isDebug: false, receiptURL: storeKit.appendingPathComponent(name))
            XCTAssertFalse(ExperimentsMenu.isVisible(on: distribution), name)
        }
        XCTAssertFalse(ExperimentsMenu.isVisible(
            on: AppDistribution.detect(isDebug: false, receiptURL: URL(fileURLWithPath: "/"))))
    }
}
