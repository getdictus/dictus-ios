// DictusCore/Sources/DictusCore/MicrophoneInUse.swift
// The microphone a dictation really records from, as shown while dictating (#1327).
import Foundation

/// WHY the route and not the setting: with Automatic iOS picks, and a Bluetooth choice falls
/// back to the built-in microphone when no headset is connected.
public enum MicrophoneInUse {

    public static let carPlay = "CarAudio"

    /// - Parameters:
    ///   - portType: `AVAudioSession.Port` raw value of the current input.
    ///   - portName: the name iOS gives that port, such as "AirPods Pro".
    ///   - deviceModel: "iPhone" or "iPad", because iOS names the built-in port generically.
    public static func name(portType: String, portName: String, deviceModel: String) -> String {
        switch portType {
        case AudioInputPreference.builtInMicrophone: return deviceModel
        case carPlay: return "CarPlay"
        default: return portName
        }
    }

    public static func publish(_ name: String?, in defaults: UserDefaults) {
        if let name, !name.isEmpty {
            defaults.set(name, forKey: SharedKeys.microphoneInUse)
        } else {
            defaults.removeObject(forKey: SharedKeys.microphoneInUse)
        }
    }

    public static func current(in defaults: UserDefaults) -> String? {
        defaults.string(forKey: SharedKeys.microphoneInUse)
    }
}
