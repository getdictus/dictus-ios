// DictusCore/Tests/DictusCoreTests/ExperimentsMenuTests.swift
// The Experiments menu and its switches (#1203): Debug and TestFlight show the menu and honour
// the stored values; the App Store hides it and reads every switch at its default.
import XCTest
@testable import DictusCore

final class ExperimentsMenuTests: XCTestCase {

    private let storeKit = URL(fileURLWithPath: "/var/mobile/Containers/Data/Application/X/StoreKit")
    private var suiteName = ""
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "ExperimentsMenuTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        super.tearDown()
    }

    /// The binary's facts as `AppDistribution.current` reads them.
    private func distribution(isDebug: Bool, receipt: String?) -> AppDistribution {
        AppDistribution.detect(isDebug: isDebug, receiptURL: receipt.map { storeKit.appendingPathComponent($0) })
    }

    private var debug: AppDistribution { distribution(isDebug: true, receipt: nil) }
    private var testFlight: AppDistribution { distribution(isDebug: false, receipt: "sandboxReceipt") }
    private var appStore: AppDistribution { distribution(isDebug: false, receipt: "receipt") }

    // MARK: - The menu

    func testDebugAndTestFlightShowTheMenuAndTheAppStoreHidesIt() {
        XCTAssertTrue(ExperimentsMenu.isVisible(on: AppDistribution.debug))
        XCTAssertTrue(ExperimentsMenu.isVisible(on: AppDistribution.testFlight))
        XCTAssertFalse(ExperimentsMenu.isVisible(on: AppDistribution.appStore))
    }

    /// End to end from the binary's facts, through `AppDistribution.detect`: Debug whatever
    /// its receipt, TestFlight's `sandboxReceipt`, the App Store's `receipt`.
    func testTheMenuFollowsEachDistributionChannel() {
        XCTAssertTrue(ExperimentsMenu.isVisible(on: debug), "Debug")
        XCTAssertTrue(ExperimentsMenu.isVisible(on: distribution(isDebug: true, receipt: "receipt")), "Debug, whatever its receipt")
        XCTAssertTrue(ExperimentsMenu.isVisible(on: testFlight), "TestFlight")
        XCTAssertFalse(ExperimentsMenu.isVisible(on: appStore), "App Store")
    }

    /// A failed detection lands on the App Store's side: no receipt URL, or a file name
    /// StoreKit never uses, hides the menu in a Release build.
    func testAnyDoubtHidesTheMenuInRelease() {
        XCTAssertFalse(ExperimentsMenu.isVisible(on: distribution(isDebug: false, receipt: nil)))
        for name in ["unexpected", "Receipt", "sandboxreceipt", "SandboxReceipt", ""] {
            XCTAssertFalse(ExperimentsMenu.isVisible(on: distribution(isDebug: false, receipt: name)), name)
        }
        XCTAssertFalse(ExperimentsMenu.isVisible(
            on: AppDistribution.detect(isDebug: false, receiptURL: URL(fileURLWithPath: "/"))))
    }

    // MARK: - The switches

    func testTheRuleKeepsTheChoiceInATestBuildAndTheDefaultInTheAppStore() {
        for stored in [false, true] {
            for fallback in [false, true] {
                XCTAssertEqual(ExperimentsMenu.value(stored, default: fallback, on: debug.channel), stored)
                XCTAssertEqual(ExperimentsMenu.value(stored, default: fallback, on: testFlight.channel), stored)
                XCTAssertEqual(ExperimentsMenu.value(stored, default: fallback, on: appStore.channel), fallback)
            }
        }
    }

    /// Adaptive touch left the menu on for everyone (Pierre, 2026-12-18): it acts on every
    /// distribution, the App Store included, with nothing stored.
    func testAdaptiveTouchActsOnEveryDistribution() {
        for distribution in [debug, testFlight, appStore] {
            let settings = KeyboardFeatureSettings(store: defaults, channel: distribution.channel, configuration: .release)
            XCTAssertTrue(settings.isAdaptiveTouchEffective, "\(distribution)")
        }
    }

    /// The App Store read is a forced read, never a write: `stored` is not even evaluated
    /// there, so nothing is read or written, and a test build gets the stored choice back.
    /// « iPad layout » (#1174) is the last switch on the menu since numbers in digits left it
    /// (Pierre, 2026-12-21); its rule is this one.
    func testTheAppStoreReadDoesNotTouchTheStoredChoice() {
        var evaluated = false
        let stored: () -> Bool = { evaluated = true; return true }
        XCTAssertFalse(ExperimentsMenu.value(stored(), default: false, on: appStore.channel))
        XCTAssertFalse(evaluated)
        XCTAssertTrue(ExperimentsMenu.value(stored(), default: false, on: testFlight.channel))
        XCTAssertTrue(evaluated)
    }
}
