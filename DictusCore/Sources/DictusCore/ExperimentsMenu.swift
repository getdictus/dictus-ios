// DictusCore/Sources/DictusCore/ExperimentsMenu.swift
// Whether Settings lists the Experiments menu: test builds only (#1203).
import Foundation

/// Whether the app's Settings shows the Experiments menu, the page that holds the switches of
/// features under test.
///
/// Debug and TestFlight builds show it; the App Store build never does (Pierre, 2026-12-09).
/// Before #1203 the page sat under Settings › Keyboard and showed on every build, the App
/// Store one included.
///
/// HOW THE BUILD IS TOLD APART: `AppDistribution`'s reading, the one the app already records
/// for the keyboard (#948). A Debug build is a test build by compilation; otherwise the App
/// Store receipt's file name decides, `sandboxReceipt` in a TestFlight install, `receipt` in
/// an App Store one. Every doubt (no receipt URL, a name StoreKit does not use) reads as the
/// App Store, so a failed detection hides the menu.
///
/// WHAT IT DOES NOT DO: it hides the menu, nothing else. The switches keep their App Group
/// keys and stored values, and whether each acts in the App Store build stays its own rule
/// (`KeyboardFeatureSettings.experiment`, `CohereNanoExperiment`, `AccentSettings`).
///
/// LIMIT: the receipt cannot tell an internal TestFlight tester from an external one (the
/// Public Beta group); both read `sandboxReceipt`, so both see the menu.
public enum ExperimentsMenu {

    /// Whether a build from `distribution` lists the menu.
    public static func isVisible(on distribution: AppDistribution) -> Bool {
        switch distribution {
        case .debug, .testFlight: return true
        case .appStore: return false
        }
    }

    /// Whether the running app lists the menu. Read in DictusApp only: an extension's own
    /// receipt is not documented (`AppDistribution`).
    public static var isVisibleInThisApp: Bool { isVisible(on: .current) }
}
