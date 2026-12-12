// DictusCore/Sources/DictusCore/Design/AccentAppIcon.swift
// The optional app icon in the Pro accent colour (#1235): which icon is shown, and the
// colours each icon is drawn with.
import Foundation

/// The Home Screen icon that matches the accent colour, a Dictus Pro option.
///
/// iOS cannot recolour an app icon at run time: it can only switch to one of the icons
/// shipped in the bundle (`UIApplication.setAlternateIconName`). So each colour of the
/// palette but blue has its own icon set in the app's asset catalog (`AppIcon-Violet`, …),
/// listed in `ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES`. Blue is the primary icon,
/// the brand and App Store one, which `nil` selects.
///
/// The PNGs are rendered from these colours and `DictusLogoGeometry` by
/// `AccentAppIconRenderTests`, which also fails when a committed PNG no longer matches.
public enum AccentAppIcon {

    // MARK: - Which icon

    /// The alternate icon the Home Screen should show, `nil` for the brand icon.
    ///
    /// A matching icon is shown only while every condition holds: a test build (the
    /// switches have no screen on the App Store), the Pro palette switch on, the matching
    /// icon switch on, Pro active, and a colour other than blue. Any other state reads the
    /// brand icon, so turning one of them off brings the blue icon back.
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
        let iconSwitch = defaults.object(forKey: AccentSettings.Keys.matchingIconSwitch) as? Bool
            ?? AccentSettings.Defaults.matchingIconSwitch
        guard proSwitch, iconSwitch, isPro() else { return nil }
        return AccentSettings.storedPalette(in: defaults).alternateIconName
    }

    // MARK: - What each icon is drawn with

    /// The brand icon's tile, top-left to bottom-right (`assets/brand/appicon-dark.svg`).
    public static let brandTileStart: UInt = 0x0D2040
    public static let brandTileEnd: UInt = 0x071020

    /// The colours of `palette`'s icon.
    ///
    /// - **Centre bar and rim**: the dark-appearance swatch. The tile is dark in every
    ///   appearance, as the brand icon's is, and the dark values are the ones checked
    ///   against a dark background. For blue they are the brand's own (`#6BA3FF` →
    ///   `#2563EB`, rim `#3D7EFF`).
    /// - **Tile**: the brand navy turned to the accent's hue (`tile(_:)`), so no blue is
    ///   left behind a gold or teal bar.
    public static func colors(_ palette: AccentPalette) -> Colors {
        let swatch = palette.swatch(.dark)
        return Colors(
            tileStart: tile(brandTileStart, toward: swatch.accent),
            tileEnd: tile(brandTileEnd, toward: swatch.accent),
            barStart: swatch.gradientStart,
            barEnd: swatch.gradientEnd,
            rim: swatch.accent
        )
    }

    /// The five colours of one icon, as 24-bit RGB values.
    public struct Colors: Equatable, Sendable {
        public let tileStart: UInt
        public let tileEnd: UInt
        public let barStart: UInt
        public let barEnd: UInt
        public let rim: UInt
    }

    /// A brand tile colour moved to `accent`: its hue turned by the angle between the brand
    /// blue and the accent, its saturation scaled by theirs, its brightness kept.
    ///
    /// WHY relative to the brand blue rather than the accent's own hue: blue then turns by
    /// zero and keeps the navy exactly, and a low-chroma accent (graphite) gives a tile as
    /// grey as it is.
    static func tile(_ brand: UInt, toward accent: UInt) -> UInt {
        let reference = HSB(AccentPalette.shippedBlue.accent)
        let target = HSB(accent)
        let base = HSB(brand)
        let hue = (base.hue + target.hue - reference.hue).truncatingRemainder(dividingBy: 1) + 1
        let saturation = base.saturation * min(1, target.saturation / reference.saturation)
        return HSB(hue: hue.truncatingRemainder(dividingBy: 1), saturation: saturation, brightness: base.brightness).rgb
    }
}

extension AccentPalette {
    /// The name of this colour's icon set in the app's asset catalog, `nil` for blue, which
    /// is the primary icon. Also the name passed to `setAlternateIconName`, so it is never
    /// renamed without renaming the set.
    public var alternateIconName: String? {
        switch self {
        case .blue: return nil
        case .violet: return "AppIcon-Violet"
        case .orchid: return "AppIcon-Orchid"
        case .teal: return "AppIcon-Teal"
        case .gold: return "AppIcon-Gold"
        case .graphite: return "AppIcon-Graphite"
        }
    }
}

/// Hue, saturation and brightness, each in 0...1, of a 24-bit RGB value.
struct HSB: Equatable {
    let hue: Double
    let saturation: Double
    let brightness: Double

    init(hue: Double, saturation: Double, brightness: Double) {
        self.hue = hue
        self.saturation = saturation
        self.brightness = brightness
    }

    init(_ rgb: UInt) {
        let r = Double((rgb >> 16) & 0xFF) / 255
        let g = Double((rgb >> 8) & 0xFF) / 255
        let b = Double(rgb & 0xFF) / 255
        let maximum = max(r, g, b)
        let delta = maximum - min(r, g, b)
        var hue = 0.0
        if delta > 0 {
            switch maximum {
            case r: hue = ((g - b) / delta).truncatingRemainder(dividingBy: 6)
            case g: hue = (b - r) / delta + 2
            default: hue = (r - g) / delta + 4
            }
            hue /= 6
            if hue < 0 { hue += 1 }
        }
        self.init(hue: hue, saturation: maximum > 0 ? delta / maximum : 0, brightness: maximum)
    }

    /// Back to a 24-bit RGB value, each channel rounded.
    var rgb: UInt {
        let sector = hue * 6
        let chroma = brightness * saturation
        let x = chroma * (1 - abs(sector.truncatingRemainder(dividingBy: 2) - 1))
        let channels: [Double]
        switch Int(sector) % 6 {
        case 0: channels = [chroma, x, 0]
        case 1: channels = [x, chroma, 0]
        case 2: channels = [0, chroma, x]
        case 3: channels = [0, x, chroma]
        case 4: channels = [x, 0, chroma]
        default: channels = [chroma, 0, x]
        }
        let m = brightness - chroma
        func channel(_ value: Double) -> UInt { UInt(((value + m) * 255).rounded()) }
        return channel(channels[0]) << 16 | channel(channels[1]) << 8 | channel(channels[2])
    }
}
