// DictusApp/DictationCoordinator+ClearedText.swift
// What DictusApp does with a keyboard dictation left behind, "Clear history" included (#1441).
import Foundation
import DictusCore

extension DictationCoordinator {

    /// "Clear history" came after the hand-off this process is waiting on.
    var polishHandoffIsFromBeforeAClear: Bool {
        ClearHistory.isFromBeforeAClear(polishHandoffClearNumber, in: defaults)
    }

    /// Delete the shared text from before the last "Clear history", now and again once the
    /// dictation the clear left to the keyboard is over. Does nothing without a clear.
    func sweepTextFromBeforeAClear() {
        guard let seconds = ClearHistory.deleteTextFromBeforeAClear(in: defaults) else { return }
        // `Task.sleep` counts the time the iPhone sleeps, a `Timer` does not. A process iOS
        // stops first does the work at its next launch.
        Task {
            try? await Task.sleep(for: .seconds(seconds + 0.1))
            sweepTextFromBeforeAClear()
        }
    }

    /// At launch: what a clear left behind, a dictation a keyboard took and never finished, and
    /// one it could not type. The first before anything can show it.
    func settleKeyboardDictationAtLaunch() {
        sweepTextFromBeforeAClear()
        // One from before a clear is the sweep's: it leaves a long text the time of its polish.
        if let pending = PendingDictationChannel.current, pending.isExpired(),
           !ClearHistory.isFromBeforeAClear(pending.clearNumber, in: defaults) {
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
