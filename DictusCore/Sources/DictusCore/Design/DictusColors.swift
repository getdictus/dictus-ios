#if os(iOS)
// DictusCore/Sources/DictusCore/Design/DictusColors.swift
// Brand color system with hex initializer and light/dark mode support.
import SwiftUI

/// Brand color palette for Dictus.
///
/// WHY Color(hex:) instead of Asset Catalog:
/// The project has no .xcassets directory yet for DictusApp. Using hex initializers
/// provides exact brand colors from the brand kit without needing asset catalog setup.
/// Colors adapt to light/dark mode via the colorScheme-aware static properties.
///
/// WHY static computed properties returning adaptive colors:
/// SwiftUI re-evaluates computed properties when colorScheme changes, so the colors
/// automatically adapt to light/dark mode without manual observation.
public extension Color {
    // MARK: - Accent (follows the Pro palette, #1186)
    //
    // WHY `static var` and not `static let`: a `let` is computed once per process, so a
    // colour chosen later would never reach a screen. Each read goes to
    // `AccentTheme.shared.colors`, an `@Observable` value: a view that draws a token
    // redraws when the theme changes. With the Pro palette switch off, or on the App Store,
    // the theme is the shipped blue, built as the same `Color(hex:)` values as before.
    //
    // The icon tile and the bitmaps are the brand, not the accent: they use the
    // `dictusBrand…` constants below and stay blue whatever is chosen. The logo follows a
    // Pro colour (`dictusLogoGradient…`, #1235).

    /// Primary accent, text and thin lines: shipped blue #3D7EFF unless a Pro colour is on.
    static var dictusAccent: Color { AccentTheme.shared.colors.accent }

    /// Lighter companion of the accent: shipped #6BA3FF.
    static var dictusAccentHighlight: Color { AccentTheme.shared.colors.highlight }

    // MARK: - Accent as a fill (#1235)
    //
    // WHY a second tone: a pastel accent is a soft fill with navy on it, and too pale to be
    // read as text on a light background (#1248's contrast rule, `AccentDerivation`). So in
    // light mode `dictusAccent` is navy for text and thin lines, and these tokens are the
    // pastel, for what the accent fills: the mic pill, tiles, selected states, buttons.
    // Whatever sits on them is drawn in `dictusOnAccent`. On blue all of them are the
    // shipped values and the ink is white, so a call site moved to them draws what it drew.

    /// The accent as a fill: shipped #3D7EFF, a pastel on a Pro colour.
    static var dictusAccentSurface: Color { AccentTheme.shared.colors.surface }

    /// Top of a filled accent gradient: shipped #6BA3FF.
    static var dictusAccentSurfaceGradientStart: Color { AccentTheme.shared.colors.surfaceGradientStart }

    /// Bottom of a filled accent gradient, the Smart Mode mic face: shipped #2563EB.
    static var dictusAccentSurfaceGradientEnd: Color { AccentTheme.shared.colors.surfaceGradientEnd }

    /// Text and glyphs on the accent's fills: white on blue, navy #0A1628 on a pastel.
    /// Charcoal: white on its light-mode fill, navy on its dark-mode light gray.
    static var dictusOnAccent: Color { AccentTheme.shared.colors.onSurface }

    // MARK: - Brand Colors (fixed, non-adaptive)

    /// The brand blue (#3D7EFF), for what draws the brand rather than the accent: the
    /// icon tile's rim. Never follows the palette.
    static let dictusBrandAccent = Color(hex: 0x3D7EFF)

    /// The brand logo's centre bar, top (#6BA3FF): the icon tile's logo, and the logo's
    /// colour on blue. Never follows the palette.
    static let dictusBrandGradientStart = Color(hex: 0x6BA3FF)

    /// The brand logo's centre bar, bottom (#2563EB). Never follows the palette.
    static let dictusBrandGradientEnd = Color(hex: 0x2563EB)

    // MARK: - Logo (follows a Pro colour, #1235)
    //
    // WHY blue reads the brand constants and not the accent tokens: on blue, the logo has
    // to stay what it has always been, whatever the accent tokens become. Any other colour
    // is a subscriber's pick, and the logo takes its text tones: the pastel in dark mode,
    // navy in light mode, where a pastel bar would not read on the light background.

    /// The logo's centre bar, top: the brand #6BA3FF on blue, the Pro colour's
    /// `gradientStart` otherwise.
    static var dictusLogoGradientStart: Color {
        let theme = AccentTheme.shared
        return theme.choice.palette == .blue ? .dictusBrandGradientStart : theme.colors.gradientStart
    }

    /// The logo's centre bar, bottom: the brand #2563EB on blue, the Pro colour's
    /// `gradientEnd` otherwise.
    static var dictusLogoGradientEnd: Color {
        let theme = AccentTheme.shared
        return theme.choice.palette == .blue ? .dictusBrandGradientEnd : theme.colors.gradientEnd
    }

    /// Recording state red (#EF4444)
    static let dictusRecording = Color(hex: 0xEF4444)

    /// Success state green (#22C55E)
    static let dictusSuccess = Color(hex: 0x22C55E)

    // MARK: - Adaptive Colors (light/dark mode)

    /// Background color: #0A1628 dark / system background light
    static var dictusBackground: Color {
        Color(light: Color(hex: 0xF2F2F7), dark: Color(hex: 0x0A1628))
    }

    /// Surface color for cards: #161C2C dark / secondary system background light
    static var dictusSurface: Color {
        Color(light: Color(hex: 0xFFFFFF), dark: Color(hex: 0x161C2C))
    }

    // MARK: - Swipe-back screen (#1185)
    //
    // The screen a cold start from the keyboard shows while the user goes back to the app
    // they were typing in. Dark is the navy gradient it has always had (the icon's
    // background); light is the system grouped background, so it follows the phone's mode.

    /// Top of the swipe-back screen's background: #0D2040 dark / white light.
    static var dictusSwipeBackGradientStart: Color {
        Color(light: Color(hex: 0xFFFFFF), dark: Color(hex: 0x0D2040))
    }

    /// Bottom of the swipe-back screen's background: #071020 dark / #F2F2F7 light.
    static var dictusSwipeBackGradientEnd: Color {
        Color(light: Color(hex: 0xF2F2F7), dark: Color(hex: 0x071020))
    }

    /// Text and line drawings on the swipe-back screen (title, outline, hand, status
    /// items): white dark / the brand navy #0A1628 light. Weaker strokes take it with an
    /// opacity at the call site.
    static var dictusSwipeBackForeground: Color {
        Color(light: Color(hex: 0x0A1628), dark: Color.white)
    }

    /// The drawn device's camera (Dynamic Island, hole, bezel dot): white at 25 % dark, as
    /// the drawing always had it, and the brand navy light, where a camera reads as black.
    static var dictusSwipeBackCamera: Color {
        Color(light: Color(hex: 0x0A1628), dark: Color.white.opacity(0.25))
    }

    // MARK: - Keyboard pill controls

    /// Icon tint for a secondary pill control in the keyboard area: the panel
    /// toggle and gear in `ToolbarView`, the cancel button in `RecordingOverlay`.
    ///
    /// WHY it is shared (#241): those pills sit in the same 52pt bar and swap
    /// places as the keyboard changes state, so a control that is black in one
    /// bar and grey in the next reads as two different systems. One token keeps
    /// them from drifting apart the next time either file is edited.
    ///
    /// WHY 50% rather than full strength: the glass pill is the affordance; the
    /// glyph only labels it. Full-strength icons compete with the mic and the
    /// validate button, which are the primary actions in their respective bars.
    static var dictusPillIconSecondary: Color {
        Color(
            light: Color(white: 0.15).opacity(0.5),
            dark: Color.white.opacity(0.5)
        )
    }

    // MARK: - Gradient Colors (for BrandWaveform, the gradient mics)

    /// Gradient start: shipped #6BA3FF. Follows the palette, like `dictusAccent`.
    static var dictusGradientStart: Color { AccentTheme.shared.colors.gradientStart }

    /// Gradient end: shipped #2563EB. Follows the palette, like `dictusAccent`.
    static var dictusGradientEnd: Color { AccentTheme.shared.colors.gradientEnd }

    // MARK: - Hex Initializer

    /// Create a Color from a hex integer value (e.g., 0x3D7EFF).
    ///
    /// WHY UInt rather than String:
    /// Compile-time validation -- a typo in a hex literal causes a build error.
    /// String parsing would silently fail at runtime.
    init(hex: UInt, opacity: Double = 1.0) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: opacity
        )
    }

    /// Create an adaptive Color that switches between light and dark variants.
    ///
    /// WHY UIColor bridge:
    /// SwiftUI's Color doesn't have a built-in light/dark initializer on iOS 16.
    /// UIColor.init(dynamicProvider:) handles trait collection changes automatically,
    /// then we wrap it back in SwiftUI Color.
    init(light: Color, dark: Color) {
        #if canImport(UIKit)
        self.init(uiColor: UIColor { traitCollection in
            traitCollection.userInterfaceStyle == .dark
                ? UIColor(dark)
                : UIColor(light)
        })
        #else
        self = dark
        #endif
    }
}
#endif
