// DictusCore/Tests/DictusCoreTests/AppIconColorTests.swift
// The app icon setting (#1235): the rule that picks the Home Screen icon, and the colours.
import XCTest
@testable import DictusCore

final class AppIconColorTests: XCTestCase {

    private var store: UserDefaults!
    private var suiteName: String!

    override func setUp() {
        super.setUp()
        suiteName = "AppIconColorTests-\(UUID().uuidString)"
        store = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        store.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    private func iconName(channel: BuildChannel = .testBuild, isPro: Bool = true) -> String? {
        AppIconColor.alternateIconName(store: store, channel: channel, isPro: isPro)
    }

    private func choose(_ icon: AppIconColor, proSwitch: Bool = true) {
        store.set(proSwitch, forKey: AccentSettings.Keys.proPaletteSwitch)
        store.set(icon.rawValue, forKey: AppIconColor.storeKey)
    }

    // MARK: - Which icon

    func testEveryPastelShowsItsOwnIcon() {
        for icon in AppIconColor.allCases where icon != .dictusBlue {
            choose(icon)
            XCTAssertNotNil(icon.alternateIconName, "\(icon)")
            XCTAssertEqual(iconName(), icon.alternateIconName, "\(icon)")
        }
    }

    func testDictusBlueIsThePrimaryIcon() {
        choose(.dictusBlue)
        XCTAssertNil(iconName())
        XCTAssertNil(AppIconColor.dictusBlue.alternateIconName)
    }

    func testAnUntouchedInstallShowsThePrimaryIcon() {
        XCTAssertEqual(AppIconColor.stored(in: store), .dictusBlue)
        XCTAssertNil(iconName())
    }

    func testAnUnknownStoredValueReadsDictusBlue() {
        store.set("violet", forKey: AppIconColor.storeKey)
        XCTAssertEqual(AppIconColor.stored(in: store), .dictusBlue)
    }

    func testTurningTheProPaletteSwitchOffBringsThePrimaryIconBack() {
        choose(.lagoon, proSwitch: false)
        XCTAssertNil(iconName())
        // The choice is kept, and comes back with the switch.
        store.set(true, forKey: AccentSettings.Keys.proPaletteSwitch)
        XCTAssertEqual(iconName(), "AppIcon-Lagoon")
    }

    func testWithoutProThePrimaryIconIsShown() {
        choose(.honey)
        XCTAssertNil(iconName(isPro: false))
    }

    func testTheAppStoreReadsNeitherTheStoreNorTheEntitlement() {
        let icon = AppIconColor.alternateIconName(
            store: { XCTFail("store read on the App Store"); return UserDefaults.standard }(),
            channel: .appStore,
            isPro: { XCTFail("entitlement read on the App Store"); return true }()
        )
        XCTAssertNil(icon)
    }

    /// The names the asset catalog and `ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES` use.
    func testIconNames() {
        XCTAssertEqual(AppIconColor.allCases.compactMap(\.alternateIconName), [
            "AppIcon-Rose", "AppIcon-Apricot", "AppIcon-Honey", "AppIcon-Pistachio",
            "AppIcon-Mint", "AppIcon-Lagoon", "AppIcon-Lavender", "AppIcon-Lilac",
        ])
    }

    // MARK: - Entitlement refresh (#1239)

    private func changeAfterRefresh(shown: String?, isPro: Bool, resolved: Bool = true,
                                    channel: BuildChannel = .testBuild) -> AppIconColor.IconChange {
        AppIconColor.changeAfterEntitlementRefresh(
            shown: shown, entitlementsResolved: resolved, store: store, channel: channel, isPro: isPro
        )
    }

    func testProEndingWithAPastelShownBringsThePrimaryIconBack() {
        choose(.lagoon)
        XCTAssertEqual(changeAfterRefresh(shown: "AppIcon-Lagoon", isPro: false), .switchTo(nil))
        // The choice is kept for Pro's return.
        XCTAssertEqual(AppIconColor.stored(in: store), .lagoon)
    }

    func testProEndedWithThePrimaryIconShownAsksNothing() {
        // Every later launch without Pro: no call, so no iOS alert.
        choose(.lagoon)
        XCTAssertEqual(changeAfterRefresh(shown: nil, isPro: false), .keep)
    }

    func testProComingBackRestoresTheStoredPastel() {
        choose(.lagoon)
        XCTAssertEqual(changeAfterRefresh(shown: nil, isPro: true), .switchTo("AppIcon-Lagoon"))
    }

    func testProStillActiveWithItsPastelShownAsksNothing() {
        choose(.lagoon)
        XCTAssertEqual(changeAfterRefresh(shown: "AppIcon-Lagoon", isPro: true), .keep)
    }

    func testNothingIsAskedBeforeStoreKitHasAnswered() {
        choose(.lagoon)
        XCTAssertEqual(changeAfterRefresh(shown: "AppIcon-Lagoon", isPro: false, resolved: false), .keep)
        XCTAssertEqual(changeAfterRefresh(shown: nil, isPro: true, resolved: false), .keep)
    }

    func testWithTheSwitchOffARefreshKeepsThePrimaryIcon() {
        choose(.lagoon, proSwitch: false)
        XCTAssertEqual(changeAfterRefresh(shown: nil, isPro: true), .keep)
        XCTAssertEqual(changeAfterRefresh(shown: nil, isPro: false), .keep)
    }

    func testAnUntouchedInstallAsksNothingWhateverTheEntitlement() {
        XCTAssertEqual(changeAfterRefresh(shown: nil, isPro: true), .keep)
        XCTAssertEqual(changeAfterRefresh(shown: nil, isPro: false), .keep)
    }

    func testTheAppStoreAsksNothing() {
        choose(.lagoon)
        XCTAssertEqual(changeAfterRefresh(shown: nil, isPro: true, channel: .appStore), .keep)
    }

    func testChangeComparesTheShownIconWithTheWantedOne() {
        XCTAssertEqual(AppIconColor.change(shown: nil, wanted: nil), .keep)
        XCTAssertEqual(AppIconColor.change(shown: "AppIcon-Rose", wanted: "AppIcon-Rose"), .keep)
        XCTAssertEqual(AppIconColor.change(shown: "AppIcon-Rose", wanted: nil), .switchTo(nil))
        XCTAssertEqual(AppIconColor.change(shown: "AppIcon-Rose", wanted: "AppIcon-Mint"), .switchTo("AppIcon-Mint"))
    }

    // MARK: - Colours

    func testDictusBlueIsDrawnWithTheBrandColoursInBothAppearances() {
        let brand = AppIconColor.Colors(tileStart: 0x0D2040, tileEnd: 0x071020, barStart: 0x6BA3FF,
                                        barEnd: 0x2563EB, sideBar: 0xFFFFFF, rim: 0x3D7EFF)
        XCTAssertEqual(AppIconColor.dictusBlue.colors(dark: false), brand)
        XCTAssertEqual(AppIconColor.dictusBlue.colors(dark: true), brand)
    }

    /// Light icons are pale tiles with deep bars, dark icons dark tiles with pale bars and
    /// white side bars, as the brand icon.
    func testEveryPastelIsPaleInLightAndDarkInDark() {
        func luminance(_ rgb: UInt) -> Double {
            (0.2126 * Double((rgb >> 16) & 0xFF) + 0.7152 * Double((rgb >> 8) & 0xFF) + 0.0722 * Double(rgb & 0xFF)) / 255
        }
        for icon in AppIconColor.allCases where icon != .dictusBlue {
            let light = icon.colors(dark: false), dark = icon.colors(dark: true)
            XCTAssertGreaterThan(luminance(light.tileEnd), 0.7, "\(icon) light tile")
            XCTAssertLessThan(luminance(light.barEnd), 0.4, "\(icon) light bar")
            XCTAssertLessThan(luminance(dark.tileStart), 0.2, "\(icon) dark tile")
            XCTAssertGreaterThan(luminance(dark.barStart), 0.75, "\(icon) dark bar")
            XCTAssertEqual(dark.sideBar, 0xFFFFFF, "\(icon) dark side bars")
        }
    }
}
