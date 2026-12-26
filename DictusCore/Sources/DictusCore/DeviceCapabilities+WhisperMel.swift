// DictusCore/Sources/DictusCore/DeviceCapabilities+WhisperMel.swift
// Which compute units Whisper's mel spectrogram runs on (issue #931).
import Foundation

public extension DeviceCapabilities {

    /// Which Core ML compute units Whisper's mel spectrogram is loaded with. No WhisperKit
    /// type here, for the reason given on `AudioEncoderComputePolicy`.
    enum MelComputePolicy: Equatable, Sendable {
        /// Let WhisperKit choose: CPU + GPU, the only Whisper stage it gives the GPU.
        case whisperKitDefault
        /// The CPU only.
        case cpuOnly

        /// The value written to the debug log.
        public var logLabel: String {
            switch self {
            case .whisperKitDefault: return "default"
            case .cpuOnly: return "cpuOnly"
            }
        }
    }

    /// The compute policy the mel spectrogram needs on this device.
    ///
    /// WHY THE CPU ON M4 AND M5 IPADS (#931): DictusApp transcribes a keyboard dictation from
    /// the background, where iOS refuses the GPU, and the mel spectrogram is the only stage
    /// WhisperKit gives the GPU by default. Once refused, the whole transcription throws
    /// "Unable to compute the asynchronous prediction using ML Program". That is the error of
    /// about 29 of 38 Turbo dictations on an `iPad16,5`, and, measured on an `iPad8,1` with the
    /// mel on the GPU, of every background dictation (#635). On an M5 iPad Pro (`iPad17,4`) a
    /// tester has Turbo working in the app and not from the keyboard.
    ///
    /// WHAT IT COSTS: nothing measurable. On an M4 Pro Mac, Core ML plans all 25 operations of
    /// the stage on the GPU under the default, and the CPU takes 1.2 ms against 2.1 ms, with a
    /// mean difference of 0.0006 on values from -0.76 to 1.24.
    ///
    /// WHAT IS NOT PROVEN: no M4 or M5 iPad has run this. #931 also counts failures inside the
    /// app, which a background refusal does not explain if the app was in front.
    ///
    /// WHY NOT EVERY DEVICE: Whisper works from the keyboard on the iPhones and on the iPad
    /// mini (`iPad19,1`), so their path stays as it is. The M1 to M3 iPads are likely to need
    /// this too, but nobody has reported them.
    var melComputePolicy: MelComputePolicy {
        Self.m4AndM5IPadIdentifiers.contains(deviceModelIdentifier) ? .cpuOnly : .whisperKitDefault
    }

    /// A list and not a family test: `iPad16,1-2` is the iPad mini A17 Pro.
    /// Source: Xcode 27.3's device table (`device_traits.db`, `Devices`), read 2026-12-24.
    private static let m4AndM5IPadIdentifiers: Set<String> = [
        "iPad16,3", "iPad16,4", "iPad16,5", "iPad16,6",     // iPad Pro M4, 11" and 13"
        "iPad16,8", "iPad16,9", "iPad16,10", "iPad16,11",   // iPad Air M4, 11" and 13"
        "iPad17,1", "iPad17,2", "iPad17,3", "iPad17,4"      // iPad Pro M5, 11" and 13"
    ]
}
