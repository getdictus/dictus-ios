// DictusCore/Sources/DictusCore/Design/AccentDerivation.swift
// One rule that turns a hue into a pastel accent, the same in light and dark mode, with
// readable text on it and a readable text tone in each mode (#1235, #1248).
import Foundation

/// Derives an `AccentSwatch` from a pastel's hue, so that every text on the accent and every
/// accent used as text reads at 4.5:1 or more (WCAG 2.x).
///
/// **The contrast rule (#1248).** One pastel per hue, identical in light and dark mode. A
/// pastel is for fills only: the mic pill, the icon, tiles, filled buttons, selected
/// states. Text and glyphs on it are navy `#0A1628` (`AccentSwatch.onSurface`). The pastel
/// is never thin text on a light background, where it does not read (honey on white is
/// about 1.9:1). So the **text** tokens (`accent`, `highlight`, the text gradients) are:
///
/// - **dark mode**: the pastel itself, which the rule makes readable on every dark
///   background;
/// - **light mode**: navy, a neutral ink rather than a darkened shade of the hue.
///
/// The pastel:
///
/// 1. Work in OKLCH, where lightness is perceptual: one step looks the same in every hue.
///    Keep the hue. Cap the chroma, so no colour is louder than the set.
/// 2. Start at lightness `surfaceStart` and lighten in `step`s until navy reads on the
///    pastel and on both ends of its gradient, and the pastel reads on the dark
///    backgrounds (it is the dark-mode text tone).
/// 3. A colour outside sRGB is brought back by lowering its chroma, never its hue.
///
/// The loop stops only on a pass, and the tests check every pastel (`AccentPaletteTests`).
public enum AccentDerivation {

    /// Text and glyphs on a pastel surface, and the light-mode text tone: the brand background.
    public static let navy: UInt = 0x0A1628
    /// The lighter companion of navy, the top of light-mode text gradients.
    public static let navyHighlight: UInt = 0x2B3A55

    /// WCAG 2.x, normal text.
    public static let minimumContrast = 4.5

    /// What light-mode text sits on: grouped background, cards, keyboard backdrop.
    public static let lightBackgrounds: [UInt] = [0xF2F2F7, 0xFFFFFF, 0xDDDFE3]
    /// What dark-mode text sits on: brand background, surface, system grouped, keyboard.
    public static let darkBackgrounds: [UInt] = [0x0A1628, 0x161C2C, 0x1C1C1E, 0x171717]

    static let surfaceStart = 0.80
    static let surfaceChromaCap = 0.11
    /// Surface gradient: lighter end above the surface, darker end below.
    static let surfaceLighter = 0.05
    static let surfaceDarker = 0.08
    static let step = 0.005
    static let maxLightness = 0.97

    /// The swatch of a pastel: hue in degrees, chroma before the cap.
    public static func swatch(hue: Double, chroma: Double, _ appearance: AccentAppearance) -> AccentSwatch {
        let c = min(chroma, surfaceChromaCap)
        let l = pastelLightness(c, hue)
        let surface = rgb(l, c, hue)
        let surfaceStartRGB = rgb(min(l + surfaceLighter, maxLightness), c, hue)
        let surfaceEndRGB = rgb(l - surfaceDarker, c, hue)
        switch appearance {
        case .dark:
            return AccentSwatch(
                accent: surface, highlight: surfaceStartRGB,
                gradientStart: surfaceStartRGB, gradientEnd: surfaceEndRGB,
                surface: surface, surfaceGradientStart: surfaceStartRGB,
                surfaceGradientEnd: surfaceEndRGB, onSurface: navy
            )
        case .light:
            return AccentSwatch(
                accent: navy, highlight: navyHighlight,
                gradientStart: navyHighlight, gradientEnd: navy,
                surface: surface, surfaceGradientStart: surfaceStartRGB,
                surfaceGradientEnd: surfaceEndRGB, onSurface: navy
            )
        }
    }

    static func pastelLightness(_ c: Double, _ hue: Double) -> Double {
        var l = surfaceStart
        while l < maxLightness, !pastelPasses(l, c, hue) { l += step }
        return min(l, maxLightness)
    }

    static func pastelPasses(_ l: Double, _ c: Double, _ h: Double) -> Bool {
        let surface = rgb(l, c, h)
        let ends = [rgb(min(l + surfaceLighter, maxLightness), c, h), rgb(l - surfaceDarker, c, h)]
        guard ([surface] + ends).allSatisfy({ contrast(navy, $0) >= minimumContrast }) else { return false }
        return darkBackgrounds.allSatisfy { contrast(surface, $0) >= minimumContrast }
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
