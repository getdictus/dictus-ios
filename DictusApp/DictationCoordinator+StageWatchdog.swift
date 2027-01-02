// DictusApp/DictationCoordinator+StageWatchdog.swift
// The watchdog that ends a post-recording stage that never hands over (#267), and its
// re-arm after a suspension (#851).
//
// WHY a file of its own: DictationCoordinator.swift sits at the file-length budget of
// #146, the reason `DictationCoordinator+WarmEngineTimeout.swift` exists. Moved from
// there; #851 adds the stage start to `startStageWatchdog` and the two methods at the end.
import Foundation
import UIKit
import DictusCore

/// One stopped dictation, as its failure's log line describes it (#1247). An object per
/// dictation, so a cancelled task that finishes late cannot write over the next one's.
@MainActor
final class DictationRun {
    var stage = DictationFailureStage.beforeTranscription
    /// The model it asked for: the one selected at the stop, so a cancel before the load names
    /// it and not the model still loaded, then the one its load resolves to. A model picked
    /// while it transcribes does not change it.
    var model = ActiveSpeechEngine.current()?.identifier
    /// Its task ended, and with it the need for the samples.
    var isOver = false {
        didSet { if isOver { samples = [] } }
    }
    var wasAbandoned = false {
        didSet { if wasAbandoned { clearNumberWhenClosed = ClearHistory.currentNumber() ?? 0 } }
    }
    /// The clear number when the user closed it, nil while it runs. Its polish can end later: the
    /// journal takes no line from it once the history has been cleared since (#1441).
    private(set) var clearNumberWhenClosed: Int?
    /// What was said, until the run ends: what a failure keeps for a retry (#933).
    var samples: [Float] = []
    /// The kept recording this run retries, or the one its failure left.
    var failedRecordingID: FailedRecording.ID?
    /// It transcribes a kept recording again; nothing was recorded.
    let isRetry: Bool
    /// The text of a retry is on disk, in the history or in `FailedRecordingStore`.
    var isTextOnDisk = false
    /// The Smart Mode the user dictated for, nil for Normal: what a failure keeps with the
    /// audio. The one armed at the stop, then the one the dictation resolved to run.
    var smartModeID: String?

    init(retrying recording: FailedRecording.ID? = nil) {
        failedRecordingID = recording
        isRetry = recording != nil
        smartModeID = recording.map(FailedRecordingStore.smartModeID(of:)) ?? Self.runnableArmedModeID
    }

    /// Nil too for an armed mode this device cannot run now: that dictation would run Normal
    /// (`SmartModeStore.resolveArmedMode`), so its retry must not wait for the mode.
    private static var runnableArmedModeID: String? {
        SmartModeAvailability.forDictation.reason == nil ? SmartModeStore.armedMode?.id : nil
    }
}

extension DictationCoordinator {

    /// Length of the recording being transcribed, read by the transcription watchdog
    /// before A14 (#963). Static because the coordinator is a singleton (`shared`), and
    /// an extension can only add stored properties that way; kept here, not in
    /// DictationCoordinator.swift, which sits at the #146 file-length budget.
    private static var transcriptionAudioSeconds: TimeInterval = 0

    /// DictusApp's heartbeat during a post-recording stage (#1152): armed and disarmed
    /// with the stage watchdog below, because the audio engine that otherwise writes
    /// the heartbeat may be stopped (an interruption, #851) while the stage runs.
    /// Static for the reason `transcriptionAudioSeconds` is.
    private static let stageHeartbeat = StageHeartbeat()

    /// Enters `.transcribing` for a recording of `audioSeconds`, so the stage watchdog
    /// armed by `updateStatus` is sized for it (#963).
    func enterTranscription(audioSeconds: TimeInterval) {
        Self.transcriptionAudioSeconds = audioSeconds
        updateStatus(.transcribing)
    }

    /// How long a post-recording stage may run before it is declared stuck.
    /// Nil for statuses no stage watchdog covers.
    ///
    /// WHY 30s for transcription: WhisperKit transcription of a typical dictation
    /// (<60s audio) should complete in under 10s even on older devices. 30s provides
    /// generous margin while still catching genuinely stuck transcriptions. Before A14,
    /// where Parakeet runs on the CPU, it grows with the recording (#963):
    /// `DeviceCapabilities.transcriptionWatchdogTimeout(audioSeconds:)`.
    ///
    /// WHY 60s for the LLM stage (#267) and not the same 30s: generation time scales
    /// with the output, which is exactly why this stage was split out, and the cost
    /// of firing early is higher here than during transcription -- the transcript
    /// already exists and the recovery below throws it away with the rest of the
    /// session. The number is a last-resort unfreeze, not a latency budget.
    func stageWatchdogTimeout(for status: DictationStatus) -> TimeInterval? {
        switch status {
        case .transcribing:
            let timeout = DeviceCapabilities.current()
                .transcriptionWatchdogTimeout(audioSeconds: Self.transcriptionAudioSeconds)
            // A retry may be here because the transcription ran out of this very time
            // (#933): the same limit would end it the same way. The user asked and is waiting.
            return dictationRun?.isRetry == true ? timeout + Self.transcriptionAudioSeconds : timeout
        case .processing:
            return 60
        case .idle, .requested, .recording, .ready, .failed:
            return nil
        }
    }

    /// Log source for a fired stage watchdog. `appTranscription` is unchanged from
    /// before #267 so log lines written by older builds keep meaning what they meant.
    private func stageWatchdogSource(for status: DictationStatus) -> String {
        status == .processing ? "appProcessing" : "appTranscription"
    }

    /// - Parameter stageStartedAt: when the stage began. Kept across re-arms so
    ///   `StageWatchdogPolicy`'s ceiling counts the whole stage (#851).
    func startStageWatchdog(for status: DictationStatus, stageStartedAt: Date = Date()) {
        stopStageWatchdog()
        guard let timeout = stageWatchdogTimeout(for: status) else { return }
        Self.stageHeartbeat.arm()
        let armedAt = Date()
        stageWatchdog = Timer.scheduledTimer(withTimeInterval: timeout, repeats: false) { [weak self] _ in
            guard let self = self else { return }
            DispatchQueue.main.async {
                guard self.status == status else { return }
                if self.shouldDeferStageWatchdog(for: status) {
                    self.startStageWatchdog(for: status, stageStartedAt: stageStartedAt)
                    return
                }
                if self.rearmStageWatchdogIfSuspended(
                    status, timeout: timeout, armedAt: armedAt, stageStartedAt: stageStartedAt
                ) { return }
                PersistentLog.log(.watchdogReset(
                    source: self.stageWatchdogSource(for: status),
                    staleState: status.rawValue
                ))
                self.endStuckStage()
            }
        }
        stageWatchdogStageStart = stageStartedAt
    }

    /// End a stage that never handed over, and say so (#933).
    ///
    /// It used to end on `cancelDictation()` alone, which writes `idle`: the keyboard
    /// took the overlay down with nothing in the field and nothing on the toolbar,
    /// the "no text and no error" of #933, and the transcript arriving later is
    /// dropped by `mayReport`. The teardown is the same; only the ending changes, to
    /// the failure every other lost dictation already reports, which the keyboard
    /// holds until the user acts.
    func endStuckStage() {
        // `watchdogReset` names the stage, not the model (#1247): said here, before the
        // cancel, so a timed-out dictation carries the model it was waiting on.
        PersistentLog.log(.diagnosticProbe(
            component: "DictationCoordinator", instanceID: status.rawValue,
            action: "stageTimedOut", details: "model=\(failureModelLabel(of: dictationRun))"
        ))
        // Before the cancel too, which abandons the run that holds the audio.
        let message = failureMessage(for: nil, of: dictationRun)
        cancelDictation()
        handleError(message)
    }

    /// The model a failed dictation was using, for its log line (#1247).
    private func failureModelLabel(of run: DictationRun?) -> String {
        DictationFailureStage.modelLabel(
            requested: run?.model, loaded: currentModelName,
            active: defaults.string(forKey: SharedKeys.activeModel))
    }

    /// Log an error a dictation's task ended on, unless another line already says it (#1247):
    /// `TranscriptionService` logs its own, and `logAbandonedDictation` logged the cancellation
    /// of an abandoned run.
    func logFailure(_ error: Error, of run: DictationRun) {
        guard run.stage != .transcription, !(run.wasAbandoned && error is CancellationError) else { return }
        PersistentLog.log(.dictationFailed(error: "stage=\(run.stage.rawValue) model=\(failureModelLabel(of: run)) "
            + DictationFailureMessage.diagnostic(for: error)))
    }

    /// Log the dictation a cancel, an interruption or a new dictation is about to abandon (#1247).
    ///
    /// WHY AT THE TEARDOWN and not in the dictation's task: the task can end without throwing,
    /// on a post-roll that lost its recording or at the abandoned-session guard. Called before
    /// the session is abandoned. A cancel while still recording logs nothing here: no model
    /// was at work.
    func logAbandonedDictation(reason: String) {
        guard let run = dictationRun, !run.isOver, !run.wasAbandoned else { return }
        run.wasAbandoned = true
        PersistentLog.log(.diagnosticProbe(
            component: "DictationCoordinator", instanceID: run.stage.rawValue,
            action: "dictationAbandoned", details: "reason=\(reason) model=\(failureModelLabel(of: run))"
        ))
    }

    func stopStageWatchdog() {
        stageWatchdog?.invalidate()
        stageWatchdog = nil
        Self.stageHeartbeat.disarm()
    }

    /// The stage watchdog fired: re-arm it, and return true, when it fired late because
    /// iOS suspended the app rather than because the stage is stuck (#851).
    private func rearmStageWatchdogIfSuspended(
        _ status: DictationStatus, timeout: TimeInterval, armedAt: Date, stageStartedAt: Date
    ) -> Bool {
        let sinceArm = Date().timeIntervalSince(armedAt)
        let sinceStart = Date().timeIntervalSince(stageStartedAt)
        let decision = StageWatchdogPolicy.decide(
            armedFor: timeout, elapsedSinceArm: sinceArm, elapsedSinceStageStart: sinceStart
        )
        guard decision == .rearm else { return false }
        PersistentLog.log(.stageWatchdogRearmed(
            status: status.rawValue, lateBySeconds: Int(sinceArm - timeout), sinceStageStartSeconds: Int(sinceStart)
        ))
        startStageWatchdog(for: status, stageStartedAt: stageStartedAt)
        return true
    }

    /// Back in the foreground during a stage: give the watchdog its full delay again.
    /// The time the app spent suspended is not time the stage spent stuck. The stage
    /// start is kept, so the ceiling still counts the whole stage.
    func restartStageWatchdogAfterSuspension() {
        guard stageWatchdogTimeout(for: status) != nil else { return }
        startStageWatchdog(for: status, stageStartedAt: stageWatchdogStageStart)
    }
}

#if DEBUG
extension DictationCoordinator {

    private static var injectedFailureApplied = false

    /// `-DictusDebugInjectDictationFailure engineError` (or `stuckTranscription`) on the
    /// launch line plays out the end of a keyboard dictation that failed, for a
    /// simulator run of #933 that records nothing and downloads no model:
    /// `xcrun simctl launch <udid> com.pivi.dictus -DictusDebugInjectDictationFailure engineError`.
    ///
    /// - `engineError`: the transcription threw, as Whisper Turbo does on the iPad Pro M4
    ///   (#931), through the same `handleError` the catch in `stopDictation` calls.
    /// - `stuckTranscription`: a 19 s recording whose transcription never came back,
    ///   ended by the stage watchdog's own ending, `endStuckStage`.
    /// - `slowTranscription`: see `playSlowTranscriptionAfterInterruption` (#1152).
    ///
    /// Debug only: nothing of it is compiled into a TestFlight or App Store build.
    func applyInjectedFailureArgument() {
        let argument = "DictusDebugInjectDictationFailure"
        // Called at every activation: once per launch is the injection.
        guard !Self.injectedFailureApplied,
              let mode = UserDefaults.standard.string(forKey: argument) else { return }
        Self.injectedFailureApplied = true
        PersistentLog.log(.dictationFailed(error: "injected \(mode) (\(argument))"))
        switch mode {
        case "engineError":
            let coreML = NSError(domain: "com.apple.CoreML", code: 0, userInfo: [
                NSLocalizedDescriptionKey: "Unable to compute the asynchronous prediction using ML Program"
            ])
            handleError(DictationFailureMessage.userFacing(for: coreML))
        case "stuckTranscription":
            enterTranscription(audioSeconds: 19)
            endStuckStage()
        case "slowTranscription":
            playSlowTranscriptionAfterInterruption()
        default:
            break
        }
    }

    /// The stage #1152 failed on: a keyboard dictation's transcription that runs 15 s
    /// with the audio engine stopped, as after a Siri or call interruption (#851) with
    /// Whisper Medium. Nothing writes the engine's heartbeat during it, so only the
    /// stage heartbeat can keep the keyboard's 5 s watchdog quiet.
    ///
    /// Eight seconds after launch, to leave time to bring a host app and the Dictus
    /// keyboard back to the front; then a last engine heartbeat and `.transcribing` for 15 s; then the keyboard
    /// hand-off of a fixed sentence. A background task keeps the simulator from
    /// suspending the app meanwhile.
    private func playSlowTranscriptionAfterInterruption() {
        let task = UIApplication.shared.beginBackgroundTask(withName: "DictusDebugSlowTranscription")
        DispatchQueue.main.asyncAfter(deadline: .now() + 8) { [self] in
            // The engine's last beat, written just before the interruption stopped it.
            defaults.set(Date().timeIntervalSince1970, forKey: SharedKeys.recordingHeartbeat)
            enterTranscription(audioSeconds: 19)
            DispatchQueue.main.asyncAfter(deadline: .now() + 15) { [self] in
                defer { UIApplication.shared.endBackgroundTask(task) }
                guard status == .transcribing else { return }
                handOffToKeyboard(
                    transcript: .corrected("Texte arrivé après une transcription lente."),
                    languagePolicy: TranscriptionLanguagePolicy.snapshot(),
                    smartMode: SmartModeStore.resolveArmedMode(),
                    audioDuration: 19,
                    session: -1
                )
            }
        }
    }
}
#endif
