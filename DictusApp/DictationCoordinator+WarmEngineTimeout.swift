// DictusApp/DictationCoordinator+WarmEngineTimeout.swift
// The coordinator's half of the inactivity timeout setting (#380).
//
// WHY a file of its own: DictationCoordinator.swift sits at the length budget of #146,
// the same reason `DictationCoordinator+SessionActivation.swift` exists. The timer itself
// lives in `UnifiedAudioEngine`; what lives here is the part only the coordinator can
// judge, whether a dictation or a voice note still needs the engine.
import UIKit
import DictusCore

extension DictationCoordinator {

    /// A dropped start may exit without publishing a status. Never clear a newer start.
    func finishMicrophonePreparation(_ session: Int) {
        guard preparingMicrophoneFor == session else { return }
        preparingMicrophoneFor = nil
        if session == dictationGeneration { releaseWarmStateIfImmediate(after: "startDropped") }
    }

    /// The user changed the inactivity timeout in Settings: the warm engine takes the
    /// new window now rather than at its next dictation.
    func warmEngineTimeoutDidChange() {
        applyIdleTimeoutChangeToEngine()
        releaseWarmStateIfImmediate(after: "settingChanged")
    }

    /// Release the warm engine as soon as nothing needs it, when the timeout is
    /// Immediately (#380 decision 2).
    ///
    /// Called wherever a piece of work that needed the engine ends: a dictation
    /// reaching a terminal status, the keyboard hand-off concluding, the voice note
    /// queue draining, the setting itself changing. WHY not when the samples are
    /// collected: the transcription, the Smart Mode and the hand-off all run after
    /// that, and from the keyboard the warm engine is what keeps Dictus running in
    /// the background while they do (`WarmEngineTimeoutOption.idleTimerInterval`).
    ///
    /// After a Bluetooth dictation the engine goes back to the built-in microphone once the
    /// hand-off ends, so the music returns and the next keyboard tap starts warm (#1327).
    func releaseWarmStateIfImmediate(after event: String) {
        guard !DictationSessionLivenessPolicy.isActive(status), polishHandoffSession == nil else { return }
        switch WarmEngineAction.afterDictation(
            immediate: WarmEngineTimeout.option() == .immediately,
            voiceNotesRunning: VoiceNoteProcessor.shared.isRunning,
            foreground: UIApplication.shared.applicationState == .active,
            usesBluetoothInput: usesBluetoothInput,
            preparingMicrophone: preparingMicrophoneFor == dictationGeneration
        ) {
        case .keep: return
        case .restoreStandby(let forVoiceNote): leaveBluetoothInput(after: event, forVoiceNote: forVoiceNote)
        case .rewarmOnBuiltInMicrophone: rewarmOnBuiltInMicrophone(after: event)
        case .release:
            let reason = usesBluetoothInput ? "bluetoothInput" : "immediately"
            releaseWarmEngine(reason: "\(reason)-\(event)")
        }
    }
}
