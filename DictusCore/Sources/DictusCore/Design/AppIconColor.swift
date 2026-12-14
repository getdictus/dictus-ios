// DictusCore/Sources/DictusCore/Design/AppIconColor.swift
// The Home Screen icon colour (#1235), a setting of its own, independent of the accent.
import Foundation

/// The app icon colours: Dictus blue, the brand and App Store icon (default), eight
/// pastels around the colour wheel, and Ardoise, the slate gray of the accent (#1248).
///
/// iOS cannot recolour an app icon at run time: it can only switch to one of the icons
/// shipped in the bundle (`UIApplication.setAlternateIconName`). So each pastel has its own
/// icon set in the app's asset catalog (`AppIcon-Rose`, …), listed in
/// `ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES`. Dictus blue is the primary icon, which
/// `nil` selects.
///
/// The PNGs are rendered from `colors` and `DictusLogoGeometry` by `AppIconRenderTests`,
/// which also fails when a committed PNG no longer matches:
///
/// - **light and dark**: the same icon, built as the Dictus logo is (#1248): a dark tile of
///   the hue, a pastel centre bar, white side bars at 45 % and 65 %. The light pastel tile
///   with a deep bar of #1235 was the logo inverted, and was dropped;
/// - **tinted**: white bars on black, as the brand icon; iOS tints it.
public enum AppIconColor: String, CaseIterable, Sendable {
    case dictusBlue
    case rose
    case apricot
    case honey
    case pistachio
    case mint
    case lagoon
    case lavender
    case lilac
    /// Ardoise, the icon of the slate accent (#1248). A case of its own, added last: the raw
    /// value is what the App Group stores, so the existing choices keep theirs.
    case slate

    /// The alternate icon's name in the asset catalog; nil for Dictus blue.
    public var alternateIconName: String? {
        guard self != .dictusBlue else { return nil }
        return "AppIcon-" + rawValue.prefix(1).uppercased() + rawValue.dropFirst()
    }

    // MARK: - Colours

    /// Colours of one icon variant, 24-bit RGB.
    public struct Colors: Equatable, Sendable {
        public let tileStart: UInt
        public let tileEnd: UInt
        public let barStart: UInt
        public let barEnd: UInt
        public let sideBar: UInt
        public let rim: UInt
    }

    /// The brand icon's colours (`assets/brand/appicon-dark.svg`), in both appearances.
    public static let brandColors = Colors(tileStart: 0x0D2040, tileEnd: 0x071020, barStart: 0x6BA3FF,
                                           barEnd: 0x2563EB, sideBar: 0xFFFFFF, rim: 0x3D7EFF)

    /// The icon's colours, the same in light and dark mode: the logo's dark tile and pale
    /// centre bar (#1248).
    ///
    /// Each pastel is one OKLCH hue (rose 8°, apricot 55°, honey 92°, pistachio 132°,
    /// mint 172°, lagoon 218°, lavender 288°, lilac 330°) at fixed lightness and chroma,
    /// approved as mock-ups on 2026-12-12 (proofs/1235-picker, `1235-picker-round2`):
    /// tile L 0.27 → 0.19, centre bar L 0.90 → 0.74, rim L 0.70. The values are written
    /// out in sRGB so that the icon never depends on a colour conversion.
    ///
    /// Ardoise (#1248) takes the same lightness steps at the hue and chroma of the slate
    /// accent `#70757C` (OKLCH 257°, C 0.012): a blue-gray, not a pastel.
    public var colors: Colors {
        switch self {
        case .dictusBlue: return Self.brandColors
        case .rose: return Colors(tileStart: 0x391D22, tileEnd: 0x210D11, barStart: 0xFFD0D7, barEnd: 0xEB8A9C, sideBar: 0xFFFFFF, rim: 0xD48492)
        case .apricot: return Colors(tileStart: 0x372010, tileEnd: 0x200F04, barStart: 0xFFD4B8, barEnd: 0xE5955D, sideBar: 0xFFFFFF, rim: 0xCF8D60)
        case .honey: return Colors(tileStart: 0x2E2609, tileEnd: 0x191302, barStart: 0xF1DDA1, barEnd: 0xC6A848, sideBar: 0xFFFFFF, rim: 0xB59D51)
        case .pistachio: return Colors(tileStart: 0x1E2B13, tileEnd: 0x0E1706, barStart: 0xCBEAB3, barEnd: 0x8EBB69, sideBar: 0xFFFFFF, rim: 0x87AC69)
        case .mint: return Colors(tileStart: 0x092D24, tileEnd: 0x011912, barStart: 0xA7F0D8, barEnd: 0x47C3A2, sideBar: 0xFFFFFF, rim: 0x53B397)
        case .lagoon: return Colors(tileStart: 0x042C35, tileEnd: 0x00171E, barStart: 0xA5EBFF, barEnd: 0x36BDDD, sideBar: 0xFFFFFF, rim: 0x48ADC8)
        case .lavender: return Colors(tileStart: 0x25233B, tileEnd: 0x131123, barStart: 0xDCD9FF, barEnd: 0xA79EF2, sideBar: 0xFFFFFF, rim: 0x9B94D9)
        case .lilac: return Colors(tileStart: 0x331E31, tileEnd: 0x1C0E1B, barStart: 0xFDCBF8, barEnd: 0xD58ECF, sideBar: 0xFFFFFF, rim: 0xC287BC)
        case .slate: return Colors(tileStart: 0x23272C, tileEnd: 0x101419, barStart: 0xD9DEE6, barEnd: 0xA6ABB3, sideBar: 0xFFFFFF, rim: 0x9A9FA6)
        }
    }

    // MARK: - The setting

    /// String, an `AppIconColor` raw value, in the App Group. Absent: Dictus blue.
    public static let storeKey = "dictus.appIcon"

    /// The stored choice, Dictus blue when absent or unknown.
    public static func stored(in store: UserDefaults) -> AppIconColor {
        store.string(forKey: storeKey).flatMap(AppIconColor.init(rawValue:)) ?? .dictusBlue
    }

    /// The alternate icon the Home Screen should show, `nil` for the primary icon.
    ///
    /// A pastel is shown only while every condition holds: a test build (the switches have
    /// no screen on the App Store), the Pro palette switch on, Pro active, and a pastel
    /// chosen. Any other state reads the primary icon, so turning the switch off brings
    /// Dictus blue back, and the stored choice returns when the switch is turned on again.
    ///
    /// `store` and `isPro` are autoclosures, as in `AccentSettings.effective`: the App Store
    /// case touches neither.
    public static func alternateIconName(
        store: @autoclosure () -> UserDefaults,
        channel: BuildChannel,
        isPro: @autoclosure () -> Bool
    ) -> String? {
        guard AccentSettings.areSwitchesAvailable(on: channel) else { return nil }
        let defaults = store()
        let proSwitch = defaults.object(forKey: AccentSettings.Keys.proPaletteSwitch) as? Bool
            ?? AccentSettings.Defaults.proPaletteSwitch
        guard proSwitch, isPro() else { return nil }
        return stored(in: defaults).alternateIconName
    }

    // MARK: - Keeping the Home Screen in step

    /// What to ask iOS for: nothing, or a switch to one icon (`nil`, the primary icon).
    public enum IconChange: Equatable, Sendable {
        case keep
        case switchTo(String?)
    }

    /// Compare the icon iOS shows with the one the rule wants.
    ///
    /// WHY `.keep` matters: iOS shows its alert (« Vous avez modifié l'icône de Dictus »)
    /// on every `setAlternateIconName` call, even one that keeps the same icon. So a
    /// call is made only when the two differ.
    public static func change(shown: String?, wanted: String?) -> IconChange {
        shown == wanted ? .keep : .switchTo(wanted)
    }

    /// What an entitlement refresh asks for (#1239): launch, return to the foreground,
    /// a purchase, an expiry, the debug override.
    ///
    /// Pro ending while a pastel is shown brings the primary icon back once; Pro coming
    /// back restores the stored pastel, which the reset leaves untouched, as the Pro
    /// palette switch does. Already on the right icon, nothing is asked, so a launch
    /// shows no alert.
    ///
    /// - Parameter entitlementsResolved: `ProStatusManager.hasResolvedEntitlements`.
    ///   Before StoreKit's first scan of the launch the paid half is the App Group's
    ///   leftover, and acting on it could switch the icon one way and back seconds later,
    ///   two alerts for nothing. Until then, `.keep`.
    public static func changeAfterEntitlementRefresh(
        shown: String?,
        entitlementsResolved: Bool,
        store: @autoclosure () -> UserDefaults,
        channel: BuildChannel,
        isPro: @autoclosure () -> Bool
    ) -> IconChange {
        guard entitlementsResolved else { return .keep }
        return change(
            shown: shown,
            wanted: alternateIconName(store: store(), channel: channel, isPro: isPro())
        )
    }
}
