// DictusCore/Tests/DictusCoreTests/RetiredKeysTests.swift
// Tests for SharedKeys.clearRetiredKeys — the launch-time cleanup of App Group keys
// no live code reads any more.
import XCTest
@testable import DictusCore

final class RetiredKeysTests: XCTestCase {

    private let defaultKeyboardLayer = "dictus.defaultKeyboardLayer"
    private let keyboardMode = "dictus.keyboardMode"
    private let keyboardDuoSplit = "dictus.keyboard.duoSplit"
    /// The five Experiments switches validated on 2026-12-18, always on since.
    private let graduatedSwitches = [
        "dictus.keyboard.adaptiveTouch",
        "dictus.keyboard.retroactiveCorrection",
        "dictus.keyboard.keyTargets",
        "dictus.keyboard.trackpadOwnFinger",
        "dictus.keyboard.simultaneousTaps"
    ]
    /// The two app Experiments switches retired on 2026-12-18, their features on for everyone.
    private let retiredAppSwitches = [
        "dictus.experiments.dictationStats",
        "dictus.accent.proPaletteEnabled"
    ]
    /// « Numbers in digits » (#1068), retired on 2026-12-21: digits for everyone.
    private let spokenNumbersSwitch = "dictus.dictation.spokenNumbersToDigits"

    /// A throwaway suite, never the App Group: on a developer Mac the App Group holds live
    /// state (the tally, the accent, the icon) that a cleanup here would erase.
    private var suiteName = ""
    private var defaults: UserDefaults!

    override func setUpWithError() throws {
        try super.setUpWithError()
        suiteName = "dictus.tests.retiredKeys.\(UUID().uuidString)"
        defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        super.tearDown()
    }

    /// The literals are what devices carry; a renamed constant would silently
    /// stop clearing them.
    func testRetiredKeyLiteralsMatchWhatDevicesStored() {
        XCTAssertEqual(SharedKeys.retiredDefaultKeyboardLayer, defaultKeyboardLayer)
        XCTAssertEqual(SharedKeys.retiredKeyboardMode, keyboardMode)
        XCTAssertEqual(SharedKeys.retiredKeyboardDuoSplit, keyboardDuoSplit)
        XCTAssertEqual([
            SharedKeys.retiredKeyboardAdaptiveTouch,
            SharedKeys.retiredKeyboardRetroactiveCorrection,
            SharedKeys.retiredKeyboardKeyTargets,
            SharedKeys.retiredKeyboardTrackpadOwnFinger,
            SharedKeys.retiredKeyboardSimultaneousTaps
        ], graduatedSwitches)
        for key in graduatedSwitches {
            XCTAssertTrue(SharedKeys.retiredKeys.contains(key), key)
        }
    }

    /// #888: a user who had chosen « open on 123 » loses the stored choice at launch.
    func testClearRemovesTheOpenOn123Setting() {
        defaults?.set("numbers", forKey: defaultKeyboardLayer)
        defaults?.set("micro", forKey: keyboardMode)

        SharedKeys.clearRetiredKeys(in: defaults)

        XCTAssertNil(defaults?.object(forKey: defaultKeyboardLayer))
        XCTAssertNil(defaults?.object(forKey: keyboardMode))
    }

    /// #1190: the Experiments switch « iPhone Duo: split keyboard » is gone; its stored `true`
    /// is cleared, and the ☰ choice it used to gate is kept.
    func testClearRemovesTheDuoSplitSwitchAndKeepsTheChoice() {
        defaults?.set(true, forKey: keyboardDuoSplit)
        defaults?.set(true, forKey: SharedKeys.keyboardDuoSplitSelected)

        SharedKeys.clearRetiredKeys(in: defaults)

        XCTAssertNil(defaults?.object(forKey: keyboardDuoSplit))
        XCTAssertEqual(defaults?.object(forKey: SharedKeys.keyboardDuoSplitSelected) as? Bool, true)
    }

    /// Pierre, 2026-12-18: the five validated Experiments switches are gone, their features
    /// always on. A stored value, on or off, is cleared at launch: a tester who had turned
    /// one off gets the feature like everyone else, and no stale value is left behind.
    func testClearRemovesTheFiveGraduatedSwitches() {
        for (index, key) in graduatedSwitches.enumerated() {
            defaults?.set(index.isMultiple(of: 2), forKey: key)
        }

        SharedKeys.clearRetiredKeys(in: defaults)

        for key in graduatedSwitches {
            XCTAssertNil(defaults?.object(forKey: key), key)
        }
    }

    /// Pierre, 2026-12-18: « Dictation stats on Home » and « Pro accent colors » are gone, their
    /// features on for everyone on every build. Their stored values are cleared; the tally,
    /// the subscriber's colour and their app icon are kept.
    func testClearRemovesTheTwoRetiredAppSwitchesAndKeepsWhatTheyGated() {
        XCTAssertEqual([SharedKeys.retiredExperimentDictationStats, SharedKeys.retiredAccentProPaletteSwitch],
                       retiredAppSwitches)
        for key in retiredAppSwitches {
            XCTAssertTrue(SharedKeys.retiredKeys.contains(key), key)
            defaults?.set(true, forKey: key)
        }
        defaults?.set(["2026-12-18": ["words": 12, "audioSeconds": 5]], forKey: SharedKeys.dictationTally)
        defaults?.set(AccentPalette.lavender.rawValue, forKey: AccentSettings.Keys.palette)
        defaults?.set(AppIconColor.lagoon.rawValue, forKey: AppIconColor.storeKey)

        SharedKeys.clearRetiredKeys(in: defaults)

        for key in retiredAppSwitches {
            XCTAssertNil(defaults?.object(forKey: key), key)
        }
        XCTAssertNotNil(defaults?.object(forKey: SharedKeys.dictationTally))
        XCTAssertEqual(defaults?.string(forKey: AccentSettings.Keys.palette), "lavender")
        XCTAssertEqual(defaults?.string(forKey: AppIconColor.storeKey), "lagoon")
    }

    /// Pierre, 2026-12-21: « Numbers in digits » is gone, the conversion runs on every
    /// dictation. A stored value, on or off, is cleared at launch.
    func testClearRemovesTheNumbersInDigitsSwitch() {
        XCTAssertEqual(SharedKeys.retiredDictationSpokenNumbersToDigits, spokenNumbersSwitch)
        XCTAssertTrue(SharedKeys.retiredKeys.contains(spokenNumbersSwitch))
        for value in [false, true] {
            defaults?.set(value, forKey: spokenNumbersSwitch)

            SharedKeys.clearRetiredKeys(in: defaults)

            XCTAssertNil(defaults?.object(forKey: spokenNumbersSwitch), "\(value)")
        }
    }

    func testClearKeepsLiveKeys() {
        defaults?.set("de", forKey: SharedKeys.language)

        SharedKeys.clearRetiredKeys(in: defaults)

        XCTAssertEqual(defaults?.string(forKey: SharedKeys.language), "de")
    }
}
