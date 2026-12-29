// DictusApp/DictationCoordinator+ClearedText.swift
// What DictusApp does with a keyboard dictation left behind, "Clear history" included (#1441).
import Foundation
import DictusCore

extension DictationCoordinator {

    /// At launch: a dictation a keyboard took and never finished, and one it could not type.
    func settleKeyboardDictationAtLaunch() {
        if let pending = PendingDictationChannel.current, pending.isExpired() {
            PendingDictationChannel.clear()
            PersistentLog.log(.polishHandoff(step: "swept", outcome: "expired", chars: pending.raw.count))
        }
        // The text the keyboard could not type (#881), on the "Last transcription" card
        // of a process launched since: the paste pill offers it for ten minutes, and past
        // them this card is where it stays readable.
        if KeyboardFeatureSettings().isPasteTranscriptionEffective, lastResult == nil {
            lastResult = RecoveredTranscriptionChannel.current(in: defaults)
        }
    }
}
