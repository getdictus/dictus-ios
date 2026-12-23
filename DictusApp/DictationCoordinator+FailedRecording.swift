// DictusApp/DictationCoordinator+FailedRecording.swift
// What a failed dictation keeps, and what the user reads about it (#933).
import Foundation
import DictusCore

extension DictationCoordinator {

    /// The kept recording behind the failure on screen, for its "Try again" button.
    var retryableRecording: FailedRecording? {
        guard status == .failed, let id = dictationRun?.failedRecordingID else { return nil }
        return FailedRecordingStore.shared.recordings.first { $0.id == id }
    }

    /// A retry gave its text: the recording has done its job.
    func forgetRetriedRecording(of run: DictationRun) {
        guard run.isRetry, let id = run.failedRecordingID else { return }
        FailedRecordingStore.shared.delete(id)
        PersistentLog.log(.diagnosticProbe(
            component: "FailedRecording", instanceID: "store", action: "deleted", details: "reason=transcribed"))
    }

    /// Keep the audio of a failed run, and return the sentence for its failure.
    ///
    /// A recording with no words in it is not kept: the engine worked, there was nothing to
    /// transcribe, and a retry would say the same.
    /// - Parameter error: nil for a stage that never answered.
    func failureMessage(for error: Error?, of run: DictationRun?) -> String {
        let sentence = error.map(DictationFailureMessage.userFacing(for:)) ?? DictationFailureMessage.unexplainedFailure
        guard let run, sentence != DictationFailureMessage.noWordsDetected else { return sentence }
        if !run.isRetry {
            let seconds = Double(run.samples.count) / 16_000
            guard seconds >= minimumRecordingDuration else { return sentence }
            run.failedRecordingID = FailedRecordingStore.shared.keep(run.samples)?.id
            PersistentLog.log(.diagnosticProbe(
                component: "FailedRecording", instanceID: "store",
                action: run.failedRecordingID == nil ? "notKept" : "kept", details: "seconds=\(Int(seconds))"))
        }
        // Asked of the store: a retried recording can expire while it is being retried.
        guard FailedRecordingStore.shared.recordings.contains(where: { $0.id == run.failedRecordingID }) else { return sentence }
        // A model that is missing or will not load names what to do about it, which the user
        // needs before any retry. The recording is on Home either way.
        if let speechError = error as? SpeechModelError, !speechError.isLoadAbandoned { return sentence }
        return DictationFailureMessage.recordingKept
    }
}
