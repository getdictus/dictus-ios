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

    private var defaults: UserDefaults? {
        UserDefaults(suiteName: AppGroup.identifier)
    }

    override func setUp() {
        super.setUp()
        clearStorage()
    }

    override func tearDown() {
        clearStorage()
        super.tearDown()
    }

    private func clearStorage() {
        defaults?.removeObject(forKey: defaultKeyboardLayer)
        defaults?.removeObject(forKey: keyboardMode)
        defaults?.removeObject(forKey: keyboardDuoSplit)
        defaults?.removeObject(forKey: SharedKeys.keyboardDuoSplitSelected)
        for key in graduatedSwitches { defaults?.removeObject(forKey: key) }
        defaults?.removeObject(forKey: SharedKeys.language)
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

        SharedKeys.clearRetiredKeys()

        XCTAssertNil(defaults?.object(forKey: defaultKeyboardLayer))
        XCTAssertNil(defaults?.object(forKey: keyboardMode))
    }

    /// #1190: the Experiments switch « iPhone Duo: split keyboard » is gone; its stored `true`
    /// is cleared, and the ☰ choice it used to gate is kept.
    func testClearRemovesTheDuoSplitSwitchAndKeepsTheChoice() {
        defaults?.set(true, forKey: keyboardDuoSplit)
        defaults?.set(true, forKey: SharedKeys.keyboardDuoSplitSelected)

        SharedKeys.clearRetiredKeys()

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

        SharedKeys.clearRetiredKeys()

        for key in graduatedSwitches {
            XCTAssertNil(defaults?.object(forKey: key), key)
        }
    }

    func testClearKeepsLiveKeys() {
        defaults?.set("de", forKey: SharedKeys.language)

        SharedKeys.clearRetiredKeys()

        XCTAssertEqual(defaults?.string(forKey: SharedKeys.language), "de")
    }
}
