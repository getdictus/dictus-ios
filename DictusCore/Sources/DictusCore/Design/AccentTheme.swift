#if os(iOS)
// DictusCore/Sources/DictusCore/Design/AccentTheme.swift
// The accent colour every token draws, as one observable value (#1186).
import Observation
import SwiftUI

/// The accent colours of `DictusColors.swift` (`dictusAccent`, `dictusAccentHighlight`,
/// `dictusGradientStart`, `dictusGradientEnd`, the surface family and `dictusOnAccent`) as
/// SwiftUI colours, for one `AccentChoice`.
public struct AccentColors {
    public let accent: Color
    public let highlight: Color
    public let gradientStart: Color
    public let gradientEnd: Color
    public let surface: Color
    public let surfaceGradientStart: Color
    public let surfaceGradientEnd: Color
    public let onSurface: Color
    /// The dark-mode family (#1248 rule v2): navy on blue, the colour's very dark tones
    /// otherwise. Dark mode only; light mode keeps the system backgrounds.
    public let darkBackground: Color
    public let darkCard: Color
    public let deepGradientStart: Color
    public let deepGradientEnd: Color

    /// The colours of `choice`, light and dark.
    ///
    /// WHY a plain `Color(hex:)` when both appearances share a value: the shipped blue is
    /// one value in both, and today's tokens are plain `Color(hex:)` constants. Building
    /// them the same way keeps the default pixel-identical to what shipped. Only a colour
    /// that differs between light and dark goes through the trait-aware
    /// `Color(light:dark:)`, which picks its value from the view's appearance when it draws.
    init(_ choice: AccentChoice) {
        let light = choice.swatch(.light)
        let dark = choice.swatch(.dark)
        accent = Self.color(light: light.accent, dark: dark.accent)
        highlight = Self.color(light: light.highlight, dark: dark.highlight)
        gradientStart = Self.color(light: light.gradientStart, dark: dark.gradientStart)
        gradientEnd = Self.color(light: light.gradientEnd, dark: dark.gradientEnd)
        surface = Self.color(light: light.surface, dark: dark.surface)
        surfaceGradientStart = Self.color(light: light.surfaceGradientStart, dark: dark.surfaceGradientStart)
        surfaceGradientEnd = Self.color(light: light.surfaceGradientEnd, dark: dark.surfaceGradientEnd)
        onSurface = Self.color(light: light.onSurface, dark: dark.onSurface)
        darkBackground = Color(hex: dark.darkBackground)
        darkCard = Color(hex: dark.darkCard)
        deepGradientStart = Color(hex: dark.deepGradientStart)
        deepGradientEnd = Color(hex: dark.deepGradientEnd)
    }

    /// WHY `Color.white` for white: the ink on blue replaces `.white` at every call site
    /// that draws on the accent, so on blue it has to be the very same colour.
    private static func color(light: UInt, dark: UInt) -> Color {
        if light == dark {
            return light == AccentSwatch.white ? .white : Color(hex: light)
        }
        return Color(light: Color(hex: light), dark: Color(hex: dark))
    }
}

/// The accent the running process draws, read from the App Group through
/// `AccentSettings` (its switch, the stored colour, Pro, the build).
///
/// WHY `@Observable` (iOS 17's Observation, the project's minimum): SwiftUI records every
/// observable property a `body` reads, whatever the path. `Color.dictusAccent` reads
/// `AccentTheme.shared.colors`, so every view that draws a token depends on it and redraws
/// when `reload()` changes it. None of the 230 call sites of the tokens has to change.
///
/// WHY a singleton: the tokens are `static` properties of `Color`, so they have no view or
/// environment to receive a value from. One instance per process, read once at the first
/// token drawn (in practice at launch) and again whenever a caller asks (`reload()`).
///
/// Who reloads: the app, after a choice, a switch or a change of Pro status; the keyboard
/// at each appearance and on the app's Darwin ping (`AccentRefresh`).
@Observable
public final class AccentTheme {

    /// The process's theme. Its first read happens on the first token drawn.
    public static let shared = AccentTheme(
        read: { AccentSettings.forThisProcess().effective },
        readSwitch: {
            let settings = AccentSettings.forThisProcess()
            return settings.areSwitchesAvailable && settings.proPaletteSwitch
        }
    )

    /// The choice drawn now.
    public private(set) var choice: AccentChoice

    /// Whether the brand blue is drawn: the screens that draw blue as it ships (gradient
    /// titles, the plain trial badge) and a Pro colour differently (#1248 rule v2) ask this.
    public var drawsBrandBlue: Bool { choice.palette == .blue }

    /// Whether « Couleurs d'accent Pro » is on in a test build, whatever colour is drawn.
    /// The one change #1248 makes to blue itself (the keyboard's return key in Dictus blue
    /// rather than the system blue) stays behind the switch, and blue with the switch on
    /// is the same `choice` as with it off, so it asks this.
    @ObservationIgnored public private(set) var isProPaletteSwitchOn: Bool

    /// The colours of `choice`. The tokens read this, so this is what views observe.
    public private(set) var colors: AccentColors

    /// One `AccentColors` per choice already drawn by this process: a choice seen once is
    /// not rebuilt when it comes back (eight choices at most, eight colours each).
    @ObservationIgnored private var cache: [AccentChoice: AccentColors] = [:]

    @ObservationIgnored private let read: () -> AccentChoice
    @ObservationIgnored private let readSwitch: () -> Bool

    /// A choice drawn in place of the stored one, while Settings › Appearance lets a user
    /// without Pro try a colour (#1235). Never written to the App Group, so the keyboard and
    /// the Live Activity never see it.
    @ObservationIgnored private var previewed: AccentChoice?

    /// - Parameter read: where the choice comes from. The App Group in the app and its
    ///   extensions; a closure a test drives.
    init(read: @escaping () -> AccentChoice, readSwitch: @escaping () -> Bool = { false }) {
        self.read = read
        self.readSwitch = readSwitch
        isProPaletteSwitchOn = readSwitch()
        let choice = read()
        let colors = AccentColors(choice)
        self.choice = choice
        self.colors = colors
        cache[choice] = colors
    }

    /// Reads the choice again and, if it changed, the colours every view draws.
    ///
    /// - Returns: whether the choice changed. An unchanged choice writes nothing, so no
    ///   view redraws.
    @discardableResult
    public func reload() -> Bool {
        isProPaletteSwitchOn = readSwitch()
        let next = previewed ?? read()
        guard next != choice else { return false }
        let nextColors = cache[next] ?? AccentColors(next)
        cache[next] = nextColors
        choice = next
        colors = nextColors
        return true
    }

    /// Draws `choice` in this process until `preview(nil)`, whatever is stored.
    ///
    /// - Returns: whether the drawn choice changed.
    @discardableResult
    public func preview(_ choice: AccentChoice?) -> Bool {
        previewed = choice
        return reload()
    }
}
#endif
