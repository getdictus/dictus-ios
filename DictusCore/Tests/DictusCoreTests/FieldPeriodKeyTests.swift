// DictusCore/Tests/DictusCoreTests/FieldPeriodKeyTests.swift
// The « . » key next to the space bar in URL, e-mail and web search fields (#1148).

import XCTest
@testable import DictusCore

final class FieldPeriodKeyTests: XCTestCase {

    private let allKinds: [HostFieldPolicy.KeyboardKind] = [
        .standard, .asciiCapable, .url, .email, .webSearch, .twitter, .numeric, .phone, .namePhone
    ]

    // MARK: - Field and switch → key

    /// Pierre's rule (2026-12-10): URL, e-mail and web search, where Apple's keyboard has a
    /// « . » in its bottom row, and only with the switch on.
    func testTheKeyShowsInAddressFieldsOnlyWithTheSwitchOn() {
        for kind in allKinds {
            let addressField = [.url, .email, .webSearch].contains(kind)
            XCTAssertEqual(FieldPeriodKey.isShown(in: kind, switchOn: true), addressField, "\(kind) on")
            XCTAssertFalse(FieldPeriodKey.isShown(in: kind, switchOn: false), "\(kind) off")
        }
    }

    /// The fields the user types prose in keep their row whatever the switch says: that is
    /// where the double space already types « . », and where Apple shows no key.
    func testATextFieldNeverGetsTheKey() {
        for switchOn in [false, true] {
            XCTAssertFalse(FieldPeriodKey.isShown(in: .standard, switchOn: switchOn))
            XCTAssertFalse(FieldPeriodKey.isShown(in: .asciiCapable, switchOn: switchOn))
            XCTAssertFalse(FieldPeriodKey.isShown(in: .twitter, switchOn: switchOn))
        }
    }

    // MARK: - Width taken from the space bar

    func testTheKeyIsOneUnitTakenFromTheSpaceBar() {
        XCTAssertEqual(FieldPeriodKey.unitWidth, 1.0)
        XCTAssertEqual(FieldPeriodKey.spaceWidth(carving: 5.5), 4.5, "iPhone row")
        XCTAssertEqual(FieldPeriodKey.spaceWidth(carving: 4.0), 3.0, "row with the globe key")
        XCTAssertEqual(FieldPeriodKey.spaceWidth(carving: 3.0), 2.0, "globe and iPad hide key")
    }

    func testNoKeyWhereTheBarWouldDropBelowTwoUnits() {
        XCTAssertNil(FieldPeriodKey.spaceWidth(carving: 2.9))
        XCTAssertNil(FieldPeriodKey.spaceWidth(carving: 1.0))
    }

    /// Every bottom row the keyboard builds (`KeyboardBottomRowWidths`) gets the key, and the
    /// row still totals 10 units: the key only moves width from the bar to itself, so every
    /// other key keeps its frame and only the bar's right end moves.
    func testEveryBottomRowTakesTheKeyAndKeepsTenUnits() throws {
        for needsGlobe in [false, true] {
            for showsHideKey in [false, true] {
                let widths = KeyboardBottomRowWidths.make(needsGlobe: needsGlobe, showsHideKey: showsHideKey)
                let space = try XCTUnwrap(FieldPeriodKey.spaceWidth(carving: widths.space),
                                          "globe \(needsGlobe) hide \(showsHideKey)")
                XCTAssertGreaterThanOrEqual(space, FieldPeriodKey.minimumSpaceWidth)
                XCTAssertEqual(widths.total - widths.space + space + FieldPeriodKey.unitWidth, 10,
                               accuracy: 1e-9, "globe \(needsGlobe) hide \(showsHideKey)")
            }
        }
    }

    // MARK: - The switch

    func testTheSwitchIsOffByDefaultAndTheUsersChoiceOnEveryBuild() throws {
        let suite = "dictus.tests.fieldPeriodKey"
        let store = try XCTUnwrap(UserDefaults(suiteName: suite))
        store.removePersistentDomain(forName: suite)
        defer { store.removePersistentDomain(forName: suite) }
        XCTAssertFalse(KeyboardFeatureSettings.Defaults.fieldPeriodKey)
        for channel in [BuildChannel.testBuild, .appStore] {
            for configuration in [BuildConfiguration.debug, .release] {
                let settings = KeyboardFeatureSettings(store: store, channel: channel, configuration: configuration)
                XCTAssertFalse(settings.isFieldPeriodKeyEffective, "\(channel) \(configuration)")
            }
        }
        XCTAssertNil(store.object(forKey: SharedKeys.keyboardFieldPeriodKey), "reading must not store it")
        KeyboardFeatureSettings(store: store).fieldPeriodKey = true
        for channel in [BuildChannel.testBuild, .appStore] {
            for configuration in [BuildConfiguration.debug, .release] {
                let settings = KeyboardFeatureSettings(store: store, channel: channel, configuration: configuration)
                XCTAssertTrue(settings.isFieldPeriodKeyEffective, "\(channel) \(configuration)")
            }
        }
        XCTAssertEqual(SharedKeys.keyboardFieldPeriodKey, "dictus.keyboard.fieldPeriodKey")
    }
}
