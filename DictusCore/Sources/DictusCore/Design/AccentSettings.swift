// DictusCore/Sources/DictusCore/Design/AccentSettings.swift
// The accent colour's App Group keys, its two test switches, and the rule that decides
// which colour is drawn (#1186).
import Foundation

/// Which accent colour Dictus draws, and the stored values that decide it.
///
/// Two switches, both off by default, both test builds only:
///
/// - **Pro palette** (`Keys.proPaletteSwitch`): a Dictus Pro subscriber's colour
///   (`Keys.palette`) replaces the blue.
/// - **Adjusted blue** (`Keys.adjustedBlueSwitch`): the blue is drawn with the values that
///   pass the contrast checks (`AccentPalette.adjustedBlue(_:)`), for everyone, Pro or not.
///   Pierre compares it on TestFlight before deciding (2026-12-08).
///
/// WHY test builds (Debug and TestFlight) and not Debug only, as « Clavier iPad » (#1178)
/// and « Disposition iPhone Duo » (#1161) are: the point of both switches is to be seen on
/// Pierre's phone in a TestFlight build. The split used is the one the project already has
/// for that question, `BuildChannel` (#861): `.testBuild` is Debug or TestFlight,
/// `.appStore` is the App Store, and every doubt reads `.appStore`.
///
/// WHY the keys live here and not in `SharedKeys`: the colour is one feature with one
/// owner type, and every reader goes through it. The keys are still App Group keys, read
/// by the app, the keyboard and the Share extension.
///
/// WHY a missing key reads as off: as in `KeyboardFeatureSettings`, registration lives in
/// one process's memory; "absent means default" needs nobody to remember anything.
public struct AccentSettings {

    /// The App Group keys. Their values are what a test writes with
    /// `xcrun simctl spawn <udid> defaults write group.solutions.pivi.dictus <key> …`.
    public enum Keys {
        /// String, an `AccentPalette` raw value (`blue`, `lavender`, `rose`, `peach`,
        /// `honey`, `mint`, `lagoon`, `custom`). The colour a subscriber picked. Kept when Pro
        /// lapses, so the colour comes back with Pro. Absent: blue. A value of the first
        /// palette (`violet`, `orchid`, `teal`, `gold`, `graphite`, #1186) reads as its
        /// pastel (`AccentPalette.init(storedValue:)`); anything else unknown, as blue.
        public static let palette = "dictus.accent.palette"
        /// Int, a 24-bit RGB value (`0xF5B8D0`): the colour picked for `custom`. Kept when
        /// another colour is chosen, so « Personnalisée » shows it again.
        public static let customColor = "dictus.accent.customColor"
        /// Bool, default false: the Pro palette switch. Test builds only.
        public static let proPaletteSwitch = "dictus.accent.proPaletteEnabled"
        /// Bool, default false: the adjusted blue switch. Test builds only.
        public static let adjustedBlueSwitch = "dictus.accent.adjustedBlueEnabled"
    }

    /// The value of each switch on an install that never touched it.
    public enum Defaults {
        public static let proPaletteSwitch = false
        public static let adjustedBlueSwitch = false
    }

    private let store: UserDefaults
    private let channel: BuildChannel

    /// - Parameters:
    ///   - store: the App Group in every target, a scratch suite in tests.
    ///   - channel: whether this is a test build. In the app, `BuildChannel.current`; in an
    ///     extension, `channelOfThisProcess` explains why that is not enough.
    public init(store: UserDefaults = AppGroup.defaults, channel: BuildChannel) {
        self.store = store
        self.channel = channel
    }

    /// The settings as the running process reads them: the app, the keyboard or the Share
    /// extension, told apart by the bundle (`channelOfThisProcess`).
    public static func forThisProcess(store: UserDefaults = AppGroup.defaults) -> AccentSettings {
        AccentSettings(store: store, channel: channelOfThisProcess(store: store))
    }

    // MARK: - Stored values
    //
    // `nonmutating set`: the struct holds only a reference to the store, so a write does
    // not change the struct and works on a `let`.

    /// The colour the subscriber picked, whatever the switches say. What is drawn is
    /// `effective`.
    public var palette: AccentPalette {
        get { Self.storedPalette(in: store) }
        nonmutating set { store.set(newValue.rawValue, forKey: Keys.palette) }
    }

    /// The colour picked for « Personnalisée », whatever is selected. Nil until a pick.
    public var customColor: UInt? {
        get { Self.storedCustomColor(in: store) }
        nonmutating set {
            if let newValue {
                store.set(Int(newValue & 0xFFFFFF), forKey: Keys.customColor)
            } else {
                store.removeObject(forKey: Keys.customColor)
            }
        }
    }

    /// The Pro palette switch, the stored value only.
    public var proPaletteSwitch: Bool {
        get { store.object(forKey: Keys.proPaletteSwitch) as? Bool ?? Defaults.proPaletteSwitch }
        nonmutating set { store.set(newValue, forKey: Keys.proPaletteSwitch) }
    }

    /// The adjusted blue switch, the stored value only.
    public var adjustedBlueSwitch: Bool {
        get { store.object(forKey: Keys.adjustedBlueSwitch) as? Bool ?? Defaults.adjustedBlueSwitch }
        nonmutating set { store.set(newValue, forKey: Keys.adjustedBlueSwitch) }
    }

    // MARK: - Rules

    /// Whether the two switches act in this build, and so whether a settings screen shows
    /// them: test builds only (`ExperimentsMenu`, #1203).
    public var areSwitchesAvailable: Bool { Self.areSwitchesAvailable(on: channel) }

    public static func areSwitchesAvailable(on channel: BuildChannel) -> Bool {
        ExperimentsMenu.isVisible(on: channel)
    }

    /// The accent that is drawn, with the real entitlement
    /// (`ProStatusManager.isProActiveStatic`).
    public var effective: AccentChoice {
        Self.effective(store: store, channel: channel, isPro: ProStatusManager.isProActiveStatic)
    }

    /// The rule, with each input passed in so tests can drive it:
    ///
    /// - **App Store**: the shipped blue, whatever is stored. Neither the store nor the
    ///   entitlement is read: the switches have no screen there, so the build behaves as if
    ///   nobody had touched them.
    /// - **Colour**: the stored one only while the Pro palette switch is on and Pro is
    ///   active; otherwise blue. The stored choice is left as it is, so it comes back with
    ///   Pro. The entitlement is read only when the switch is on.
    /// - **Adjusted blue**: only while its switch is on, and only on blue. It applies
    ///   whether or not the user has Pro: a non-Pro user, or a subscriber who kept blue,
    ///   both draw it.
    ///
    /// `store` and `isPro` are autoclosures, so the App Store case touches neither.
    public static func effective(
        store: @autoclosure () -> UserDefaults,
        channel: BuildChannel,
        isPro: @autoclosure () -> Bool
    ) -> AccentChoice {
        guard areSwitchesAvailable(on: channel) else { return .shippedBlue }
        let defaults = store()
        let proSwitch = defaults.object(forKey: Keys.proPaletteSwitch) as? Bool ?? Defaults.proPaletteSwitch
        let adjustedSwitch = defaults.object(forKey: Keys.adjustedBlueSwitch) as? Bool ?? Defaults.adjustedBlueSwitch
        guard proSwitch && isPro() else { return AccentChoice(palette: .blue, usesAdjustedBlue: adjustedSwitch) }
        let palette = storedPalette(in: defaults)
        return AccentChoice(palette: palette, usesAdjustedBlue: adjustedSwitch,
                            customColor: palette == .custom ? storedCustomColor(in: defaults) : nil)
    }

    static func storedPalette(in store: UserDefaults) -> AccentPalette {
        store.string(forKey: Keys.palette).map(AccentPalette.init(storedValue:)) ?? .blue
    }

    /// The stored pick. Anything but an integer in 0…0xFFFFFF reads as no pick.
    static func storedCustomColor(in store: UserDefaults) -> UInt? {
        guard let value = store.object(forKey: Keys.customColor) as? Int, (0...0xFFFFFF).contains(value) else {
            return nil
        }
        return UInt(value)
    }

    // MARK: - Which build this process is

    /// The channel the running process acts on.
    ///
    /// - **The app**: `BuildChannel.current`, its own receipt, the documented reading.
    /// - **An extension** (keyboard, Share): its receipt URL is not documented, so it could
    ///   read the App Store from a TestFlight install (`AppDistribution`, #948). A Debug
    ///   extension is a test build by construction; a Release one acts on what the app
    ///   recorded (`AppDistribution.recordedChannel`), the App Store when the app recorded
    ///   nothing.
    public static func channelOfThisProcess(store: @autoclosure () -> UserDefaults = AppGroup.defaults) -> BuildChannel {
        channel(isExtension: Bundle.main.bundleURL.pathExtension == "appex",
                configuration: .current,
                appChannel: BuildChannel.current,
                recorded: AppDistribution.recordedChannel(in: store()))
    }

    /// The rule behind `channelOfThisProcess`, with its inputs passed in.
    static func channel(
        isExtension: Bool,
        configuration: BuildConfiguration,
        appChannel: @autoclosure () -> BuildChannel,
        recorded: @autoclosure () -> BuildChannel
    ) -> BuildChannel {
        guard isExtension else { return appChannel() }
        return configuration == .debug ? .testBuild : recorded()
    }
}
