// DictusCore/Sources/DictusCore/Design/AccentSettings.swift
// The accent colour's App Group key and the rule that decides which colour is drawn
// (#1186, #1248).
import Foundation

/// Which accent colour Dictus draws, and the stored value that decides it.
///
/// A Dictus Pro subscriber's colour (`Keys.palette`) replaces the blue, on every build:
/// Debug, TestFlight and the App Store. The « Couleurs d'accent Pro » Experiments switch
/// that gated it in test builds (#1186) was removed when Pierre validated the palette
/// (2026-12-18); its key (`dictus.accent.proPaletteEnabled`) is cleared at the app's launch
/// (`SharedKeys.clearRetiredKeys`).
///
/// The adjusted blue switch of #1186 was removed by #1248: Dictus blue is one value in
/// light and dark mode. Its key (`dictus.accent.adjustedBlueEnabled`) may still hold a
/// value on a test install; nothing reads it.
///
/// WHY the key lives here and not in `SharedKeys`: the colour is one feature with one
/// owner type, and every reader goes through it. The key is still an App Group key, read
/// by the app, the keyboard and the Share extension.
public struct AccentSettings {

    /// The App Group keys. Their values are what a test writes with
    /// `xcrun simctl spawn <udid> defaults write group.solutions.pivi.dictus <key> …`.
    public enum Keys {
        /// String, an `AccentPalette` raw value (`blue`, `rose`, `peach`, `honey`, `mint`,
        /// `lagoon`, `lavender`, `slate`). The colour a subscriber picked. Kept when Pro
        /// lapses, so the colour comes back with Pro. Absent: blue. Older values (the #1186
        /// palette, the removed `custom`) read as `AccentPalette.init(storedValue:)` says.
        ///
        /// The removed custom colour's key (`dictus.accent.customColor`, #1235) may still
        /// hold a value on a test install; nothing reads it.
        public static let palette = "dictus.accent.palette"
    }

    private let store: UserDefaults

    /// - Parameter store: the App Group in every target, a scratch suite in tests.
    public init(store: UserDefaults = AppGroup.defaults) {
        self.store = store
    }

    // MARK: - Stored values
    //
    // `nonmutating set`: the struct holds only a reference to the store, so a write does
    // not change the struct and works on a `let`.

    /// The colour the subscriber picked, whatever the entitlement says. What is drawn is
    /// `effective`.
    public var palette: AccentPalette {
        get { Self.storedPalette(in: store) }
        nonmutating set { store.set(newValue.rawValue, forKey: Keys.palette) }
    }

    // MARK: - Rules

    /// The accent that is drawn, with the real entitlement
    /// (`ProStatusManager.isProActiveStatic`).
    public var effective: AccentChoice {
        Self.effective(store: store, isPro: ProStatusManager.isProActiveStatic)
    }

    /// The rule, with each input passed in so tests can drive it: the stored colour while
    /// Pro is active, otherwise blue. The stored choice is left as it is, so it comes back
    /// with Pro.
    ///
    /// `store` is an autoclosure, so without Pro the store is not read.
    public static func effective(
        store: @autoclosure () -> UserDefaults,
        isPro: Bool
    ) -> AccentChoice {
        guard isPro else { return .shippedBlue }
        return AccentChoice(palette: storedPalette(in: store()))
    }

    static func storedPalette(in store: UserDefaults) -> AccentPalette {
        store.string(forKey: Keys.palette).map(AccentPalette.init(storedValue:)) ?? .blue
    }
}
