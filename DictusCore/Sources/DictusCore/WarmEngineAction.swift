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
    /// Keep the engine running on the Bluetooth microphone for `bluetoothHoldSeconds`,
    /// then release it (#1327).
    case holdBluetooth
    /// Stop the engine and deactivate the session.
    case release

    /// How long a background Bluetooth dictation keeps the HFP route after it ends (#1327).
    ///
    /// WHY a hold at all: from the background iOS refuses a category change (#925) and the
    /// restart of a stopped input (#430), and moving the input off HFP changes its format and
    /// stops the engine. So the only warm Bluetooth start from the keyboard is one where the
    /// engine is still running on HFP at the tap. Releasing right away (what #1317 shipped)
    /// gives the music back but makes every dictation a cold start through DictusApp.
    ///
    /// WHY this short: while HFP is held the music stays in call quality. Twenty seconds
    /// covers the gaps of a burst (1 to 10 s between the text landing and the next tap in
    /// the 2026-12-21 device log) and gives the music back soon after the last take.
    public static let bluetoothHoldSeconds: TimeInterval = 20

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
        // In the background HFP cannot be left in place (#925): hold it briefly, or release
        // at once when the user asked for no warm engine at all.
        if usesBluetoothInput && !foreground { return immediate ? .release : .holdBluetooth }
        return immediate ? .release : .restoreStandby(forVoiceNote: false)
    }
}
