// DictusCore/Sources/DictusCore/Design/AccentDerivation.swift
// One rule that turns a hue into a pastel accent, the same in light and dark mode, with its
// ink, its dark family, and a text tone that reads in each mode (#1235, #1248).
import Foundation

/// Derives an `AccentSwatch` from a pastel's hue (or from slate's fixed values), so that
/// every text on the colour and every colour used as text reads at 4.5:1 or more (WCAG 2.x).
///
/// **Rule v2 (#1248).** One value per colour, identical in light and dark mode:
///
/// 1. **The fill.** In OKLCH, where lightness is perceptual: keep the hue, cap the chroma so
///    no colour is louder than the set, and lighten from `surfaceStart` in `step`s until the
///    ink reads on the pastel and on both ends of its gradient, and the pastel reads on the
///    dark backgrounds. A colour outside sRGB is brought back by lowering its chroma, never
///    its hue.
/// 2. **The ink** (`onSurface`) is the hue's very dark tone, OKLCH L `inkLightness`: lavender
///    `#1C122C` on `#C7AFF5`. Not navy, and not a darkened shade of the pastel standing in
///    for it: it only ever sits on the pastel, or replaces text the pastel cannot be.
/// 3. **The dark family** is the same hue, very dark: background, cards and the deep
///    gradient that replace the brand navy in dark mode.
/// 4. **The text tone** (`accent`, `highlight`, the text gradients) is the first of fill,
///    ink, label colour that reads on every background of the mode (`textTone`). For a
///    pastel: the pastel in dark mode, the ink in light mode. For slate: white (its ink) in
///    dark mode, black in light mode.
///
/// The loop stops only on a pass, and the tests check every colour (`AccentPaletteTests`).
public enum AccentDerivation {

    /// A colour's fill family, ink and dark family, the same in both modes. `swatch(fill:)`
    /// adds the text tone of each mode.
    public struct Fill: Equatable, Sendable {
        public let surface: UInt
        public let gradientStart: UInt
        public let gradientEnd: UInt
        public let ink: UInt
        public let darkBackground: UInt
        public let darkCard: UInt
        public let deepGradientStart: UInt
        public let deepGradientEnd: UInt
    }

    /// The brand background. No longer an ink of the palette (#1248 rule v2); kept as the
    /// value the swipe-back screen and the onboarding draw.
    public static let navy: UInt = 0x0A1628

    /// WCAG 2.x, normal text.
    public static let minimumContrast = 4.5
    /// WCAG 2.x, a filled control against what is around it.
    public static let minimumFillContrast = 3.0

    /// What light-mode text sits on: grouped background, cards, keyboard backdrop.
    public static let lightBackgrounds: [UInt] = [0xF2F2F7, 0xFFFFFF, 0xDDDFE3]
    /// What dark-mode text sits on whatever the colour: system grouped, the keyboard, and the
    /// brand navy that the onboarding keeps. A colour adds its own family (`darkBackgrounds(of:)`).
    public static let systemDarkBackgrounds: [UInt] = [0x0A1628, 0x161C2C, 0x1C1C1E, 0x171717]
    /// The label colour of each mode, the text tone's last resort.
    public static let lightLabel: UInt = 0x000000
    public static let darkLabel: UInt = 0xFFFFFF

    static let surfaceStart = 0.80
    static let surfaceChromaCap = 0.11
    /// Surface gradient: lighter end above the surface, darker end below.
    static let surfaceLighter = 0.05
    static let surfaceDarker = 0.08
    static let step = 0.005
    static let maxLightness = 0.97

    /// The ink and the dark family, OKLCH lightness and chroma at the colour's hue (#1248).
    static let inkLightness = 0.21, inkChroma = 0.05
    static let backgroundLightness = 0.17, backgroundChroma = 0.035
    static let cardLightness = 0.225, cardChroma = 0.04
    static let deepStartLightness = 0.27, deepEndLightness = 0.19, deepChroma = 0.04

    /// Every dark background a colour's dark-mode text may sit on.
    public static func darkBackgrounds(of fill: Fill) -> [UInt] {
        [fill.darkBackground, fill.darkCard] + systemDarkBackgrounds
    }

    /// The swatch of a pastel: hue in degrees, chroma before the cap.
    public static func swatch(hue: Double, chroma: Double, _ appearance: AccentAppearance) -> AccentSwatch {
        swatch(fill: fill(hue: hue, chroma: chroma), appearance)
    }

    /// The fill family, ink and dark family of a pastel.
    public static func fill(hue: Double, chroma: Double) -> Fill {
        let c = min(chroma, surfaceChromaCap)
        let family = darkFamily(hue)
        let l = pastelLightness(c, hue, family)
        return Fill(
            surface: rgb(l, c, hue),
            gradientStart: rgb(min(l + surfaceLighter, maxLightness), c, hue),
            gradientEnd: rgb(l - surfaceDarker, c, hue),
            ink: family.ink,
            darkBackground: family.background, darkCard: family.card,
            deepGradientStart: family.deepStart, deepGradientEnd: family.deepEnd
        )
    }

    /// A colour's tokens in `appearance`: its fills and dark family as they are, and the
    /// text tone of the mode.
    public static func swatch(fill: Fill, _ appearance: AccentAppearance) -> AccentSwatch {
        let (accent, highlight, start, end) = textTone(fill, appearance)
        return AccentSwatch(
            accent: accent, highlight: highlight, gradientStart: start, gradientEnd: end,
            surface: fill.surface, surfaceGradientStart: fill.gradientStart,
            surfaceGradientEnd: fill.gradientEnd, onSurface: fill.ink,
            darkBackground: fill.darkBackground, darkCard: fill.darkCard,
            deepGradientStart: fill.deepGradientStart, deepGradientEnd: fill.deepGradientEnd
        )
    }

    /// The text family of a colour in `appearance`: the fill and its gradient when both
    /// read as text on every background of the mode, else the ink, else the label colour.
    static func textTone(_ fill: Fill, _ appearance: AccentAppearance) -> (UInt, UInt, UInt, UInt) { // swiftlint:disable:this large_tuple
        let backgrounds = appearance == .light ? lightBackgrounds : darkBackgrounds(of: fill)
        func reads(_ value: UInt) -> Bool { backgrounds.allSatisfy { contrast(value, $0) >= minimumContrast } }
        if reads(fill.surface), reads(fill.gradientStart) {
            return (fill.surface, fill.gradientStart, fill.gradientStart, fill.gradientEnd)
        }
        let flat = reads(fill.ink) ? fill.ink : (appearance == .light ? lightLabel : darkLabel)
        return (flat, flat, flat, flat)
    }

    /// A hue's ink and dark family.
    struct Family {
        let ink: UInt
        let background: UInt
        let card: UInt
        let deepStart: UInt
        let deepEnd: UInt
    }

    static func darkFamily(_ hue: Double) -> Family {
        Family(ink: rgb(inkLightness, inkChroma, hue),
               background: rgb(backgroundLightness, backgroundChroma, hue),
               card: rgb(cardLightness, cardChroma, hue),
               deepStart: rgb(deepStartLightness, deepChroma, hue),
               deepEnd: rgb(deepEndLightness, deepChroma, hue))
    }

    static func pastelLightness(_ c: Double, _ hue: Double, _ family: Family) -> Double {
        var l = surfaceStart
        while l < maxLightness, !pastelPasses(l, c, hue, family.ink, [family.background, family.card]) { l += step }
        return min(l, maxLightness)
    }

    static func pastelPasses(_ l: Double, _ c: Double, _ h: Double, _ ink: UInt, _ ownDark: [UInt]) -> Bool {
        let surface = rgb(l, c, h)
        let ends = [rgb(min(l + surfaceLighter, maxLightness), c, h), rgb(l - surfaceDarker, c, h)]
        guard ([surface] + ends).allSatisfy({ contrast(ink, $0) >= minimumContrast }) else { return false }
        return (ownDark + systemDarkBackgrounds).allSatisfy { contrast(surface, $0) >= minimumContrast }
    }

    // MARK: - WCAG 2.x contrast

    /// The contrast ratio of two 24-bit sRGB colours, 1…21.
    public static func contrast(_ a: UInt, _ b: UInt) -> Double {
        let la = luminance(a), lb = luminance(b)
        return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
    }

    static func luminance(_ hex: UInt) -> Double {
        let (r, g, b) = OKLCH.linearRGB(hex)
        return 0.2126 * r + 0.7152 * g + 0.0722 * b
    }

    // MARK: - OKLCH to sRGB, chroma lowered until the colour fits

    static func rgb(_ l: Double, _ c: Double, _ h: Double) -> UInt {
        let lightness = min(max(l, 0), 1)
        if let fit = OKLCH.srgb(lightness, c, h) { return pack(fit) }
        var low = 0.0, high = c
        for _ in 0..<20 {
            let mid = (low + high) / 2
            if OKLCH.srgb(lightness, mid, h) != nil { low = mid } else { high = mid }
        }
        return pack(OKLCH.srgb(lightness, low, h) ?? SRGB(red: lightness, green: lightness, blue: lightness))
    }

    private static func pack(_ c: SRGB) -> UInt {
        func byte(_ v: Double) -> UInt { UInt((min(max(v, 0), 1) * 255).rounded()) }
        return byte(c.red) << 16 | byte(c.green) << 8 | byte(c.blue)
    }
}

/// Gamma-encoded sRGB, each channel 0…1.
struct SRGB: Equatable {
    let red: Double
    let green: Double
    let blue: Double
}

/// A colour in OKLCH, the polar form of Björn Ottosson's Oklab.
public struct OKLCH: Equatable, Sendable {
    public let lightness: Double
    public let chroma: Double
    /// Degrees, 0…360.
    public let hue: Double

    public init(lightness: Double, chroma: Double, hue: Double) {
        self.lightness = lightness
        self.chroma = chroma
        self.hue = hue
    }

    public init(rgb hex: UInt) {
        let (r, g, b) = Self.linearRGB(hex)
        let l = cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
        let m = cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
        let s = cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
        let labL = 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s
        let labA = 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s
        let labB = 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
        var hue = atan2(labB, labA) * 180 / .pi
        if hue < 0 { hue += 360 }
        self.init(lightness: labL, chroma: (labA * labA + labB * labB).squareRoot(), hue: hue)
    }

    /// Linear-light sRGB channels of a 24-bit colour.
    static func linearRGB(_ hex: UInt) -> (Double, Double, Double) { // swiftlint:disable:this large_tuple
        func linear(_ v: Double) -> Double { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        return (linear(Double((hex >> 16) & 0xFF) / 255),
                linear(Double((hex >> 8) & 0xFF) / 255),
                linear(Double(hex & 0xFF) / 255))
    }

    /// Gamma-encoded sRGB, or nil when the colour is outside the gamut.
    static func srgb(_ l: Double, _ c: Double, _ h: Double) -> SRGB? {
        let a = c * cos(h * .pi / 180), b = c * sin(h * .pi / 180)
        let l3 = pow(l + 0.3963377774 * a + 0.2158037573 * b, 3)
        let m3 = pow(l - 0.1055613458 * a - 0.0638541728 * b, 3)
        let s3 = pow(l - 0.0894841775 * a - 1.2914855480 * b, 3)
        let red = 4.0767416621 * l3 - 3.3077115913 * m3 + 0.2309699292 * s3
        let green = -1.2684380046 * l3 + 2.6097574011 * m3 - 0.3413193965 * s3
        let blue = -0.0041960863 * l3 - 0.7034186147 * m3 + 1.7076147010 * s3
        let epsilon = 0.0005
        guard [red, green, blue].allSatisfy({ $0 >= -epsilon && $0 <= 1 + epsilon }) else { return nil }
        func encode(_ v: Double) -> Double {
            let x = min(max(v, 0), 1)
            return x <= 0.0031308 ? 12.92 * x : 1.055 * pow(x, 1 / 2.4) - 0.055
        }
        return SRGB(red: encode(red), green: encode(green), blue: encode(blue))
    }
}
