// DictusCore/Sources/DictusCore/Design/AccentPalette.swift
// The accent colours a Dictus Pro subscriber can pick, in light and dark (#1186, #1235, #1248).
import Foundation

/// One appearance of the system: the accent has its own values in each.
public enum AccentAppearance: Sendable, CaseIterable {
    case light
    case dark
}

/// The accent tokens of `DictusColors.swift` for one appearance, as 24-bit RGB values
/// (`0x3D7EFF`).
///
/// Two tones (#1235): the **text** family (`accent`, `highlight`, `gradientStart`,
/// `gradientEnd`) is the accent drawn as text, a thin line or a glyph on the app's
/// backgrounds; the **surface** family is the accent as a fill, with `onSurface` drawn on
/// it. On blue both families are the shipped blue and the ink is white. On a pastel the
/// surface is the pastel in both modes and the text family is navy in light mode (#1248).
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
    /// `dictusGradientStart`: top of the text-family gradients (waveform, text gradients).
    public let gradientStart: UInt
    /// `dictusGradientEnd`: bottom of the text-family gradients.
    public let gradientEnd: UInt
    /// `dictusAccentSurface`: the accent as a fill (mic pill, tiles, selected states).
    public let surface: UInt
    /// `dictusAccentSurfaceGradientStart`: top of the filled gradients.
    public let surfaceGradientStart: UInt
    /// `dictusAccentSurfaceGradientEnd`: bottom of the filled gradients, the mode face.
    public let surfaceGradientEnd: UInt
    /// `dictusOnAccent`: text and glyphs on the surface family. White on blue and on
    /// light-mode charcoal, navy on the pastels and on dark-mode charcoal.
    public let onSurface: UInt

    public init(accent: UInt, highlight: UInt, gradientStart: UInt, gradientEnd: UInt,
                surface: UInt, surfaceGradientStart: UInt, surfaceGradientEnd: UInt, onSurface: UInt) {
        self.accent = accent
        self.highlight = highlight
        self.gradientStart = gradientStart
        self.gradientEnd = gradientEnd
        self.surface = surface
        self.surfaceGradientStart = surfaceGradientStart
        self.surfaceGradientEnd = surfaceGradientEnd
        self.onSurface = onSurface
    }

    /// A one-tone swatch, the blues: the surface is the accent, its gradient the accent's
    /// gradient, and white sits on it.
    public init(accent: UInt, highlight: UInt, gradientStart: UInt, gradientEnd: UInt) {
        self.init(accent: accent, highlight: highlight, gradientStart: gradientStart, gradientEnd: gradientEnd,
                  surface: accent, surfaceGradientStart: gradientStart, surfaceGradientEnd: gradientEnd,
                  onSurface: AccentSwatch.white)
    }

    public static let white: UInt = 0xFFFFFF
}

/// The accent colours of the Pro palette (#1235, reshaped by #1248): brand blue, six pastels
/// around the colour wheel, and charcoal for people who want no colour.
///
/// One value per colour, the same in light and dark mode (#1248): no adjusted blue, no
/// darkened shade of a pastel. What changes with the mode is only where the colour may be
/// drawn, the contrast rule of `AccentDerivation`:
///
/// - a **pastel is a fill** (mic pill, tiles, filled buttons, selected states) with navy
///   on it. Drawn as text or a thin line on a light background it would not read (honey on
///   white is 1.9:1), so in light mode the text tokens are navy; in dark mode they are the
///   pastel, which reads on the dark backgrounds;
/// - **charcoal** is the one exception to "the same in both modes": a charcoal fill
///   disappears on a black background, so in dark mode it turns into a light gray fill with
///   navy on it (`charcoalDark`), as iOS's own monochrome controls do.
///
/// Each pastel is only a hue (`seedHue`); `AccentDerivation` computes its value.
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
    /// Anthracite: a charcoal gray, the colour for people who want none.
    case charcoal

    /// The palette a stored string names.
    ///
    /// - The six colours of #1186 were replaced by the pastels on 12/12: each reads as its
    ///   nearest pastel, graphite as charcoal.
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
        case "graphite": self = .charcoal
        default: self = .blue
        }
    }

    /// The seed hue (OKLCH degrees) of a pastel; nil for blue and charcoal.
    public var seedHue: Double? {
        switch self {
        case .blue, .charcoal: return nil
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

    /// The tokens of this colour in `appearance`.
    ///
    /// Blue is the shipped blue in both appearances, the same values `DictusColors` has
    /// always had. A pastel is its one pastel in both, with navy text in light mode.
    /// Charcoal is charcoal in light mode and light gray in dark mode.
    public func swatch(_ appearance: AccentAppearance) -> AccentSwatch {
        switch self {
        case .blue: return Self.shippedBlue
        case .charcoal: return appearance == .light ? Self.charcoalLight : Self.charcoalDark
        default:
            return AccentDerivation.swatch(hue: seedHue ?? 0, chroma: Self.seedChroma, appearance)
        }
    }

    /// The blue as it has shipped since 1.0, in both appearances: `#3D7EFF`, `#6BA3FF`,
    /// `#6BA3FF`, `#2563EB`, white on it. Kept as it is in light mode too (#1248), although
    /// `#3D7EFF` reads at 3.7:1 as text on white: it is the brand, and the adjusted blue
    /// that fixed it was refused.
    public static let shippedBlue = AccentSwatch(
        accent: 0x3D7EFF, highlight: 0x6BA3FF, gradientStart: 0x6BA3FF, gradientEnd: 0x2563EB
    )

    /// Charcoal in light mode: a charcoal fill with white on it, and charcoal text, which
    /// reads on every light background.
    public static let charcoalLight = AccentSwatch(
        accent: 0x2E3238, highlight: 0x4A4F57, gradientStart: 0x4A4F57, gradientEnd: 0x1E2126,
        surface: 0x2E3238, surfaceGradientStart: 0x464B53, surfaceGradientEnd: 0x1E2126,
        onSurface: AccentSwatch.white
    )

    /// Charcoal in dark mode: a light gray fill with navy on it, and light gray text.
    ///
    /// WHY not the charcoal of light mode: `#2E3238` on the keyboard's `#171717` or on black
    /// is 1.6:1 or less, so the mic pill and every selected state would vanish. A light gray
    /// keeps "no colour" and stays visible, with no outline to add at every call site.
    public static let charcoalDark = AccentSwatch(
        accent: 0xD5D8DD, highlight: 0xE6E8EB, gradientStart: 0xE6E8EB, gradientEnd: 0xB9BDC4,
        surface: 0xD5D8DD, surfaceGradientStart: 0xE6E8EB, surfaceGradientEnd: 0xB9BDC4,
        onSurface: AccentDerivation.navy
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
    /// black, the Lock Screen banner is filled with #0A1628), and the dark values are the
    /// ones checked for contrast on dark backgrounds. On blue, the shipped values.
    public var liveActivitySwatch: AccentSwatch {
        swatch(.dark)
    }
}
