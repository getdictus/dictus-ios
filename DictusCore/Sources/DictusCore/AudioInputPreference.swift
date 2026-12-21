// DictusCore/Sources/DictusCore/AudioInputPreference.swift
// The microphone the user dictates with, and the input port each choice asks iOS for (#1287).
import Foundation

/// The microphone setting. The raw values are what the App Group stores: renaming a case
/// orphans what users picked.
///
/// The idea of the setting comes from @rhynelabs' PR #754.
///
/// WHY ports are strings here: `AVAudioSession.Port` does not exist on macOS, where this
/// package's tests run. The values are its raw values, the spelling the log already uses.
public enum AudioInputPreference: String, CaseIterable, Sendable {
    /// iOS picks: a wired headset, a USB microphone or CarPlay when connected, otherwise the
    /// built-in microphone. What Dictus did before the setting existed.
    case automatic
    /// Always the built-in microphone, even in CarPlay.
    case iPhone
    /// AirPods, a Bluetooth headset or a Bluetooth car.
    case bluetooth

    public static let defaultOption: AudioInputPreference = .automatic

    /// The stored choice. A missing or unknown value is the default, so an upgrade changes
    /// nothing.
    public static func current(in defaults: UserDefaults = AppGroup.defaults) -> AudioInputPreference {
        defaults.string(forKey: SharedKeys.audioInputPreference)
            .flatMap(AudioInputPreference.init(rawValue:))
            ?? .defaultOption
    }

    public static let builtInMicrophone = "MicrophoneBuiltIn"
    public static let bluetoothMicrophone = "BluetoothHFP"

    /// The port to ask iOS for, among the ones it offers. `nil` asks for nothing and leaves
    /// the choice to iOS.
    ///
    /// WHY Automatic never names a port: iOS already prefers a wired headset, USB and CarPlay
    /// over the built-in microphone. Naming one would also override the input the user picked
    /// in Control Center, so "nothing" is the only answer that keeps today's behaviour.
    public func requestedPort(among available: [String]) -> String? {
        switch self {
        case .automatic:
            return nil
        case .iPhone:
            return available.first { $0 == Self.builtInMicrophone }
        case .bluetooth:
            return available.first { $0 == Self.bluetoothMicrophone }
        }
    }

    /// Whether a dictation starting on the warm engine would record from another microphone
    /// than the chosen one. The engine is then restarted on a reconfigured session, because
    /// changing the input under a running engine stops it.
    ///
    /// - Parameters:
    ///   - route: what the session reports now.
    ///   - usesBluetoothInput: the session is already set up for a Bluetooth microphone.
    public func needsSessionChange(route: AudioRouteSnapshot, usesBluetoothInput: Bool) -> Bool {
        switch self {
        case .automatic:
            // A port asked for by a previous choice only matters if iOS could pick another.
            return usesBluetoothInput || route.overridesAnotherInput
        case .iPhone:
            return usesBluetoothInput
                || (!route.inputs.isEmpty && !route.inputs.contains(Self.builtInMicrophone))
        case .bluetooth:
            // Standby hides HFP. A calls-only car looks identical to the phone alone,
            // so every Bluetooth start needs a foreground probe until HFP is enabled.
            return !usesBluetoothInput
        }
    }
}

extension AudioInputPreference {
    /// Whether a start moves the warm engine to the Bluetooth microphone from the background,
    /// instead of releasing it and letting the keyboard open DictusApp (#1327).
    ///
    /// Only the background needs it: in front the ordinary start reconfigures the session.
    /// An engine still on the Bluetooth microphone (a tap before the hand-off ended) starts
    /// as it is.
    public func switchesWarmEngineInBackground(
        engineRunning: Bool, inBackground: Bool, isRecording: Bool, onBluetoothInput: Bool
    ) -> Bool {
        self == .bluetooth && engineRunning && inBackground && !isRecording && !onBluetoothInput
    }

    /// Whether the session mixes with other audio rather than ducking it (#1327).
    ///
    /// WHY Bluetooth only: ducking interrupts other apps, which iOS refuses to an app in the
    /// background (`'!int'`, #925), and this choice is the one whose session has to change
    /// there. The idea comes from Hex, which moves its warm session the same way.
    public var mixesWithOtherAudio: Bool { self == .bluetooth }
}

/// The audio session's route, as port type raw values.
public struct AudioRouteSnapshot: Equatable, Sendable {
    public let inputs: [String]
    public let outputs: [String]
    public let availableInputs: [String]
    /// The port the app asked for, if any.
    public let preferredInput: String?

    public init(inputs: [String], outputs: [String], availableInputs: [String], preferredInput: String?) {
        self.inputs = inputs
        self.outputs = outputs
        self.availableInputs = availableInputs
        self.preferredInput = preferredInput
    }

    /// The app asked for a port while another one is connected.
    var overridesAnotherInput: Bool {
        guard let preferredInput else { return false }
        return availableInputs.contains { $0 != preferredInput }
    }
}
