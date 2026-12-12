// DictusCore/Tests/DictusCoreTests/AccentAppIconTests.swift
// The matching app icon (#1235): the rule that picks the icon, and the colours it is
// drawn with.
import XCTest
@testable import DictusCore

final class AccentAppIconTests: XCTestCase {

    private var store: UserDefaults!
    private var suiteName: String!

    override func setUp() {
        super.setUp()
        suiteName = "AccentAppIconTests-\(UUID().uuidString)"
        store = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        store.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    private func iconName(channel: BuildChannel = .testBuild, isPro: Bool = true) -> String? {
        AccentAppIcon.alternateIconName(store: store, channel: channel, isPro: isPro)
    }

    private func setAllOn(_ palette: AccentPalette) {
        store.set(true, forKey: AccentSettings.Keys.proPaletteSwitch)
        store.set(true, forKey: AccentSettings.Keys.matchingIconSwitch)
        store.set(palette.rawValue, forKey: AccentSettings.Keys.palette)
    }

    // MARK: - Which icon

    func testEveryNonBlueColourShowsItsOwnIcon() {
        for palette in AccentPalette.allCases where palette != .blue {
            setAllOn(palette)
            XCTAssertEqual(iconName(), palette.alternateIconName, "\(palette)")
            XCTAssertNotNil(palette.alternateIconName)
        }
    }

    func testBlueIsThePrimaryIcon() {
        setAllOn(.blue)
        XCTAssertNil(iconName())
        XCTAssertNil(AccentPalette.blue.alternateIconName)
    }

    func testAnUntouchedInstallShowsTheBrandIcon() {
        XCTAssertNil(iconName())
        XCTAssertFalse(AccentSettings(store: store, channel: .testBuild).matchingIconSwitch)
    }

    func testTurningTheMatchingIconSwitchOffBringsTheBrandIconBack() {
        setAllOn(.gold)
        store.set(false, forKey: AccentSettings.Keys.matchingIconSwitch)
        XCTAssertNil(iconName())
    }

    func testTurningTheProPaletteSwitchOffBringsTheBrandIconBack() {
        setAllOn(.teal)
        store.set(false, forKey: AccentSettings.Keys.proPaletteSwitch)
        XCTAssertNil(iconName())
    }

    func testWithoutProTheBrandIconIsShown() {
        setAllOn(.violet)
        XCTAssertNil(iconName(isPro: false))
    }

    func testTheAppStoreReadsNeitherTheStoreNorTheEntitlement() {
        let icon = AccentAppIcon.alternateIconName(
            store: { XCTFail("store read on the App Store"); return UserDefaults.standard }(),
            channel: .appStore,
            isPro: { XCTFail("entitlement read on the App Store"); return true }()
        )
        XCTAssertNil(icon)
    }

    func testIconNamesAreDistinct() {
        let names = AccentPalette.allCases.compactMap(\.alternateIconName)
        XCTAssertEqual(Set(names).count, AccentPalette.allCases.count - 1)
    }

    // MARK: - Colours

    func testBlueIsDrawnWithTheBrandColours() {
        XCTAssertEqual(AccentAppIcon.colors(.blue), AccentAppIcon.Colors(
            tileStart: 0x0D2040, tileEnd: 0x071020, barStart: 0x6BA3FF, barEnd: 0x2563EB, rim: 0x3D7EFF
        ))
    }

    func testHSBRoundTripsEveryPaletteValue() {
        for palette in AccentPalette.allCases {
            for appearance in AccentAppearance.allCases {
                let swatch = palette.swatch(appearance)
                for value in [swatch.accent, swatch.highlight, swatch.gradientStart, swatch.gradientEnd] {
                    XCTAssertEqual(HSB(value).rgb, value, String(value, radix: 16))
                }
            }
        }
    }

    /// The tile keeps the navy's brightness, so the bars and the white side bars read on
    /// it as they do on the brand icon.
    func testEveryTileKeepsTheBrandBrightness() {
        for palette in AccentPalette.allCases {
            let colors = AccentAppIcon.colors(palette)
            XCTAssertEqual(HSB(colors.tileStart).brightness, HSB(AccentAppIcon.brandTileStart).brightness, accuracy: 1.0 / 255)
            XCTAssertEqual(HSB(colors.tileEnd).brightness, HSB(AccentAppIcon.brandTileEnd).brightness, accuracy: 1.0 / 255)
        }
    }

    /// No blue tile behind a non-blue bar: each tile's hue sits within 15° of its accent's.
    func testEveryColouredTileTakesTheAccentHue() {
        for palette in AccentPalette.allCases where palette != .blue {
            let tileHue = HSB(AccentAppIcon.colors(palette).tileStart).hue * 360
            let accentHue = HSB(palette.swatch(.dark).accent).hue * 360
            let distance = min(abs(tileHue - accentHue), 360 - abs(tileHue - accentHue))
            XCTAssertLessThan(distance, 15, "\(palette): tile \(tileHue)°, accent \(accentHue)°")
        }
    }
}
