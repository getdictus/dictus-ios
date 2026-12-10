#if os(iOS)
// DictusCore/Sources/DictusCore/Design/AccentTheme.swift
// The accent colour every token draws, as one observable value (#1186).
import Observation
import SwiftUI

/// The four accent colours of `DictusColors.swift` (`dictusAccent`, `dictusAccentHighlight`,
/// `dictusGradientStart`, `dictusGradientEnd`) as SwiftUI colours, for one `AccentChoice`.
public struct AccentColors {
    public let accent: Color
    public let highlight: Color
    public let gradientStart: Color
    public let gradientEnd: Color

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
    }

    private static func color(light: UInt, dark: UInt) -> Color {
        light == dark ? Color(hex: light) : Color(light: Color(hex: light), dark: Color(hex: dark))
    }
}

/// The accent the running process draws, read from the App Group through
/// `AccentSettings` (its two switches, the stored colour, Pro, the build).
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
/// Who reloads: nobody yet. The keyboard rereads at each appearance and on a Darwin ping
/// in PR 3 of the study; the app's Appearance page calls it after a choice in PR 4. Until
/// then a process draws the accent it read at launch, as it drew the fixed blue.
@Observable
public final class AccentTheme {

    /// The process's theme. Its first read happens on the first token drawn.
    public static let shared = AccentTheme(read: { AccentSettings.forThisProcess().effective })

    /// The choice drawn now.
    public private(set) var choice: AccentChoice

    /// The colours of `choice`. The tokens read this, so this is what views observe.
    public private(set) var colors: AccentColors

    /// One `AccentColors` per choice already drawn by this process: a choice seen once is
    /// not rebuilt when it comes back (seven choices at most, four colours each).
    @ObservationIgnored private var cache: [AccentChoice: AccentColors] = [:]

    @ObservationIgnored private let read: () -> AccentChoice

    /// - Parameter read: where the choice comes from. The App Group in the app and its
    ///   extensions; a closure a test drives.
    init(read: @escaping () -> AccentChoice) {
        self.read = read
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
        let next = read()
        guard next != choice else { return false }
        let nextColors = cache[next] ?? AccentColors(next)
        cache[next] = nextColors
        choice = next
        colors = nextColors
        return true
    }
}
#endif
