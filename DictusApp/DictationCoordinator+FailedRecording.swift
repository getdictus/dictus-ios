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

    /// The Smart Mode a dictation runs: the armed one, or for a retry the one it was dictated
    /// for, whatever is armed now. The text as dictated must not pass for its translation.
    func resolveSmartMode(of run: DictationRun) -> SmartModeResolution {
        guard !run.isRetry else {
            return SmartModeResolution(mode: run.smartModeID.flatMap(SmartModeCatalogue.mode(withIdentifier:)))
        }
        let resolution = SmartModeStore.resolveArmedMode()
        run.smartModeID = resolution.mode?.id
        return resolution
    }

    /// The sentence for a recording whose Smart Mode cannot run now, nil when it can or when
    /// it has none.
    private func unavailableSmartModeMessage(of recording: FailedRecording.ID) -> String? {
        guard let id = FailedRecordingStore.smartModeID(of: recording) else { return nil }
        let mode = SmartModeCatalogue.mode(withIdentifier: id)
        guard mode == nil || SmartModeAvailability.forDictation.reason != nil else { return nil }
        return DictationFailureMessage.smartModeUnavailable(
            SmartMode.localizedDisplayName(identifier: id, fallback: mode?.displayName ?? id))
    }

    /// The samples of a recording to retry, or nil once its failure is on screen.
    func samplesToRetry(_ recording: FailedRecording) -> [Float]? {
        // Before the transcription, whose text could only be thrown away.
        if let message = unavailableSmartModeMessage(of: recording.id) {
            failRetry(of: recording, log: "kept recording's Smart Mode unavailable", message: message)
            return nil
        }
        switch FailedRecordingStore.shared.audio(of: recording.id) {
        case .samples(let samples):
            return samples
        case .lost:
            // Nothing left to retry: an entry that can only fail would stay for days.
            FailedRecordingStore.shared.delete(recording.id)
            // Nor may the failure on screen offer the recording of an earlier run.
            dictationRun = nil
            PersistentLog.log(.dictationFailed(error: "kept recording lost"))
            handleError(DictationFailureMessage.unexplainedFailure)
        case .unreadable:
            failRetry(of: recording, log: "kept recording unreadable", message: DictationFailureMessage.recordingKept)
        }
        return nil
    }

    /// End a retry that did not start. The recording is still there, so the failure on screen
    /// offers the same retry.
    private func failRetry(of recording: FailedRecording, log: String, message: String) {
        let run = DictationRun(retrying: recording.id)
        run.isOver = true
        dictationRun = run
        PersistentLog.log(.dictationFailed(error: log))
        handleError(message)
    }

    /// The id its history record gets: the recording's own for a retry, so an app killed before
    /// the audio goes finds out at its next launch that it was transcribed (`deleteTranscribed`).
    /// A new one when the history already holds that id: `append` would keep the older text.
    func historyIDOfRun() -> UUID {
        guard let run = dictationRun, run.isRetry, let id = run.failedRecordingID.flatMap(FailedRecordingStore.uuid(of:)),
              TranscriptionHistoryStore.shared.record(id: id) == nil else { return UUID() }
        return id
    }

    /// Put the text of a retry on disk, unless the history just did: without it, closing the
    /// app would lose the text whose recording is about to go.
    func keepTextOfRetry(_ text: String, savedAs historyID: UUID?) {
        guard let run = dictationRun, run.isRetry, let id = run.failedRecordingID else { return }
        run.isTextOnDisk = historyID.map(TranscriptionHistoryStore.shared.isOnDisk(id:)) == true
            || FailedRecordingStore.shared.keepText(text, of: id)
    }

    /// A retry gave its text: the recording has done its job, once that text is on disk.
    func forgetRetriedRecording(of run: DictationRun) {
        guard run.isRetry, let id = run.failedRecordingID else { return }
        // A failed delete is logged by the store, and the row on Home says it.
        let action = !run.isTextOnDisk ? "keptTextNotSaved" : FailedRecordingStore.shared.delete(id) ? "deleted" : nil
        guard let action else { return }
        PersistentLog.log(.diagnosticProbe(
            component: "FailedRecording", instanceID: "store", action: action, details: "reason=transcribed"))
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
            run.failedRecordingID = FailedRecordingStore.shared.keep(run.samples, smartModeID: run.smartModeID)?.id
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

    /// The launch sweep of a keyboard dictation nobody finished.
    func sweepExpiredPendingDictation() {
        guard let pending = PendingDictationChannel.current else { return }
        guard pending.isExpired() else {
            // The keyboard may still type it. Look again once it no longer can.
            let wait = pending.expiresAt - Date().timeIntervalSince1970 + 1
            DispatchQueue.main.asyncAfter(deadline: .now() + wait) { [weak self] in
                self?.sweepExpiredPendingDictation()
                if self?.status == .idle { self?.showWaitingTranscriptionAtLaunch() }
            }
            return
        }
        // As the keyboard does with one it finds expired itself (#933).
        guard PendingDictationChannel.offerUnfinished(pending) else { return }
        PersistentLog.log(.polishHandoff(step: "swept", outcome: "expired", chars: pending.raw.count))
    }

    /// The text the keyboard could not type (#881), on the "Last transcription" card of a
    /// process launched since: the paste pill offers it for ten minutes, and past them this
    /// card is where it stays readable. Also with the pill off when a Smart Mode never ran:
    /// the card is what says so.
    func showWaitingTranscriptionAtLaunch() {
        guard lastResult == nil, KeyboardFeatureSettings().isPasteTranscriptionEffective
                || RecoveredTranscriptionChannel.unappliedMode() != nil else { return }
        showWaitingTranscription()
    }

    /// Show the waiting text, with the Smart Mode it did not go through.
    func showWaitingTranscription() {
        guard let waiting = RecoveredTranscriptionChannel.waiting() else { return }
        lastResult = waiting.text
        unappliedSmartMode = waiting.unappliedMode.map {
            SmartMode.localizedDisplayName(identifier: $0.identifier, fallback: $0.displayName)
        }
    }
}
