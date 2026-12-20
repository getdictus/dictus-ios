// DictusApp/DictationCoordinator+WarmEngineTimeout.swift
// The coordinator's half of the inactivity timeout setting (#380).
//
// WHY a file of its own: DictationCoordinator.swift sits at the length budget of #146,
// the same reason `DictationCoordinator+SessionActivation.swift` exists. The timer itself
// lives in `UnifiedAudioEngine`; what lives here is the part only the coordinator can
// judge, whether a dictation or a voice note still needs the engine.
import UIKit
import DictusCore

enum WarmEngineAction: Equatable {
    case keep, restoreStandby(forVoiceNote: Bool), release

    static func afterDictation(
        immediate: Bool, voiceNotesRunning: Bool, foreground: Bool,
        usesBluetoothInput: Bool = false, preparingMicrophone: Bool = false
    ) -> Self {
        guard !preparingMicrophone else { return .keep }
        // Voice notes have their own background task. Keeping HFP would tie up media
        // controls until the entire queue drains. Ordinary standby stays available.
        if usesBluetoothInput && !foreground { return .release }
        if voiceNotesRunning { return foreground ? .restoreStandby(forVoiceNote: true) : .keep }
        return immediate ? .release : .restoreStandby(forVoiceNote: false)
    }
}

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
    /// Restore standby in front or release HFP in the background once the hand-off ends.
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
        case .release:
            let reason = usesBluetoothInput ? "bluetoothInput" : "immediately"
            releaseWarmEngine(reason: "\(reason)-\(event)")
        }
    }
}
