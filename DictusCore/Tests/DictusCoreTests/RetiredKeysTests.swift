// DictusCore/Tests/DictusCoreTests/RetiredKeysTests.swift
// Tests for SharedKeys.clearRetiredKeys — the launch-time cleanup of App Group keys
// no live code reads any more.
import XCTest
@testable import DictusCore

final class RetiredKeysTests: XCTestCase {

    private let defaultKeyboardLayer = "dictus.defaultKeyboardLayer"
    private let keyboardMode = "dictus.keyboardMode"
    private let keyboardDuoSplit = "dictus.keyboard.duoSplit"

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
        defaults?.removeObject(forKey: SharedKeys.language)
    }

    /// The literals are what devices carry; a renamed constant would silently
    /// stop clearing them.
    func testRetiredKeyLiteralsMatchWhatDevicesStored() {
        XCTAssertEqual(SharedKeys.retiredDefaultKeyboardLayer, defaultKeyboardLayer)
        XCTAssertEqual(SharedKeys.retiredKeyboardMode, keyboardMode)
        XCTAssertEqual(SharedKeys.retiredKeyboardDuoSplit, keyboardDuoSplit)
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

    func testClearKeepsLiveKeys() {
        defaults?.set("de", forKey: SharedKeys.language)

        SharedKeys.clearRetiredKeys()

        XCTAssertEqual(defaults?.string(forKey: SharedKeys.language), "de")
    }
}
