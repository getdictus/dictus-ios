// DictusCore/Sources/DictusCore/Design/AccentPalette.swift
// The six accent colours a Dictus Pro subscriber can pick, in light and dark (#1186).
import Foundation

/// One appearance of the system: the accent has its own values in each.
public enum AccentAppearance: Sendable, CaseIterable {
    case light
    case dark
}

/// The four accent tokens of `DictusColors.swift` for one appearance, as 24-bit RGB values
/// (`0x3D7EFF`).
///
/// WHY plain integers rather than `Color`: this file is the palette's data, and the
/// tests that recompute its contrast ratios run on the Mac (`swift test`), where the
/// SwiftUI colour file is not compiled (`#if os(iOS)`). The `Color` values are built
/// from these numbers on iOS (`AccentTheme`, PR 2 of the study).
public struct AccentSwatch: Equatable, Hashable, Sendable {
    /// `dictusAccent`: text, links, the mic, the selected states.
    public let accent: UInt
    /// `dictusAccentHighlight`: the lighter companion of the accent.
    public let highlight: UInt
    /// `dictusGradientStart`: top of the gradients (waveform, gradient mic).
    public let gradientStart: UInt
    /// `dictusGradientEnd`: bottom of the gradients, the Smart Mode mic face.
    public let gradientEnd: UInt

    public init(accent: UInt, highlight: UInt, gradientStart: UInt, gradientEnd: UInt) {
        self.accent = accent
        self.highlight = highlight
        self.gradientStart = gradientStart
        self.gradientEnd = gradientEnd
    }
}

/// The accent colours of the Pro palette (docs/research/1186-accent-colour/README.md,
/// section 2, and `palette.csv`, rows marked `kept`).
///
/// WHY a short palette and not a free picker: every value below was checked for WCAG
/// contrast on the app's and the keyboard's backgrounds (4.5:1 for text, 3:1 for icons),
/// and for distance from the recording red and the success green. A colour picked
/// freely would be checked by nobody. `AccentPaletteTests` recomputes every ratio.
///
/// The raw value is what the App Group stores (`AccentSettings.Keys.palette`), so a case
/// is never renamed: an unknown stored value reads as `.blue`.
public enum AccentPalette: String, CaseIterable, Sendable {
    /// Bleu, the brand blue every install has today. Its values are the shipped ones.
    case blue
    case violet
    /// Orchidée.
    case orchid
    /// Sarcelle.
    case teal
    /// Or.
    case gold
    case graphite

    /// The four tokens of this colour in `appearance`.
    ///
    /// Blue is the shipped blue in both appearances, the same four values `DictusColors`
    /// has always had. Its adjusted variant is `AccentPalette.adjustedBlue(_:)`, used only
    /// behind its own switch (`AccentSettings`).
    public func swatch(_ appearance: AccentAppearance) -> AccentSwatch {
        switch (self, appearance) {
        case (.blue, _):
            return Self.shippedBlue
        case (.violet, .light):
            return AccentSwatch(accent: 0x6932CC, highlight: 0x7B65D0, gradientStart: 0x7B65D0, gradientEnd: 0x5700B5)
        case (.violet, .dark):
            return AccentSwatch(accent: 0x9871FF, highlight: 0xAE9EFF, gradientStart: 0xAE9EFF, gradientEnd: 0x8455EA)
        case (.orchid, .light):
            return AccentSwatch(accent: 0x9500A6, highlight: 0xA353B4, gradientStart: 0xA353B4, gradientEnd: 0x760082)
        case (.orchid, .dark):
            return AccentSwatch(accent: 0xD945EC, highlight: 0xE585F8, gradientStart: 0xE585F8, gradientEnd: 0xC40DD5)
        case (.teal, .light):
            return AccentSwatch(accent: 0x006078, highlight: 0x467A8A, gradientStart: 0x467A8A, gradientEnd: 0x00495D)
        case (.teal, .dark):
            return AccentSwatch(accent: 0x1596B7, highlight: 0x67B1C7, gradientStart: 0x67B1C7, gradientEnd: 0x007E9C)
        case (.gold, .light):
            return AccentSwatch(accent: 0x795000, highlight: 0x8E6E44, gradientStart: 0x8E6E44, gradientEnd: 0x5E3E00)
        case (.gold, .dark):
            return AccentSwatch(accent: 0xC88800, highlight: 0xDCAA67, gradientStart: 0xDCAA67, gradientEnd: 0xAA7400)
        case (.graphite, .light):
            return AccentSwatch(accent: 0x4A5A6F, highlight: 0x687585, gradientStart: 0x687585, gradientEnd: 0x35455B)
        case (.graphite, .dark):
            return AccentSwatch(accent: 0x7C8DA4, highlight: 0x9DAABB, gradientStart: 0x9DAABB, gradientEnd: 0x65768E)
        }
    }

    /// The blue as it has shipped since 1.0, in both appearances: `#3D7EFF`, `#6BA3FF`,
    /// `#6BA3FF`, `#2563EB`. It fails 4.5:1 for text in light mode (study, section 2,
    /// "Pre-existing finding"), which is why `adjustedBlue(_:)` exists.
    public static let shippedBlue = AccentSwatch(
        accent: 0x3D7EFF, highlight: 0x6BA3FF, gradientStart: 0x6BA3FF, gradientEnd: 0x2563EB
    )

    /// The blue with the palette's own rule applied (`palette.csv`, "Bleu (shipped),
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

/// The accent that is drawn: a colour of the palette, and for blue, whether it is the
/// adjusted one. What `AccentSettings.effective` answers and what the `Color` cache is
/// keyed on.
///
/// WHY a separate type and not a seventh palette case: the adjusted blue is not a colour
/// a subscriber picks. It is another value of the same blue, chosen by a switch that also
/// applies to users without Pro.
public struct AccentChoice: Equatable, Hashable, Sendable {
    public let palette: AccentPalette
    /// True only on `.blue`: the initializer drops it on any other colour.
    public let usesAdjustedBlue: Bool

    public init(palette: AccentPalette, usesAdjustedBlue: Bool = false) {
        self.palette = palette
        self.usesAdjustedBlue = usesAdjustedBlue && palette == .blue
    }

    /// Today's blue, as shipped: what every install draws with both switches off.
    public static let shippedBlue = AccentChoice(palette: .blue)

    /// The four tokens of this choice in `appearance`.
    public func swatch(_ appearance: AccentAppearance) -> AccentSwatch {
        usesAdjustedBlue ? AccentPalette.adjustedBlue(appearance) : palette.swatch(appearance)
    }

    /// The four tokens the Live Activity and the Dynamic Island draw with (#1235).
    ///
    /// - **Dark values, always**: both sit on a dark surface whatever the phone's mode (the
    ///   island is black, the Lock Screen banner is filled with #0A1628), and the dark
    ///   values are the ones checked for contrast on dark backgrounds.
    /// - **Never the adjusted blue**: on blue, the shipped values, as the logo
    ///   (`Color.dictusLogoGradientStart`). With the Pro palette off or on blue, the
    ///   activity draws what it always has.
    public var liveActivitySwatch: AccentSwatch {
        palette.swatch(.dark)
    }
}
