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
    var melComputePolicy: MelComputePolicy {
        .whisperKitDefault
    }
}
