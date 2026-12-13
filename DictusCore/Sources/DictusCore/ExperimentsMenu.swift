// DictusCore/Sources/DictusCore/ExperimentsMenu.swift
// The Experiments menu and its switches: test builds only, read at their default in the App Store (#1203).
import Foundation

/// The one rule for the Experiments menu and every switch on it, in the app and the keyboard.
///
/// - **Debug and TestFlight builds** list the menu, and each switch acts on the value the
///   user stored.
/// - **The App Store build** never lists it (Pierre, 2026-12-09), and each switch is read at
///   its default, whatever is stored (Pierre, 2026-12-11). Without that, a 2.1.0 user who
///   turned a switch on, when the page was still in the App Store build, would keep the
///   feature with no switch left to turn it off.
///
/// WHY a forced read and not a reset: nothing is written. The stored value stays in the App
/// Group, so the same device back on a TestFlight build finds the user's choice again.
///
/// HOW THE BUILD IS TOLD APART: `AppDistribution`'s reading (#948). A Debug build is a test
/// build by compilation; otherwise the App Store receipt's file name decides, `sandboxReceipt`
/// in a TestFlight install, `receipt` in an App Store one. The app reads its own receipt
/// (`BuildChannel.current`, `AppDistribution.current`); an extension reads what the app
/// recorded (`AppDistribution.recordedChannel`, the channel `KeyboardFeatureSettings.forKeyboard`
/// and `AccentSettings.channelOfThisProcess` pass in), since its own receipt is not
/// documented. Every doubt (no receipt URL, a name StoreKit does not use, nothing recorded)
/// reads as the App Store: the menu is hidden and the switches are at their default.
///
/// WHO GOES THROUGH IT: `KeyboardFeatureSettings.experiment` (adaptive touch, the retroactive
/// correction, numbers in digits, predictive key targets, the iPhone Duo split keyboard), `CohereNanoExperiment`, `AccentSettings` (the two accent
/// switches) and the app's « iPad layout » (`MainTabView`). The « iPad keyboard » switch is
/// stricter and needs no call: it acts in Debug builds only (`isIPadLayoutEffective`).
///
/// LIMIT: the receipt cannot tell an internal TestFlight tester from an external one (the
/// Public Beta group); both read `sandboxReceipt`, so both get the menu and their choices.
public enum ExperimentsMenu {

    /// Whether a build on `channel` lists the menu and honours its switches.
    public static func isVisible(on channel: BuildChannel) -> Bool {
        switch channel {
        case .testBuild: return true
        case .appStore: return false
        }
    }

    /// Whether a build from `distribution` lists the menu.
    public static func isVisible(on distribution: AppDistribution) -> Bool {
        isVisible(on: distribution.channel)
    }

    /// Whether the running app lists the menu. Read in DictusApp only: an extension's own
    /// receipt is not documented (`AppDistribution`).
    public static var isVisibleInThisApp: Bool { isVisible(on: AppDistribution.current) }

    /// An Experiments switch as it acts: the stored value in a test build, `fallback` (the
    /// switch's default) in the App Store build. `stored` is an autoclosure, so the App Store
    /// case does not read the store.
    public static func value(_ stored: @autoclosure () -> Bool, default fallback: Bool, on channel: BuildChannel) -> Bool {
        isVisible(on: channel) ? stored() : fallback
    }
}
