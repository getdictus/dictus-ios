// DictusCore/Sources/DictusCore/Design/AccentPalette.swift
// The accent colours a Dictus Pro subscriber can pick, in light and dark (#1186, #1235).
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
/// it. On blue both families are the shipped blue and the ink is white.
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
    /// `dictusOnAccent`: text and glyphs on the surface family. White on blue, navy on
    /// the pastels.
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

/// The accent colours of the Pro palette (#1235): brand blue, six pastels, and a colour the
/// subscriber picks.
///
/// Each pastel is only a hue (`seedHue`). `AccentDerivation` computes its values, the same
/// rule as for a custom colour, so every text on the accent and every accent used as text
/// reads at 4.5:1 or more. `AccentDerivationTests` recomputes every ratio.
///
/// The raw value is what the App Group stores (`AccentSettings.Keys.palette`), so a case
/// is never renamed. The colours of the first palette (#1186) map to their nearest pastel
/// (`init(storedValue:)`); any other unknown value reads as `.blue`.
public enum AccentPalette: String, CaseIterable, Sendable {
    /// Bleu, the brand blue every install has today. Its values are the shipped ones.
    case blue
    /// Lavande.
    case lavender
    case rose
    /// Pêche.
    case peach
    /// Miel.
    case honey
    /// Menthe.
    case mint
    /// Lagon.
    case lagoon
    /// Personnalisée: a colour picked with the system colour picker, stored as RGB
    /// (`AccentSettings.Keys.customColor`). Drawn as blue until a colour is stored.
    case custom

    /// The palette a stored string names. The six colours of #1186 were replaced by the
    /// pastels on 12/12: each old value reads as its nearest pastel, graphite (no pastel
    /// near it) as blue. Anything else unknown, as blue.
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
        default: self = .blue
        }
    }

    /// The seed hue (OKLCH degrees) of a pastel; nil for blue and the custom colour.
    public var seedHue: Double? {
        switch self {
        case .blue, .custom: return nil
        case .lavender: return 300
        case .rose: return 355
        case .peach: return 55
        case .honey: return 88
        case .mint: return 170
        case .lagoon: return 222
        }
    }

    /// The chroma every pastel is seeded with, before `AccentDerivation` caps it.
    static let seedChroma = 0.10

    /// The tokens of this colour in `appearance`.
    ///
    /// Blue is the shipped blue in both appearances, the same values `DictusColors` has
    /// always had. Its adjusted variant is `AccentPalette.adjustedBlue(_:)`, used only behind
    /// its own switch (`AccentSettings`). `.custom` has no values of its own: without a
    /// stored colour it is blue (`AccentChoice.swatch(_:)` derives it from the pick).
    public func swatch(_ appearance: AccentAppearance) -> AccentSwatch {
        guard let hue = seedHue else { return Self.shippedBlue }
        let seedLightness = appearance == .light ? AccentDerivation.textStart : AccentDerivation.surfaceStart
        return AccentDerivation.swatch(lightness: seedLightness, chroma: Self.seedChroma, hue: hue, appearance)
    }

    /// The blue as it has shipped since 1.0, in both appearances: `#3D7EFF`, `#6BA3FF`,
    /// `#6BA3FF`, `#2563EB`, white on it. It fails 4.5:1 for text in light mode (study,
    /// section 2, "Pre-existing finding"), which is why `adjustedBlue(_:)` exists.
    public static let shippedBlue = AccentSwatch(
        accent: 0x3D7EFF, highlight: 0x6BA3FF, gradientStart: 0x6BA3FF, gradientEnd: 0x2563EB
    )

    /// The blue with the #1186 palette's rule applied (`palette.csv`, "Bleu (shipped),
    /// solved"): same hue and chroma, lightness moved just enough to pass every check.
    /// Darker in light mode (`#0D4DCA`), barely lighter in dark mode (`#4886FF`).
    ///
    /// Pierre wants to compare it on TestFlight before deciding (2026-12-08), so it acts
    /// only behind its own switch (`AccentSettings.Keys.adjustedBlueSwitch`).
    public static func adjustedBlue(_ appearance: AccentAppearance) -> AccentSwatch {
        switch appearance {
        case .light:
            return AccentSwatch(accent: 0x0D4DCA, highlight: 0x3E74CB, gradientStart: 0x3E74CB, gradientEnd: 0x0035AD)
        case .dark:
            return AccentSwatch(accent: 0x4886FF, highlight: 0x76AAFF, gradientStart: 0x76AAFF, gradientEnd: 0x306CEB)
        }
    }
}

/// The accent that is drawn: a colour of the palette, for blue whether it is the adjusted
/// one, and for « Personnalisée » the colour picked. What `AccentSettings.effective`
/// answers and what the `Color` cache is keyed on.
///
/// WHY a separate type and not more palette cases: the adjusted blue is not a colour a
/// subscriber picks. It is another value of the same blue, chosen by a switch that also
/// applies to users without Pro. The custom colour is a value, not a case.
public struct AccentChoice: Equatable, Hashable, Sendable {
    public let palette: AccentPalette
    /// True only on `.blue`: the initializer drops it on any other colour.
    public let usesAdjustedBlue: Bool
    /// The 24-bit RGB picked for `.custom`; nil on every other colour.
    public let customColor: UInt?

    /// - Parameters:
    ///   - usesAdjustedBlue: kept only on `.blue`.
    ///   - customColor: kept only on `.custom`. `.custom` without a colour is blue, so a
    ///     choice that cannot be drawn never exists.
    public init(palette: AccentPalette, usesAdjustedBlue: Bool = false, customColor: UInt? = nil) {
        let resolved: AccentPalette = palette == .custom && customColor == nil ? .blue : palette
        self.palette = resolved
        self.usesAdjustedBlue = usesAdjustedBlue && resolved == .blue
        self.customColor = resolved == .custom ? customColor.map { $0 & 0xFFFFFF } : nil
    }

    /// Today's blue, as shipped: what every install draws with both switches off.
    public static let shippedBlue = AccentChoice(palette: .blue)

    /// The tokens of this choice in `appearance`.
    public func swatch(_ appearance: AccentAppearance) -> AccentSwatch {
        if usesAdjustedBlue { return AccentPalette.adjustedBlue(appearance) }
        if let customColor { return AccentDerivation.swatch(from: customColor, appearance) }
        return palette.swatch(appearance)
    }

    /// The tokens the Live Activity and the Dynamic Island draw with (#1235).
    ///
    /// - **Dark values, always**: both sit on a dark surface whatever the phone's mode (the
    ///   island is black, the Lock Screen banner is filled with #0A1628), and the dark
    ///   values are the ones checked for contrast on dark backgrounds.
    /// - **Never the adjusted blue**: on blue, the shipped values, as the logo
    ///   (`Color.dictusLogoGradientStart`). With the Pro palette off or on blue, the
    ///   activity draws what it always has.
    public var liveActivitySwatch: AccentSwatch {
        AccentChoice(palette: palette, customColor: customColor).swatch(.dark)
    }
}
