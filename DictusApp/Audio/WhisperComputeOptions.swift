// DictusApp/Audio/WhisperComputeOptions.swift
// Translates DictusCore's compute policy into WhisperKit's ModelComputeOptions.
import DictusCore
import UIKit
import WhisperKit

/// The single place where the device's Whisper compute policies (audio encoder, mel
/// spectrogram) become a WhisperKit type (issues #370, #931).
///
/// WHY one helper instead of four inline expressions:
/// Dictus initialises WhisperKit at four sites (DictationCoordinator, ModelManager,
/// TranscriptionService, WhisperKitEngine). A copy of the rule at each one is a copy
/// that can drift, and the one that drifts is the one that silently puts an iPhone 11
/// back on the Neural Engine. All four call `current(forModel:)`.
///
/// WHY it can return nil rather than always building an options object:
/// `WhisperKitConfig.computeOptions` is optional and every site passes nothing today.
/// Returning nil when no policy deviates is what makes "every other device is unchanged"
/// exact rather than approximate — WhisperKit receives the same nil it receives now,
/// so no default can be accidentally restated wrongly here.
enum WhisperComputeOptions {

    /// Compute options for `modelIdentifier` on the current device, or nil to keep
    /// WhisperKit's own default. The model matters since #897: on an A20 and later the
    /// Turbo audio encoder leaves the Neural Engine, every other model keeps it.
    static func current(forModel modelIdentifier: String) -> ModelComputeOptions? {
        let device = DeviceCapabilities.current()
        return options(audioEncoder: device.audioEncoderComputePolicy(forModel: modelIdentifier),
                       mel: device.melComputePolicy)
    }

    /// The same decision as `current(forModel:)`, for the debug log (#897, #931).
    static func logFields(forModel modelIdentifier: String) -> String {
        let device = DeviceCapabilities.current()
        return "audioEncoder=\(device.audioEncoderComputePolicy(forModel: modelIdentifier).logLabel) "
            + "mel=\(device.melComputePolicy.logLabel)"
    }

    /// Pure mapping, split out so it can be reasoned about without reading the device.
    /// textDecoder and prefill always keep `ModelComputeOptions`' own defaults, and so does
    /// a stage whose policy is the default: those are the values WhisperKit would have used.
    static func options(audioEncoder: DeviceCapabilities.AudioEncoderComputePolicy,
                        mel: DeviceCapabilities.MelComputePolicy) -> ModelComputeOptions? {
        switch (audioEncoder, mel) {
        case (.whisperKitDefault, .whisperKitDefault):
            return nil
        case (.cpuAndGPU, .whisperKitDefault):
            return ModelComputeOptions(audioEncoderCompute: .cpuAndGPU)
        case (.whisperKitDefault, .cpuOnly):
            return ModelComputeOptions(melCompute: .cpuOnly)
        case (.cpuAndGPU, .cpuOnly):
            return ModelComputeOptions(melCompute: .cpuOnly, audioEncoderCompute: .cpuAndGPU)
        }
    }
}

#if DEBUG
/// `-DictusDebugRefuseBackgroundGPU YES` on the launch line plays iOS's rule that a
/// backgrounded app gets no GPU, which a simulator does not apply (#931):
/// `xcrun simctl launch <udid> com.pivi.dictus -DictusDebugRefuseBackgroundGPU YES`.
///
/// A Whisper transcription then throws Core ML's own error when DictusApp is in the
/// background and this device's policy leaves a stage on the GPU. It reads the policy and
/// not the loaded options, because WhisperKit puts every stage on the CPU in a simulator.
/// It proves which path the policy takes, not what a device's Core ML does with it.
///
/// Debug only: nothing of it is compiled into a TestFlight or App Store build.
enum DebugBackgroundGPURefusal {
    static func throwIfRefused(modelIdentifier: String) async throws {
        guard UserDefaults.standard.bool(forKey: "DictusDebugRefuseBackgroundGPU") else { return }
        let device = DeviceCapabilities.current()
        let wantsGPU = device.melComputePolicy == .whisperKitDefault
            || device.audioEncoderComputePolicy(forModel: modelIdentifier) == .cpuAndGPU
        let isBackground = await MainActor.run { UIApplication.shared.applicationState == .background }
        PersistentLog.log(.diagnosticProbe(
            component: "DebugBackgroundGPURefusal", instanceID: modelIdentifier, action: "checked",
            details: "background=\(isBackground) wantsGPU=\(wantsGPU) "
                + WhisperComputeOptions.logFields(forModel: modelIdentifier)
        ))
        guard isBackground, wantsGPU else { return }
        throw NSError(domain: "com.apple.CoreML", code: 0, userInfo: [
            NSLocalizedDescriptionKey: "Unable to compute the asynchronous prediction using ML Program. "
                + "It can be an invalid input data or broken/unsupported model."
        ])
    }
}
#endif
