// DictusCore/Sources/DictusCore/WarmEngineAction.swift
// What the warm engine does once a dictation is over (#380, #1287, #1327).
import Foundation

/// What happens to the warm engine when a dictation reaches its end.
///
/// WHY in DictusCore (#1327): the Bluetooth case is a sequence (dictation ends, the next one
/// starts warm or cold) whose rule has to be tested without a device, and this package's
/// tests are the ones that run.
public enum WarmEngineAction: Equatable, Sendable {
    /// Leave the engine as it is.
    case keep
    /// Go back to the standby session (A2DP, no HFP) and stay warm.
    case restoreStandby(forVoiceNote: Bool)
    /// Release the Bluetooth microphone and restart the engine, muted, on the built-in one
    /// (#1327): the music goes back to A2DP and the next keyboard tap finds a warm engine.
    case rewarmOnBuiltInMicrophone
    /// Stop the engine and deactivate the session.
    case release

    /// - Parameters:
    ///   - immediate: the inactivity timeout is Immediately.
    ///   - voiceNotesRunning: a voice note still needs the engine.
    ///   - foreground: DictusApp is active, so the session's category may change.
    ///   - usesBluetoothInput: the session is set up for a Bluetooth microphone (HFP).
    ///   - preparingMicrophone: the current start is still switching microphones.
    public static func afterDictation(
        immediate: Bool, voiceNotesRunning: Bool, foreground: Bool,
        usesBluetoothInput: Bool = false, preparingMicrophone: Bool = false
    ) -> Self {
        guard !preparingMicrophone else { return .keep }
        if voiceNotesRunning {
            return foreground || usesBluetoothInput ? .restoreStandby(forVoiceNote: true) : .keep
        }
        // HFP is never kept between dictations: it holds the music in call quality.
        if usesBluetoothInput && !foreground { return immediate ? .release : .rewarmOnBuiltInMicrophone }
        return immediate ? .release : .restoreStandby(forVoiceNote: false)
    }
}
