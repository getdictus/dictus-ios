// DictusCore/Tests/DictusCoreTests/HideKeyboardKeyTests.swift
// The iPad hide-keyboard key: on which devices it shows, and what it does to the bottom row (#934).

import XCTest
@testable import DictusCore

final class HideKeyboardKeyTests: XCTestCase {

    private func device(_ identifier: String) -> DeviceCapabilities {
        DeviceCapabilities(physicalMemoryGB: 8, availableMemoryMB: 0,
                           deviceModelIdentifier: identifier, thermalState: .nominal)
    }

    // MARK: - Where the key shows

    /// Every iPad, including the iPad mini of the request (iPad14,1 is the 6th generation,
    /// iPad16,1 the A17 Pro one) and an identifier no table knows yet.
    func testShownOnEveryIPad() {
        for identifier in ["iPad14,1", "iPad16,1", "iPad8,1", "iPad13,4", "iPad16,3", "iPad99,9"] {
            XCTAssertTrue(HideKeyboardKey.isShown(on: device(identifier)), identifier)
        }
    }

    /// No iPhone gets it, an unknown future one included, nor a host that reports its
    /// architecture instead of a model (a simulator without `SIMULATOR_MODEL_IDENTIFIER`).
    func testNeverShownOnAnIPhone() {
        for identifier in ["iPhone18,3", "iPhone16,2", "iPhone14,7", "iPhone12,8", "iPhone99,9", "arm64", "x86_64", ""] {
            XCTAssertFalse(HideKeyboardKey.isShown(on: device(identifier)), identifier)
        }
    }

    // MARK: - The bottom row

    /// Without the key, the row is the one it has always been (#877), to the unit: this is
    /// what every iPhone builds, so its frames cannot move.
    func testWithoutTheKeyTheRowIsUnchanged() {
        XCTAssertEqual(
            KeyboardBottomRowWidths.make(needsGlobe: false, showsHideKey: false),
            KeyboardBottomRowWidths(globe: nil, pageSwitch: 1.25, emoji: 1.25,
                                    space: 5.5, returnKey: 2.0, hideKeyboard: nil)
        )
        XCTAssertEqual(
            KeyboardBottomRowWidths.make(needsGlobe: true, showsHideKey: false),
            KeyboardBottomRowWidths(globe: 1.0, pageSwitch: 1.5, emoji: 1.5,
                                    space: 4.0, returnKey: 2.0, hideKeyboard: nil)
        )
    }

    /// With the key, only the space bar gives up the unit the key takes: every other key
    /// keeps its width, so its frame.
    func testTheKeyTakesItsUnitFromTheSpaceBarOnly() {
        for needsGlobe in [false, true] {
            let without = KeyboardBottomRowWidths.make(needsGlobe: needsGlobe, showsHideKey: false)
            let with = KeyboardBottomRowWidths.make(needsGlobe: needsGlobe, showsHideKey: true)
            XCTAssertEqual(with.hideKeyboard, 1.0)
            XCTAssertEqual(with.space, without.space - 1.0)
            XCTAssertEqual(with.globe, without.globe)
            XCTAssertEqual(with.pageSwitch, without.pageSwitch)
            XCTAssertEqual(with.emoji, without.emoji)
            XCTAssertEqual(with.returnKey, without.returnKey)
        }
    }

    /// Every combination totals 10 units, like every other row: the renderer divides the
    /// row's width by its own total, so any other total resizes every key in it.
    func testEveryRowTotalsTenUnits() {
        for needsGlobe in [false, true] {
            for showsHideKey in [false, true] {
                XCTAssertEqual(
                    KeyboardBottomRowWidths.make(needsGlobe: needsGlobe, showsHideKey: showsHideKey).total,
                    10.0, "needsGlobe=\(needsGlobe) showsHideKey=\(showsHideKey)"
                )
            }
        }
    }
}
