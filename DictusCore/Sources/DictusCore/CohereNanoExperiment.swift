// DictusCore/Sources/DictusCore/CohereNanoExperiment.swift
// The « Cohere Nano model » switch on the Experiments page: off by default, test builds only (#1164).
import Foundation

/// Whether the Models screen offers Cohere Transcribe 2 Nano (#1164).
///
/// Off by default. While it is off, nothing changes for the user: the model is not offered
/// for download and no engine paragraph names it. It is a test switch, so an App Store build
/// neither shows nor honours it, whatever is stored (`AccentSettings`'s rule, #1186).
///
/// WHAT IT DOES NOT HIDE: a Nano already downloaded stays in the Models screen's
/// « Downloaded » section after the switch goes off, like every model a device holds
/// (#369's rule for that section). Hiding it would leave a user dictating with a model they
/// can neither see, replace nor delete.
public enum CohereNanoExperiment {

    /// The App Group key of the switch.
    public static let switchKey = "dictus.experiments.cohereNano"

    /// The switch's value when nothing is stored.
    public static let defaultValue = false

    /// Whether this build shows the switch at all: Debug and TestFlight builds.
    public static func isSwitchAvailable(on channel: BuildChannel) -> Bool {
        switch channel {
        case .testBuild: return true
        case .appStore: return false
        }
    }

    /// Whether the experiment is on: the switch, in a build that has it.
    ///
    /// - Parameters:
    ///   - switchValue: the stored switch, as a view's `@AppStorage` reads it.
    ///   - channel: the running build. `BuildChannel.current` in DictusApp; never read it in
    ///     an extension, whose receipt Apple does not document.
    public static func isOn(switchValue: Bool, channel: BuildChannel) -> Bool {
        isSwitchAvailable(on: channel) && switchValue
    }

    /// `isOn` from the App Group, `defaultValue` when nothing is stored.
    public static func isOn(store: UserDefaults, channel: BuildChannel) -> Bool {
        isOn(switchValue: store.object(forKey: switchKey) as? Bool ?? defaultValue, channel: channel)
    }

    /// Whether the « Available » section offers `model`. Every model but Nano is offered
    /// whatever the switch says.
    public static func isOffered(_ model: ModelInfo, experimentOn: Bool) -> Bool {
        model.engine != .cohere || experimentOn
    }
}
