// DictusApp/DictationCoordinator+FailedRecording.swift
// What a failed dictation keeps, and what the user reads about it (#933).
import Foundation
import DictusCore

extension DictationCoordinator {

    /// The recovered text `lastResult` is, when it came from a retry. Any other text put there
    /// clears it, so it is set after `lastResult`. Static because an extension can only add
    /// stored properties that way, and the coordinator is a singleton.
    static var lastResultTextID: RecoveredText.ID?

    /// The kept recording behind the failure on screen, for its "Try again" button.
    var retryableRecording: FailedRecording? {
        guard status == .failed, let id = dictationRun?.failedRecordingID else { return nil }
        return FailedRecordingStore.shared.recordings.first { $0.id == id }
    }

    /// Whether a retry is under way: until it ends, `startDictation` refuses every start.
    var isRetryUnderWay: Bool {
        dictationRun?.isRetry == true && !ColdStartResolutionPolicy.canStartNewDictation(from: status)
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

    /// A dictation handed to the keyboard has not ended there: the app waits for its answer, a
    /// keyboard has taken it, or none has. Its text may have no other copy than the shared keys
    /// and Home's last transcription, and both are what a retry replaces when it ends.
    ///
    /// WHY the policy, with or without its raw, and read first: the keyboard removes the raw,
    /// records what it took, then removes the policy. The policy alone covers the time between
    /// the first two. Read after the record, both could be seen absent: the record before it is
    /// written, the policy once it is gone.
    var isDictationOnItsWayToKeyboard: Bool {
        polishHandoffSession != nil
            || AppGroup.defaults.data(forKey: SharedKeys.lastTranscriptionPolicy) != nil
            || PendingDictationChannel.current != nil
    }

    enum RetryCheck {
        case ready([Float])
        /// With the sentence for the user.
        case modeUnavailable(String)
        case lost
        case unreadable
    }

    /// Whether a retry of `recording` can start. Changes nothing.
    func checkRetry(of recording: FailedRecording) -> RetryCheck {
        // Before the transcription, whose text could only be thrown away.
        if let message = unavailableSmartModeMessage(of: recording.id) { return .modeUnavailable(message) }
        switch FailedRecordingStore.shared.audio(of: recording.id) {
        case .samples(let samples): return .ready(samples)
        case .lost: return .lost
        case .unreadable: return .unreadable
        }
    }

    /// The samples of a retry that can start, or nil once its failure is on screen.
    func samplesToRetry(_ recording: FailedRecording, after check: RetryCheck) -> [Float]? {
        switch check {
        case .ready(let samples):
            return samples
        case .modeUnavailable(let message):
            failRetry(of: recording, log: "kept recording's Smart Mode unavailable", message: message)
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
        guard !run.isTextOnDisk, FailedRecordingStore.shared.keepText(text, of: id) else { return }
        run.isTextOnDisk = true
        Self.lastResultTextID = FailedRecordingStore.textName(for: id)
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

    /// The trash of a recovered text. Home's last transcription goes with it when it is that
    /// text, which the user has just asked to delete.
    func deleteRecoveredText(_ id: RecoveredText.ID) {
        guard FailedRecordingStore.shared.delete(id), Self.lastResultTextID == id else { return }
        lastResult = nil
    }

    /// "Clear history" empties Home's last transcription, which can be one of the texts it
    /// deletes. Not while a dictation is on its way to the keyboard: until that one is typed,
    /// Home can hold its only copy.
    func forgetLastResult() {
        guard !isDictationOnItsWayToKeyboard else { return }
        lastResult = nil
    }

    /// Report a cold start that failed, from its own task, unless its dictation is over.
    ///
    /// A Stop cancels that task while the model loads. The audio is then the Stop's, which is
    /// still recording its end, loads the model itself and reports a load that really fails.
    /// WHY the task and not the error: a load given up elsewhere also arrives as a
    /// cancellation, and this dictation would end with nothing said.
    func reportFailedColdStart(_ error: Error, session: Int, otherwise message: String) {
        guard !Task.isCancelled, mayReport(session, "cold start failure") else { return }
        handleError(coldStartFailureMessage(for: error, otherwise: message))
        // The keyboard has been told. Released here so the assertion ends on
        // a reported failure exactly as it does on a started engine.
        endColdStartAssertion(reason: "failure-reported")
    }

    /// The sentence for a cold start that failed. The model loads while the user speaks: what
    /// they said so far goes to disk rather than away with `stopFailedCapture`.
    /// - Parameter message: what is said when there is nothing to keep.
    private func coldStartFailureMessage(for error: Error, otherwise message: String) -> String {
        guard audioEngine.isRecording else { return message }
        let run = DictationRun()
        run.samples = audioEngine.collectSamples()
        dictationRun = run
        let kept = failureMessage(for: error, of: run)
        run.isOver = true
        return run.failedRecordingID == nil ? message : kept
    }

    /// Keep the audio of a run that failed, for its "Try again". A retry already has its recording.
    func keepRecording(of run: DictationRun) {
        let seconds = Double(run.samples.count) / 16_000
        guard !run.isRetry, seconds >= minimumRecordingDuration else { return }
        run.failedRecordingID = FailedRecordingStore.shared.keep(run.samples, smartModeID: run.smartModeID)?.id
        PersistentLog.log(.diagnosticProbe(
            component: "FailedRecording", instanceID: "store",
            action: run.failedRecordingID == nil ? "notKept" : "kept", details: "seconds=\(Int(seconds))"))
    }

    /// Keep the audio of a failed run, and return the sentence for its failure.
    ///
    /// A recording with no words in it is not kept: the engine worked, there was nothing to
    /// transcribe, and a retry would say the same.
    /// - Parameter error: nil for a stage that never answered.
    func failureMessage(for error: Error?, of run: DictationRun?) -> String {
        let sentence = error.map(DictationFailureMessage.userFacing(for:)) ?? DictationFailureMessage.unexplainedFailure
        guard let run, sentence != DictationFailureMessage.noWordsDetected else { return sentence }
        keepRecording(of: run)
        // Asked of the store: a retried recording can expire while it is being retried.
        guard FailedRecordingStore.shared.recordings.contains(where: { $0.id == run.failedRecordingID }) else { return sentence }
        // A model that is missing or will not load names what to do about it, which the user
        // needs before any retry. The recording is on Home either way.
        if let speechError = error as? SpeechModelError, !speechError.isLoadAbandoned { return sentence }
        return DictationFailureMessage.recordingKept
    }
}
