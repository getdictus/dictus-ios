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

    /// A switch read the way the keyboard reads one: the distribution the app recorded
    /// (#948), through `KeyboardFeatureSettings.forKeyboard`. Switched on by the user:
    /// on in Debug and TestFlight, at its default (off) in the App Store. Numbers in digits
    /// stands in for any switch here since the keyboard's own left the menu (2026-12-18).
    func testASwitchReadThroughTheKeyboardActsInTestBuildsOnly() {
        for (distribution, expected) in [(debug, true), (testFlight, true), (appStore, false)] {
            AppDistribution.record(distribution, in: defaults)
            let keyboard = KeyboardFeatureSettings.forKeyboard(store: defaults, configuration: .release)
            XCTAssertEqual(keyboard.isSpokenNumbersToDigitsEffective, false, "untouched, \(distribution)")
            keyboard.spokenNumbersToDigits = true
            XCTAssertEqual(keyboard.isSpokenNumbersToDigitsEffective, expected, "\(distribution)")
            // The app reads its own build the same way.
            let app = KeyboardFeatureSettings(store: defaults, channel: distribution.channel, configuration: .release)
            XCTAssertEqual(app.isSpokenNumbersToDigitsEffective, expected, "app, \(distribution)")
            keyboard.spokenNumbersToDigits = false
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

    /// App keys: numbers in digits and the Pro accent switch, turned on.
    func testAppSwitchesTurnedOnActInTestBuildsOnly() {
        KeyboardFeatureSettings(store: defaults, channel: .testBuild).spokenNumbersToDigits = true
        defaults.set(true, forKey: AccentSettings.Keys.proPaletteSwitch)
        defaults.set(AccentPalette.lavender.rawValue, forKey: AccentSettings.Keys.palette)
        for (distribution, expected) in [(debug, true), (testFlight, true), (appStore, false)] {
            let channel = distribution.channel
            XCTAssertEqual(KeyboardFeatureSettings(store: defaults, channel: channel).isSpokenNumbersToDigitsEffective,
                           expected, "numbers, \(distribution)")
            XCTAssertEqual(AccentSettings.effective(store: defaults, channel: channel, isPro: true).palette == .lavender,
                           expected, "Pro palette, \(distribution)")
        }
    }

    /// The App Store read is a forced read, never a write: the stored choice is still there,
    /// and the same store read as a TestFlight build finds it again.
    func testTheAppStoreReadLeavesTheStoredChoiceInPlace() {
        let stored = KeyboardFeatureSettings(store: defaults, channel: .testBuild)
        stored.spokenNumbersToDigits = true

        XCTAssertFalse(KeyboardFeatureSettings(store: defaults, channel: .appStore).isSpokenNumbersToDigitsEffective)

        XCTAssertEqual(defaults.object(forKey: SharedKeys.dictationSpokenNumbersToDigits) as? Bool, true)
        XCTAssertTrue(KeyboardFeatureSettings(store: defaults, channel: .testBuild).isSpokenNumbersToDigitsEffective)
    }

    /// A keyboard whose app never recorded where it came from reads the App Store: defaults.
    func testAKeyboardWithNothingRecordedReadsTheDefaults() {
        KeyboardFeatureSettings(store: defaults, channel: .testBuild).spokenNumbersToDigits = true
        XCTAssertNil(AppDistribution.recorded(in: defaults))
        XCTAssertFalse(KeyboardFeatureSettings.forKeyboard(store: defaults, configuration: .release).isSpokenNumbersToDigitsEffective)
    }
}
