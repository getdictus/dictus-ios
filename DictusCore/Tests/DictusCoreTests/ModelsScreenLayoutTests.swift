// DictusCore/Tests/DictusCoreTests/ModelsScreenLayoutTests.swift
// The Models screen's list or grid (#1179): a grid only in a wide window with the « iPad layout »
// switch on, on a test build.
import XCTest
@testable import DictusCore

final class ModelsScreenLayoutTests: XCTestCase {

    func testAGridOnlyInAWideWindowWithTheSwitchOn() {
        XCTAssertEqual(ModelsScreenLayout.resolve(isWide: true, iPadLayoutSwitch: true, channel: .testBuild), .grid)
        XCTAssertEqual(ModelsScreenLayout.resolve(isWide: true, iPadLayoutSwitch: false, channel: .testBuild), .list)
        XCTAssertEqual(ModelsScreenLayout.resolve(isWide: false, iPadLayoutSwitch: true, channel: .testBuild), .list)
        XCTAssertEqual(ModelsScreenLayout.resolve(isWide: false, iPadLayoutSwitch: false, channel: .testBuild), .list)
    }

    /// The App Store build reads the switch at its default, off, whatever is stored (#1203).
    func testTheAppStoreBuildKeepsTheListWhateverIsStored() {
        XCTAssertEqual(ModelsScreenLayout.resolve(isWide: true, iPadLayoutSwitch: true, channel: .appStore), .list)
        XCTAssertEqual(ModelsScreenLayout.resolve(isWide: true, iPadLayoutSwitch: false, channel: .appStore), .list)
        XCTAssertEqual(ModelsScreenLayout.resolve(isWide: false, iPadLayoutSwitch: true, channel: .appStore), .list)
    }

    /// A narrow window never reads the switch: the iPhone path does not touch the store.
    func testANarrowWindowDoesNotReadTheSwitch() {
        var reads = 0
        func stored() -> Bool { reads += 1; return true }
        _ = ModelsScreenLayout.resolve(isWide: false, iPadLayoutSwitch: stored(), channel: .testBuild)
        XCTAssertEqual(reads, 0)
    }
}
