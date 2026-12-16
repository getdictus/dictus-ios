// DictusCore/Sources/DictusCore/Design/AccentPalette.swift
// The accent colours a Dictus Pro subscriber can pick, one value in light and dark (#1186, #1235, #1248).
import Foundation

/// One appearance of the system: the accent has its own values in each.
public enum AccentAppearance: Sendable, CaseIterable {
    case light
    case dark
}

/// The accent tokens of `DictusColors.swift` for one appearance, as 24-bit RGB values
/// (`0x3D7EFF`).
///
/// Three groups (rule v2, #1248):
/// - the **surface** family is the colour itself, a fill, the same value in light and dark
///   mode (mic pill, return key, chips, tiles, the logo bar), with `onSurface`, its ink, on it;
/// - the **text** family (`accent`, `highlight`, `gradientStart`, `gradientEnd`) is the colour
///   drawn as text, a thin line or a small glyph. It is the fill wherever the fill reads as
///   text, else the colour's ink, else the label colour (`AccentDerivation.textTone`);
/// - the **dark family** (`darkBackground`, `darkCard`, `deepGradientStart`, `deepGradientEnd`)
///   is what replaces the brand navy in dark mode: backgrounds, cards, the swipe-back screen,
///   the Live Activity. Blue keeps the navy.
///
/// WHY plain integers rather than `Color`: this file is the palette's data, and the
/// tests that recompute its contrast ratios run on the Mac (`swift test`), where the
/// SwiftUI colour file is not compiled (`#if os(iOS)`). The `Color` values are built
/// from these numbers on iOS (`AccentTheme`).
public struct AccentSwatch: Equatable, Hashable, Sendable {
    /// `dictusAccent`: text, links, thin lines, tints.
    public let accent: UInt
    /// `dictusAccentHighlight`: the lighter companion of the accent.
    public let highlight: UInt
    /// `dictusGradientStart`: top of the text-family gradients (gradient titles and glyphs).
    public let gradientStart: UInt
    /// `dictusGradientEnd`: bottom of the text-family gradients.
    public let gradientEnd: UInt
    /// `dictusAccentSurface`: the colour as a fill (mic pill, return key, tiles, chips).
    public let surface: UInt
    /// `dictusAccentSurfaceGradientStart`: top of the filled gradients and of the logo bar,
    /// and the waveform's centre bars (#1271).
    public let surfaceGradientStart: UInt
    /// `dictusAccentSurfaceGradientEnd`: bottom of the filled gradients and of the logo bar.
    public let surfaceGradientEnd: UInt
    /// `dictusOnAccent`: the ink, text and glyphs on the surface family. White on blue and
    /// on slate, the colour's very dark tone on a pastel.
    public let onSurface: UInt
    /// `dictusBackground` in dark mode: navy on blue, the colour's darkest tone otherwise.
    public let darkBackground: UInt
    /// `dictusSurface` (cards) in dark mode.
    public let darkCard: UInt
    /// The deep gradient, top (the swipe-back screen in dark mode).
    public let deepGradientStart: UInt
    /// The deep gradient, bottom.
    public let deepGradientEnd: UInt

    public init(accent: UInt, highlight: UInt, gradientStart: UInt, gradientEnd: UInt,
                surface: UInt, surfaceGradientStart: UInt, surfaceGradientEnd: UInt, onSurface: UInt,
                darkBackground: UInt = AccentSwatch.navyBackground, darkCard: UInt = AccentSwatch.navyCard,
                deepGradientStart: UInt = AccentSwatch.navyDeepStart, deepGradientEnd: UInt = AccentSwatch.navyDeepEnd) {
        self.accent = accent
        self.highlight = highlight
        self.gradientStart = gradientStart
        self.gradientEnd = gradientEnd
        self.surface = surface
        self.surfaceGradientStart = surfaceGradientStart
        self.surfaceGradientEnd = surfaceGradientEnd
        self.onSurface = onSurface
        self.darkBackground = darkBackground
        self.darkCard = darkCard
        self.deepGradientStart = deepGradientStart
        self.deepGradientEnd = deepGradientEnd
    }

    /// A one-tone swatch, the blues: the surface is the accent, its gradient the accent's
    /// gradient, white sits on it, and dark mode is the brand navy.
    public init(accent: UInt, highlight: UInt, gradientStart: UInt, gradientEnd: UInt) {
        self.init(accent: accent, highlight: highlight, gradientStart: gradientStart, gradientEnd: gradientEnd,
                  surface: accent, surfaceGradientStart: gradientStart, surfaceGradientEnd: gradientEnd,
                  onSurface: AccentSwatch.white)
    }

    public static let white: UInt = 0xFFFFFF
    /// The brand's dark mode, as shipped: background, cards, the icon's deep gradient.
    public static let navyBackground: UInt = 0x0A1628
    public static let navyCard: UInt = 0x161C2C
    public static let navyDeepStart: UInt = 0x0D2040
    public static let navyDeepEnd: UInt = 0x071020
}

/// The accent colours of the Pro palette (#1235, reshaped by #1248): brand blue, six pastels
/// around the colour wheel, and slate for people who want no colour.
///
/// **Rule v2 (#1248, validated on the round 2 board).** One value per colour, the same in
/// light and dark mode: the mic pill, the return key, fills, chips and the logo bar draw the
/// same hex in both. A pastel is a fill, never text: what sits on it is the colour's ink
/// (lavender `#1C122C`), and where the colour would have to be thin text on a light
/// background, the text tokens fall back on the ink (`AccentDerivation.textTone`). In dark
/// mode the colour's very dark family replaces the brand navy (backgrounds, cards, the Live
/// Activity). Blue stays as it ships.
///
/// Each pastel is only a hue (`seedHue`); `AccentDerivation` computes its values.
/// `AccentPaletteTests` recomputes every contrast ratio.
///
/// The raw value is what the App Group stores (`AccentSettings.Keys.palette`), so a case
/// is never renamed. Older stored values map to their nearest colour (`init(storedValue:)`);
/// any other unknown value reads as `.blue`.
public enum AccentPalette: String, CaseIterable, Sendable {
    /// Bleu, the brand blue every install has today. Its values are the shipped ones.
    case blue
    case rose
    /// Pêche.
    case peach
    /// Miel.
    case honey
    /// Menthe.
    case mint
    /// Lagon.
    case lagoon
    /// Lavande.
    case lavender
    /// Ardoise: a mid slate gray, the colour for people who want none. Replaced the
    /// anthracite of the first round (#1248), which vanished in dark mode.
    case slate

    /// The palette a stored string names.
    ///
    /// - The six colours of #1186 were replaced by the pastels on 12/12: each reads as its
    ///   nearest pastel, graphite as slate.
    /// - `charcoal`, the anthracite of #1248's first round, reads as slate: same place in
    ///   the grid, same "no colour" intent.
    /// - `custom`, the free colour picker removed by #1248, reads as blue.
    /// - Anything else unknown, as blue.
    public init(storedValue: String) {
        if let palette = AccentPalette(rawValue: storedValue) {
            self = palette
            return
        }
        switch storedValue {
        case "violet": self = .lavender
        case "orchid": self = .rose
        case "teal": self = .lagoon
        case "gold": self = .honey
        case "graphite", "charcoal": self = .slate
        default: self = .blue
        }
    }

    /// The seed hue (OKLCH degrees) of a pastel; nil for blue and slate.
    public var seedHue: Double? {
        switch self {
        case .blue, .slate: return nil
        case .rose: return 355
        case .peach: return 55
        case .honey: return 88
        case .mint: return 170
        case .lagoon: return 222
        case .lavender: return 300
        }
    }

    /// The chroma every pastel is seeded with, before `AccentDerivation` caps it.
    static let seedChroma = 0.10

    /// The tokens of this colour in `appearance`. Only the text family may differ between
    /// the two appearances; the fills and the dark family never do.
    public func swatch(_ appearance: AccentAppearance) -> AccentSwatch {
        switch self {
        case .blue: return Self.shippedBlue
        case .slate: return AccentDerivation.swatch(fill: Self.slateFill, appearance)
        default:
            return AccentDerivation.swatch(hue: seedHue ?? 0, chroma: Self.seedChroma, appearance)
        }
    }

    /// The blue as it has shipped since 1.0, in both appearances: `#3D7EFF`, `#6BA3FF`,
    /// `#6BA3FF`, `#2563EB`, white on it, the navy dark mode. Kept as it is in light mode
    /// too, although `#3D7EFF` reads at 3.7:1 as text on white: it is the brand.
    public static let shippedBlue = AccentSwatch(
        accent: 0x3D7EFF, highlight: 0x6BA3FF, gradientStart: 0x6BA3FF, gradientEnd: 0x2563EB
    )

    /// Slate's fill family and dark family, fixed values (#1248 round 2): a gray has no hue
    /// to derive from. `#70757C` is a filled control on every background (3:1 or more) with
    /// white on it at 4.6:1.
    static let slateFill = AccentDerivation.Fill(
        surface: 0x70757C, gradientStart: 0x70757C, gradientEnd: 0x5F636A, ink: AccentSwatch.white,
        darkBackground: 0x111214, darkCard: 0x1D1E21, deepGradientStart: 0x2A2D33, deepGradientEnd: 0x16181C
    )
}

/// The accent that is drawn: a colour of the palette. What `AccentSettings.effective`
/// answers and what the `Color` cache is keyed on.
///
/// WHY a type of its own around one palette case: it is the value every reader of the
/// rule passes around (the theme, its cache, the Live Activity), and the place the Live
/// Activity's values are decided.
public struct AccentChoice: Equatable, Hashable, Sendable {
    public let palette: AccentPalette

    public init(palette: AccentPalette) {
        self.palette = palette
    }

    /// Today's blue, as shipped: what every install draws with the Pro palette switch off.
    public static let shippedBlue = AccentChoice(palette: .blue)

    /// The tokens of this choice in `appearance`.
    public func swatch(_ appearance: AccentAppearance) -> AccentSwatch {
        palette.swatch(appearance)
    }

    /// The tokens the Live Activity and the Dynamic Island draw with (#1235): the dark
    /// values, always. Both sit on a dark surface whatever the phone's mode (the island is
    /// black, the Lock Screen banner is filled with `darkBackground`), and the dark values
    /// are the ones checked for contrast on dark backgrounds. On blue, the shipped values.
    public var liveActivitySwatch: AccentSwatch {
        swatch(.dark)
    }
}
