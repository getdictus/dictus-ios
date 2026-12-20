// DictusCore/Sources/DictusCore/LogEvent.swift
// Structured logging API with privacy-safe typed events.
// Callers log via enum cases with typed parameters -- no free-text strings.

import Foundation

// MARK: - LogLevel

/// Log severity levels for structured logging.
/// 5 levels: debug (internal details), info (normal operations),
/// notice (an observation that must survive the process), warning (recoverable
/// issues), error (failures).
///
/// WHY `notice` exists (#23). The persistent file log keeps every level, so on
/// disk this changes nothing. The `os.log` mirror is where it matters: `info`
/// entries there are memory-backed and die with the process, and the keyboard
/// extension is killed routinely — a diagnostic read whose only purpose is to be
/// read afterwards has to land on a level the unified log persists. `notice` is
/// the lowest one that does.
public enum LogLevel: String, CaseIterable, Sendable {
    case debug, info, notice, warning, error

    /// Level name padded to 7 characters for aligned log output.
    public var paddedName: String {
        rawValue.uppercased().padding(toLength: 7, withPad: " ", startingAt: 0)
    }
}

// MARK: - Subsystem

/// App subsystems that produce log events.
/// Each subsystem groups related events for filtering and analysis.
public enum Subsystem: String, CaseIterable, Sendable {
    case dictation, audio, transcription, model, keyboard, lifecycle
}

// MARK: - LogEvent

/// Typed log events with structured parameters.
///
/// WHY an enum instead of free-text logging:
/// Privacy by construction -- callers cannot pass arbitrary strings that might
/// contain transcription text or keystrokes. Each case defines exactly what
/// data can be logged. The `keyboardTextInserted` case intentionally has NO
/// content parameter.
///
/// Error string parameters accept framework error descriptions (WhisperKit, Parakeet,
/// AVAudioSession) which are safe to log per user decision.
public enum LogEvent: Sendable {
    // MARK: Dictation
    case dictationStarted(fromURL: Bool, appState: String, engineRunning: Bool)
    case dictationCompleted(durationMs: Int)
    case dictationFailed(error: String)
    case dictationDeferred(reason: String)
    /// Issue #261: an active dictation status was found in the App Group with no
    /// live process behind it, and was cleared. `heartbeatAgeMs` is -1 when the
    /// heartbeat key was absent, which is how the app-side launch audit reports it
    /// (a fresh process owns no session by construction, so it needs no heartbeat
    /// to reach its verdict).
    case dictationStateReconciled(source: String, staleStatus: String, heartbeatAgeMs: Int)
    /// An audio interruption reached an active dictation (#851). `samples` is the audio
    /// the engine held at that moment (16 kHz), and `decision` what was done with it.
    case recordingInterrupted(status: String, samples: Int, decision: InterruptedDictationDecision)

    // MARK: Audio
    case audioEngineStarted
    case audioEngineStopped
    /// The session is active. `microphone` is the user's choice and `requestedInput` the port
    /// asked of iOS for it, `none` when the choice is left to iOS; `route` is the input in use
    /// at that moment, which can still change while a Bluetooth link comes up (#1287).
    case audioSessionConfigured(category: String, purpose: String, microphone: String,
                                requestedInput: String, route: String)
    case audioSessionFailed(error: String)
    /// `setCategory` or `setActive(true)` threw while activating the audio session (#775).
    /// `status` is `code` with its four-character code when it spells one (`'!int'`,
    /// `'msrv'`). `context` is the session state at the throw: the loss flag and the route.
    case audioSessionActivationFailed(step: String, domain: String, code: Int, status: String,
                                      errorDescription: String, context: String)
    case audioInterruptionBegan(reason: String)
    case audioInterruptionEnded(shouldResume: Bool, restored: Bool)
    case audioRouteChanged(reason: String, details: String)
    /// The audio server died (`mediaServicesWereLostNotification`, #775). Its reset follows.
    case audioMediaServicesLost
    case audioMediaServicesReset
    /// The warm engine and its session were torn down. `reason` names the path:
    /// `idleTimeout`, `wallClockBackstop`, or `immediately-<what ended>` (#380).
    case warmStateReleased(idleSeconds: Int, reason: String)
    /// The engine went warm-idle and the inactivity timeout was applied (#380): the user's
    /// option, and the timer actually armed (`none` for Unlimited). This is the line that
    /// proves, in a device log, which timeout a release was measured against.
    case idleReleaseArmed(option: String, timerSeconds: Int?, context: String)
    case warmStateRestored(context: String)
    /// The value `AVAudioSession` actually reports for
    /// `allowHapticsAndSystemSoundsDuringRecording` after a session transition
    /// (#293). `allowed=false` while the session is active is the bug itself:
    /// iOS then mutes system haptics device-wide, on every keyboard including
    /// Apple's, for as long as we hold the session. Emitted on every path that
    /// activates or tears down the session so a regression shows up in the log
    /// instead of being inferred from timing.
    case audioHapticsAllowance(context: String, allowed: Bool)
    /// `setAllowHapticsAndSystemSoundsDuringRecording` threw. Before #293 this
    /// call site was a bare `try?`, so a failure was indistinguishable from a
    /// success.
    case audioHapticsAllowanceFailed(context: String, error: String)
    /// `AVAudioApplication.setInputMuted` changed the app's input mute (#430). Muted is the
    /// warm-idle state, the one that no longer shows the orange indicator; every dictation
    /// start must log `muted=false` before it records.
    case audioInputMuted(context: String, muted: Bool)
    /// `setInputMuted` threw. On a start this fails the dictation rather than record silence.
    case audioInputMuteFailed(context: String, muted: Bool, error: String)

    // MARK: Transcription
    case transcriptionStarted(modelName: String)
    /// `confidence` is the engine's own score for the transcript it returned, when it
    /// has one (#554). Only Parakeet does: FluidAudio's mean token probability. Whisper
    /// has no comparable figure and passes `nil`, which prints no field at all rather
    /// than a placeholder a reader could mistake for a measurement.
    ///
    /// WHY it is logged and nothing reads it: Parakeet v3 drifts into pseudo-English on
    /// pure French, and five runs in #552 put a drifted transcript below ~0.93 and a
    /// clean one above. Five points are an observation, not a threshold; this field is
    /// how real dictations turn it into a distribution.
    ///
    /// `language`, `promptId` and `detectedLanguage` are Nemotron's (#558), and nil on every
    /// other engine, which prints no field. `language` is the code the model was forced to
    /// (`auto` for auto-detection), `promptId` the prompt FluidAudio resolved it to — the
    /// only way to see that an unknown code silently fell back to auto — and
    /// `detectedLanguage` the language tag the decoder emitted, when it emitted one. They are
    /// what the #558 device tests read to tell a forced French run from a drifting one.
    ///
    /// `retry` is Parakeet's drift retry (#623): `retrySpans=`, `retryWins=`, `retryMs=`.
    /// Present on every Parakeet dictation, `retrySpans=0` included, because a clean
    /// dictation showing zero spans is exactly what its device validation reads. Nil on the
    /// other engines, which prints no field. `confidence` stays the FIRST pass's score, so it
    /// remains comparable with every line logged since #554.
    case transcriptionCompleted(durationMs: Int, wordCount: Int, confidence: Float?, language: String? = nil, promptId: Int? = nil, detectedLanguage: String? = nil, retry: DriftRetryStats? = nil)
    /// One span the drift retry replaced (#861): where it sits in the audio, in ms from the
    /// start of the engine call, and its text before and after. **The one transcription
    /// line that carries transcript text**, and only the replaced span's, and only in a
    /// test build (`channel` `.testBuild`: Debug, TestFlight): without it a log says a
    /// retry won but not what it wrote, so a guardrail refusal downstream cannot be traced
    /// back to it. The App Store build writes the two lengths in characters instead.
    /// `channel` defaults to `.appStore`, the side that writes no text. Spans the first
    /// pass kept log nothing.
    case driftRetrySpanReplaced(startMs: Int, endMs: Int, before: String, after: String,
                                channel: BuildChannel = .appStore)
    case transcriptionFailed(error: String)
    case recordingTooShort(durationMs: Int)
    case transcriptionPerformance(modelName: String, audioDurationMs: Int, transcriptionDurationMs: Int, peakMemoryMB: Int)

    // MARK: Model
    case modelDownloadStarted(name: String, sizeMB: Int)
    /// The transfer is finished and every file is published on disk, for every engine
    /// (#693). It does NOT mean the model is usable: the Core ML compile that follows is
    /// bracketed by `modelPrewarmStarted` / `modelCompilationCompleted`.
    case modelDownloadCompleted(name: String)
    case modelDownloadFailed(name: String, error: String)
    case modelSelected(name: String)
    case modelCompilationStarted(name: String)
    case modelCompilationCompleted(name: String, durationMs: Int)
    case modelDeleted(name: String, engine: String)
    case modelDeleteFailed(name: String, error: String)
    case modelPrewarmStarted(name: String)
    case modelCleanupPerformed(name: String, reason: String)
    case modelPrewarmPeakMemory(modelName: String, peakMB: Int)
    case modelPrewarmTimeout(name: String, timeoutSeconds: Int)
    case modelLoadStateChanged(from: String, to: String, reason: String)
    case modelDownloadProgress(name: String, percent: Int, mbDownloaded: Int, mbTotal: Int)
    case modelDownloadStalled(name: String, path: String, timeoutSeconds: Int, attempt: Int)
    /// The catalogue promised one size and the repository serves another (issue #372).
    /// Emitted once per download, only past the tolerance, so its presence in a log
    /// is itself the signal that a hardcoded size has drifted.
    case modelDownloadSizeMismatch(name: String, catalogMB: Int, actualMB: Int)
    /// A model whose files were already complete on disk was added back to the
    /// downloaded list at launch (issue #433). One line per model, and the
    /// reconciliation runs once per process, so these lines appear only on the
    /// launch that repairs the disagreement and never on a later one. A line here
    /// means a preparation died between its download and its compile — never an
    /// ordinary download in flight.
    case modelReconciledFromDisk(name: String)

    // MARK: Background model transfer (#449)
    // The download is a background `URLSession` that resumes a file at the byte it
    // stopped on, across backgrounding and across process launches. None of that is
    // visible from the outside, so every branch of it says which one it took.
    /// A file's transfer picked up from bytes already on disk instead of from zero.
    /// `source` is `manifest` for a resume within a live download and
    /// `relaunch` for one adopted from a previous process.
    case modelDownloadResumed(name: String, path: String, offsetMB: Int, totalMB: Int, source: String)
    /// A ranged request was answered in a way that forbids appending. `reason` says
    /// which rule refused it — a `200` that ignored the range, a `Content-Range`
    /// starting somewhere else, a total that changed. This is the line the acceptance
    /// criterion "records why byte-range resume was impossible" asks for.
    case modelDownloadRangeRejected(name: String, path: String, statusCode: Int, reason: String)
    /// One chunk of one file landed. `host` is the CDN that served it, with no query
    /// string: those carry short-lived signatures and belong in no log.
    case modelDownloadChunk(
        name: String,
        path: String,
        index: Int,
        count: Int,
        statusCode: Int,
        host: String,
        validated: Bool
    )
    /// An assembled file failed its size or SHA-256 check and was thrown away rather
    /// than published. Never expected; a line here means a resume appended bytes that
    /// did not belong together, which is the failure every guard on that path exists
    /// to prevent.
    case modelDownloadIntegrityFailed(name: String, path: String, reason: String)
    /// The background session was re-attached after a relaunch. `tasks` is how many
    /// transfers the system handed back, `models` how many manifests were found on
    /// disk. `tasks=0 models=1` is the force-quit shape: iOS cancelled the transfers
    /// and the bytes on disk are what the retry starts from.
    case modelDownloadSessionRestored(tasks: Int, models: Int)
    /// A transfer was parked by the system for want of a network path, while the user
    /// was looking at it, and was reported to them rather than left silent (#492).
    ///
    /// This line is the one whose absence created the issue: a background session
    /// waiting for connectivity delivers no callback at all, so three minutes of
    /// airplane mode produced an empty log under a frozen progress bar. Its presence
    /// says the download stopped because the device had no route — not because the
    /// server was slow and not because the app was backgrounded, both of which the
    /// predicate in `DownloadStallPolicy` excludes before this is emitted.
    case modelDownloadOffline(name: String, path: String, secondsWithoutProgress: Int)
    /// One model download task, as URLSession describes it (#690, #707).
    ///
    /// Logged for every task the background session hands back after a relaunch
    /// (`phase=restore`, `origin=adopted`) and again ten seconds later
    /// (`phase=restore+10s`); and, since #707, for every task `start()` creates, right
    /// after `resume()` (`phase=start`, `origin=new`) and ten seconds later
    /// (`phase=start+10s`). `session` is the session that holds it: `bg` for the
    /// background one, `fg` for the foreground fallback.
    ///
    /// WHY IT EXISTS. After iOS killed Dictus on the Full Access change, the adopted task
    /// delivered nothing for minutes with the app in front and the network up, and no
    /// line said what state it was in. `state` (`running`, `suspended`, `canceling`,
    /// `completed`), `received` (bytes, as the task counts them) and `error` (domain and
    /// code only, `none` when there is none) answer it: a `suspended` task, or a
    /// `running` one whose `received` has not moved in ten seconds, is the wedge. #707
    /// then found the replacement task wedged too, and only `restore()` logged states, so
    /// nothing could say whether it sat `suspended` or `running` with no bytes.
    case modelDownloadTaskState(
        name: String,
        path: String,
        chunk: Int,
        phase: String,
        origin: String,
        session: String,
        state: String,
        receivedBytes: Int64,
        error: String
    )
    /// A background-session task went `secondsWithoutByte` without delivering anything
    /// while the app was in the foreground, and was cancelled so its chunk could be asked
    /// for again on the foreground session (#707, `SilentDownloadTaskWatchdog`). `origin`
    /// says whether the task was adopted from a previous process or created by this one.
    /// A line here means a transfer that would otherwise have frozen the progress bar was
    /// moved, and that the foreground fallback is engaged until the app is backgrounded.
    ///
    /// Replaces #690's `modelDownloadAdoptedTaskSilent`, which watched adopted tasks only.
    case modelDownloadBackgroundTaskSilent(
        name: String,
        path: String,
        chunk: Int,
        origin: String,
        secondsWithoutByte: Int
    )
    /// This process cancelled a download task, and `caller` names the code path that did
    /// it (#690). Every `cancel()` on a model download task goes through a line like this,
    /// so a `-999` with no such line before it was not ours: it came from the system.
    case modelDownloadTaskCancelled(name: String, path: String, chunk: Int, caller: String)
    /// Chunks found durably on disk but never folded into their file were absorbed by
    /// `pump`, with no completion to do it (#732), or refused for the wrong length and
    /// deleted so they are asked for again. `file` is the file's index in the manifest,
    /// `absorbed` the chunk indices appended, `discarded` one `<chunk>:<reason>` per chunk
    /// thrown away. A line here means a process died between a chunk landing and its
    /// append, and the relaunch recovered instead of freezing.
    case modelDownloadOrphanedChunks(
        name: String,
        path: String,
        file: Int,
        absorbed: [Int],
        discarded: [String]
    )

    // MARK: Keyboard
    case keyboardDidAppear
    case keyboardDidDisappear
    case keyboardMicTapped
    case keyboardTextInserted  // No content parameter -- privacy by design

    // MARK: Auto-return to the host app (#23)
    /// The outcome of one cold-start hand-off's attempt to send the user back to the app
    /// they were typing in.
    ///
    /// `hostId` is the resolved bundle identifier, or `unknown` when the keyboard could
    /// not name the host at all. `outcome` is one of:
    ///
    /// - `returned` — the user was sent back;
    /// - `open-failed` — the scheme was known and iOS refused to open it;
    /// - `no-scheme` — a real host with no catalogue entry. **The one worth acting on**:
    ///   this is the project's only report channel for a gap, and the catalogue grows
    ///   from these lines;
    /// - `no-scheme-known` — a host already checked by hand and found to have no way
    ///   back, such as the in-app browser or the share-sheet composer. Logged so the
    ///   hand-off is still accounted for, and kept distinct so it is not mistaken for a
    ///   gap at every triage pass;
    /// - `table-miss` — the host could not be named;
    /// - `skipped-warm` — the hand-off was deliberately not attempted, because the app
    ///   was already warm and never took the foreground away. It exists so a capture can
    ///   tell "not attempted" from "attempted and refused": #567 was a return that never
    ///   ran, and an absent line is indistinguishable from a branch that never executed;
    /// - `tap-…` and `arbiter-…` — the keyboard-side lines, which carry their own
    ///   diagnostics rather than a decision.
    ///
    /// `notice` and not `info`, and this is the case the level was added for: the app is
    /// usually terminated moments after a hand-off — that is what a hand-off *is* — and
    /// an `info` line in the os.log mirror dies with it. This line is the only account of
    /// why a user did or did not land back where they were.
    ///
    /// A bundle identifier names an app, never what was typed into it. `no-scheme` is
    /// also the project's only channel for "this host has no mapping": there is no
    /// analytics here, the debug log is it, and its reader is an agent (#255).
    case hostReturn(hostId: String, outcome: String)

    // MARK: Key auto-repeat (#390)
    // Neither case carries a key or a character. Only backspace auto-repeats, so
    // naming the key would add nothing and would open the door `keyboardTextInserted`
    // keeps shut.
    /// The held-key auto-repeat engaged: the press outlasted the 0.5 s pause and the
    /// first repeated deletion just fired. A plain tap schedules the same timer and
    /// logs nothing, which is what keeps a 1 MB log readable while someone types.
    case keyRepeatStarted
    /// The auto-repeat ended. `ticks` is how many times it fired, `reason` names what
    /// stopped it -- a finger lifting, the keyboard going off screen, the view being
    /// torn down. A `keyRepeatStarted` with no matching stop is a repeat that outlived
    /// its keyboard, which is the whole of #390 and was previously invisible.
    case keyRepeatStopped(ticks: Int, reason: String)
    /// A delete swipe (#609) ended: the finger slid left from backspace and lifted.
    /// `words` is how many words it left deleted, `frozen` whether an edit's mirror check
    /// failed and stopped it (#530). Counts only, never the words.
    case deleteSwipeEnded(words: Int, frozen: Bool)

    // MARK: Swipe typing (#948)
    // Counts and names only, never a word: what the finger wrote is what the user typed.
    /// The keyboard decided whether letter touches may become swipes. `on` is the outcome;
    /// `channel` is the distribution the app recorded (`AppDistribution`, `none` when it
    /// recorded nothing); `reason` names what decided it (`off`, `appStore`, `language`, `on`).
    case swipeTypingConfigured(on: Bool, channel: String, reason: String)
    /// The keyboard read whether the space bar consults the spatial decoder (#1011). `on` is
    /// the effective value (`KeyboardFeatureSettings.isSpatialAutocorrectEffective`),
    /// `channel` as above, `trigger` the moment it was read (`newView`, `viewWillAppear`).
    case spatialAutocorrectConfigured(on: Bool, channel: String, trigger: String)
    /// The keyboard read whether Adaptive touch learns and moves the decoder's key centres
    /// (#1014). `on` is `KeyboardFeatureSettings.isAdaptiveTouchEffective`, read with the
    /// line above; `trigger` as above.
    case adaptiveTouchConfigured(on: Bool, trigger: String)
    /// What Adaptive touch has learned, logged after the line above (#1081): the learning
    /// context's labelled taps and sessions, whether it has a profile and the decoder reads
    /// one, its promotions and its largest centre offset in keycaps with that key
    /// (`AdaptiveTouchStatus.logFields`). Counts and one key name, never a typed letter. Off,
    /// `stored` says what the App Group file holds and `status` summarizes it when it is valid.
    case adaptiveTouchStatus(on: Bool, stored: AdaptiveTouchStatus.Stored, status: AdaptiveTouchStatus?)
    /// The keyboard read whether "Fix the previous word" corrects the word before the one
    /// the space bar commits (#980). `on` is `RetroactiveChoice.isOn` in the keyboard, always
    /// true since the switch left the Experiments menu (Pierre, 2026-12-18), read with
    /// `adaptiveTouchConfigured`; `trigger` as above. Diagnostic for the Adaptive touch /
    /// retro A/B/A measurement, always logged.
    case retroactiveCorrectionConfigured(on: Bool, trigger: String)
    /// One keyboard session's counts, written when the keyboard goes away; none for a session
    /// that counted nothing (`TypingSessionCounters`). Keys, backspaces, corrections applied
    /// and undone, suggestions picked, and the two switches as they acted. Counts only, never
    /// a character, a word or a key name.
    case typingSession(TypingSessionCounters)
    /// A swipe ended. `points` is the stroke's touch count, `decodeMs` how long the decode on
    /// lift took, `readings` how many words it read, `outcome` what went in (`word`,
    /// `slidTap`, `none`, `cancelled`).
    case swipeEnded(points: Int, decodeMs: Double, readings: Int, outcome: String)

    // MARK: Host field policy (#200, #1004, #1127)
    // Trait names and values only, never the field's text: the reason is one of
    // `HostFieldPolicy`'s fixed rule names, `traits` is `HostFieldTraits.logSummary`.
    /// The keyboard changed whether the host field gets autocorrect and suggestions.
    /// `decision` is `HostFieldPolicyTracker.Decision` (`focus`, `adopted`, `kept`): `kept`
    /// means the host turned autocorrection off mid-field and Dictus kept the focus policy.
    case hostFieldPolicyChanged(decision: String, autocorrect: Bool, suggestions: Bool,
                                reason: String, traits: String)

    // MARK: Keyboard status message (#261)
    /// The toolbar message was assigned. `reason` names what asked for it.
    case dictationMessageSet(reason: String, owner: String, visible: Bool)
    /// A live view put that message on screen. One line per view that rendered it,
    /// which is the whole point: iOS keeps several controllers alive, and whether
    /// the one the user is looking at was among them is exactly the open question.
    case dictationMessageDisplayed(rootView: String, controller: String, owner: String, visible: Bool)
    /// The message ended. `displayedCount` is how many views had reported rendering
    /// it over its life, so a single line answers whether anybody could have read it.
    case dictationMessageCleared(reason: String, displayedCount: Int)

    // MARK: User dictionary (#307)
    // Every payload here is an Int, and that is the point: these cases *cannot*
    // carry a learned word. The words themselves live in AutocorrectDebugLog,
    // which does not exist in a Release binary. See that file's header for the
    // split.
    /// A word entered the personal dictionary. `learnedCount` is the size of the
    /// dictionary after the write, so a reader can watch it grow and see where it
    /// stops.
    case userDictionaryWordLearned(learnedCount: Int)
    /// The cap overflowed and entries were dropped (#304). `removed` is how many
    /// this write took out, `learnedCount` the size it settled at.
    case userDictionaryEvicted(removed: Int, learnedCount: Int, cap: Int)
    /// The dictionary was cleared, and how many words that cost.
    case userDictionaryReset(clearedCount: Int)
    /// Entries written before recency existed were stamped on load (#304).
    /// `stamped` is the legacy cohort, `droppedStamps` the timestamps whose word
    /// was no longer learned. This is the line that answers "did the update keep
    /// this install's vocabulary" — the #304 criterion no log could settle.
    case userDictionaryMigrated(stamped: Int, droppedStamps: Int, learnedCount: Int)
    /// Entries unused for `days` were discarded on load (#287). Below the cap this
    /// is the only thing that ever removes an entry, so it is the line that says
    /// a dictionary is being kept honest over time.
    case userDictionaryStaleDiscarded(removed: Int, learnedCount: Int, days: Int)
    /// The one-shot prune of entries the base dictionary already knew (#287).
    /// `removed` is what this install was carrying for nothing; the words
    /// themselves are in the debug log.
    case userDictionaryPruned(removed: Int, learnedCount: Int)

    // MARK: Animation
    case overlayShown(status: String)
    case overlayHidden(status: String)
    case statusChanged(from: String, to: String, source: String)
    /// One step of the path from the keyboard's stop tap to the start of transcription
    /// (#862), in milliseconds since the tap. Both processes write it against the same
    /// tap, read from the App Group; see `StopTimingTrace`.
    case stopTiming(step: String, sinceTapMs: Int, sessionID: String)
    /// The audio a stop kept after its tap (#1085), one line per stop that waited for it.
    /// Named `stopTiming` with `step=postRoll`, so it reads in line with the steps above.
    /// `keptAfterTapMs` is nil when no buffer arrived at all; see `StopPostRoll`.
    case stopPostRoll(keptAfterTapMs: Int?, buffers: Int, ended: String, sessionID: String)
    case watchdogReset(source: String, staleState: String)
    /// The app's stage watchdog fired late, after a suspension, and was armed again
    /// instead of cancelling the dictation (#851).
    case stageWatchdogRearmed(status: String, lateBySeconds: Int, sinceStageStartSeconds: Int)
    /// Issue #60: a path tried to enter .idle while the engine was still capturing.
    case idleInvariantViolation(from: String, engineRunning: Bool)
    case rapidTapRejected

    // MARK: Engine Diagnostics (temporary — remove after debug)
    case engineWarmUpAttempt(context: String)
    case engineWarmUpSuccess(context: String)
    case engineWarmUpFailed(context: String, error: String)
    /// The warm-up left the engine cold on purpose (#715): starting the input with the
    /// record permission not granted would raise the system prompt. Not a failure.
    case engineWarmUpSkipped(context: String, reason: String)
    case engineStateSnapshot(engineRunning: Bool, isRecording: Bool, hasWhisperKit: Bool, sessionConfigured: Bool, allowsHaptics: Bool, context: String)
    case engineCollectResult(sampleCount: Int, engineRunning: Bool)
    case engineDarwinStartReceived(appState: String, engineRunning: Bool)

    // MARK: Waveform Diagnostics
    case waveformAppeared(refreshID: Int, isProcessing: Bool, energyCount: Int, killedState: Bool)
    case waveformDisappeared(refreshID: Int, renderTick: Int)
    /// `maxGapMs` is the worst interval between two display-link callbacks since the
    /// previous heartbeat. It is the frame-cadence evidence #314 asks for, carried by a
    /// line that is already emitted every ~2 s: a per-frame event would be the wrong
    /// trade against a log that is capped at 1 MB and deduplicated (#255).
    case waveformHeartbeat(renderTick: Int, avgLevel: Float, energyCount: Int, maxGapMs: Int)
    case waveformStall(gapMs: Int, renderTick: Int, energyCount: Int)
    case waveformRefreshIDChanged(oldID: Int, newID: Int, status: String)
    case waveformEnergyTransition(fromCount: Int, toCount: Int, status: String)
    case waveformTimelineNotFiring(renderTick: Int, energyCount: Int)
    case diagnosticProbe(component: String, instanceID: String, action: String, details: String)

    // MARK: Overlay Diagnostics
    case overlayBodyEvaluated(status: String, showsOverlay: Bool, energyCount: Int)
    case overlayTimerStarted
    case overlayTimerStopped
    case overlayRecreated(reason: String, status: String)

    // MARK: Onboarding
    case onboardingScenePhaseChanged(phase: String)
    case onboardingKeyboardCheckStarted(modeCount: Int)
    case onboardingKeyboardDetected(identifier: String)
    case onboardingKeyboardNotFound(modeCount: Int)
    case onboardingKeyboardCheckSkipped(reason: String)
    case onboardingKeyboardRetry
    /// The "Check Full Access in Settings" link under "Keyboard detected" opened Settings
    /// (#709). It goes straight to Settings, so no `onboardingChecklist` line (no Picture
    /// in Picture, no audio session) should follow it.
    case onboardingFullAccessLinkOpened
    /// The "Why Full Access?" link on the keyboard step opened its explainer sheet (#704).
    case onboardingFullAccessExplainerOpened
    case onboardingDictusKeyboardActivated
    case onboardingGlobeTutorialTextDetected
    case onboardingGlobeTutorialSkipped
    /// The Apple Intelligence step read the availability (#683). `trigger` is `appear`;
    /// `returnFromBackground` (active after a real trip to the background, typically back
    /// from Settings, or a launch onto the step); `activeFromInactive` (active after a
    /// screenshot, Control Center or Notification Center, which changes nothing on the
    /// page); or `recheck` (the getting-ready screen's quiet re-read). `state` is
    /// `PolishAvailabilityState`'s description, so a device test can tell whether turning
    /// Apple Intelligence on moved it, and to what.
    case onboardingAppleIntelligenceChecked(trigger: String, state: String)
    /// The user left the Apple Intelligence step with *Later* (#683).
    case onboardingAppleIntelligenceDeferred(state: String)
    /// Back on the step with Apple Intelligence not available: the "getting ready" screen
    /// is shown (#683, `AppleIntelligenceStepState`).
    case onboardingAppleIntelligenceSettingUpShown(state: String)
    /// Apple Intelligence read as available on the step. `afterSeconds` is the time since
    /// the last return to the app, -1 when it was found before any return.
    case onboardingAppleIntelligenceBecameAvailable(afterSeconds: Int)
    /// The onboarding's Smart Mode pick wrote the pinned list (#677). `identifiers` is the
    /// list in fan order, comma-separated: what the keyboard's fan should now show.
    case onboardingSmartModesPicked(identifiers: String)
    /// The Smart Mode pick was skipped: nothing written, the fan keeps the seed (#677).
    case onboardingSmartModePickSkipped
    /// The Skip of a feature scene jumped the whole scene sequence (#679, #649 decision 8).
    /// `from` is the step it was tapped on, `to` the step it landed on.
    case onboardingSceneSequenceSkipped(from: String, to: String)
    /// The back control of the onboarding shell was tapped (#700). `from` is the step it
    /// was tapped on, `to` the step it returned to.
    case onboardingWentBack(from: String, to: String)
    /// The "how to stop Dictus" step appeared (#681). `variant` is `island` or `lockScreen`
    /// (`DeviceCapabilities.hasDynamicIsland`), `model` the identifier it was read from, so
    /// a device test can tell which picture a given iPhone was shown, and why.
    case onboardingStopStandbyShown(variant: String, model: String)

    // MARK: Live Activity
    case liveActivityStarted(id: String)
    case liveActivityTransition(from: String, to: String)
    case liveActivityFailed(context: String, error: String)
    case liveActivityEnded(reason: String)
    /// A standby start/recovery attempt returned without creating a new activity.
    /// WHY the two booleans: When the Dynamic Island silently never appears, the
    /// exported log must show BOTH the in-app toggle and the iOS-level
    /// ActivityAuthorizationInfo().areActivitiesEnabled value to tell the causes
    /// apart (issue #233 — the system toggle was the only fully silent path).
    /// WHY activityState: both booleans can read true while the activity the
    /// manager is holding has already been ended by the system. Without the
    /// activity's real state, that failure looks identical to a healthy skip in
    /// an exported log, which is how #257 went unnoticed for 8 hours. nil means
    /// the manager held no activity at all.
    case liveActivityStandbySkipped(reason: String, isEnabled: Bool, activitiesEnabled: Bool, activityState: LiveActivityLiveness?)

    // MARK: Cold Start Diagnostics
    case coldStartURLReceived(isColdStart: Bool, isEngineDead: Bool, hasBeenActive: Bool)
    case coldStartFlagSet(active: Bool, context: String)
    case coldStartRetry(keyboardStatus: String)
    case coldStartDarwinFallback(elapsedMs: Int, status: String)
    /// A cold start was still parked when the app left the foreground, so
    /// `didBecomeActive` was never going to arrive (#311). `action` is the
    /// `ColdStartResolution` that was applied — `dropped`, `report` or `retry` —
    /// or `expired`, which is the background assertion running out with the
    /// request still unresolved. This is the line that makes the failure
    /// self-diagnosing: before it, a stranded dictation left no trace at all
    /// beyond a `dictationDeferred` followed by silence.
    case coldStartStranded(keyboardStatus: String, action: String)
    /// A keyboard cold start whose reset wait ran out kept waiting while the keyboard did,
    /// and the reset landed after `waitedMs` (#899). The activation that follows is the start's
    /// single retry; `failedAttempts` is how many activations had been refused before it.
    case coldStartRetryAfterMediaServicesReset(waitedMs: Int, failedAttempts: Int)

    // MARK: Subscription
    /// `product`, `domain` and `code` are only set by a failed purchase (#842): the
    /// localized text alone is shared by several StoreKit errors and does not say
    /// which product failed. Left `nil`, they add nothing to the message.
    case subscriptionError(action: String, error: String, product: String? = nil, domain: String? = nil, code: Int? = nil)

    // MARK: Log Management
    case logExportCompleted(durationMs: Int, sizeBytes: Int)

    // MARK: Lifecycle
    /// The first line of every DictusApp process.
    ///
    /// The three optional fields say whether the launch happened before first unlock
    /// (#868), where the App Group reads empty and its file cannot be opened:
    /// - `protectedData`: `UIApplication.isProtectedDataAvailable` in `App.init`.
    /// - `activePrewarm`: whether iOS prewarmed the process (`ActivePrewarm` set in its
    ///   environment), the system launch suspected at boot.
    /// - `appGroup`: the `AppGroupDiagnostic` result, `healthy` or `unhealthy`, or
    ///   `deferred` when it waits for protected data; its later result is a
    ///   `diagnosticProbe component=AppGroupDiagnostic` line.
    case appLaunched(
        version: String,
        protectedData: Bool? = nil,
        activePrewarm: Bool? = nil,
        appGroup: String? = nil
    )
    /// The application state one main-loop turn after `didFinishLaunching` (#707), as a
    /// hint at who made the launch.
    ///
    /// HOW TO READ IT. `inactive` means the user made the launch: the scene was already
    /// coming to the foreground. `background` does NOT settle it. iOS's own background
    /// launches read `background`, but so does a user launch that is slow to attach its
    /// scene. Measured on the iOS 27 simulator on 2026-10-12: a `simctl launch` read
    /// `background` with `appDidBecomeActive` 3 s later. On device, a `devicectl process
    /// launch` read `background` and became active in the same second. What decides is
    /// whether `appDidBecomeActive` follows. A launch that never logs it is a background
    /// launch, and `appBackgroundSessionEvents` says whether the download session caused it.
    ///
    /// WHY ITS OWN LINE, AND NOT A FIELD ON `appLaunched` as #707's triage first asked.
    /// Measured on the simulator on 2026-10-11, on both launch kinds:
    /// - in `App.init`, where `appLaunched` is written, `applicationState` reads `active`
    ///   for both;
    /// - in `didFinishLaunching`, it reads `background` for both;
    /// - one turn later is the first point that ever reads differently.
    ///
    /// Writing `appLaunched` that late would let other lines of the new process land
    /// before the line every reader splits a log on.
    case appLaunchState(state: String)
    /// iOS called `application(_:handleEventsForBackgroundURLSession:completionHandler:)`:
    /// it has a background session's events to deliver to this process (#707).
    /// `identifier` is the session's, which is ours unless another component ever adds a
    /// background session. Two launches in #707's second capture never became active, and
    /// without this line nothing could say whether iOS or the user had made them.
    ///
    /// Not a launch kind on its own. Seen on the iOS 27 simulator on 2026-10-11 in three
    /// shapes: a launch iOS made in the background, a suspended process woken in place, and
    /// a launch by the user while events were waiting. Read it with `appLaunchState` and
    /// with whether `appDidBecomeActive` follows.
    case appBackgroundSessionEvents(identifier: String)
    case appDidBecomeActive
    case appWillResignActive
    case appDidEnterBackground
    case appWhisperKitLoaded(modelName: String)
    /// DictusApp asked the system for an App Store rating (#448), in `version`. Only that
    /// it asked: the app cannot know whether the sheet appeared or what the user did.
    case reviewPromptRequested(version: String)
    case deviceCapabilitySnapshot(model: String, ramGB: Int, availableMemoryMB: Int, thermalState: String)

    // MARK: Polish
    /// Issue #315: the polish engine threw. `reason` is the slug the engine gave
    /// its own failure (`PolishFailureReason`) — "rateLimited", "concurrentRequests",
    /// or "other:<Type>" for an error no engine recognised.
    ///
    /// WHY it belongs in this log and not only in the polish debug export: the
    /// export answers "how often, and which reason", but not "what else was the
    /// app doing". A failure that arrives in 4 ms has to be readable against the
    /// dictation timeline right next to it — status transitions, holds, the
    /// insertion — and only this log has all of them on one page.
    ///
    /// `detected` and `mix` are what the transcript was read as, and they are here
    /// because the reason slug alone cannot say whose fault a refusal is (#518).
    /// `unsupportedLanguageOrLocale` arrives byte-identical from two opposite
    /// causes: a language genuinely outside Apple's set (#490 — legitimate, and the
    /// dictation is what it is), and a language squarely inside it that Apple's
    /// classifier misread because of our own prompt (#518 — ours to fix). On iOS 26
    /// the error carries no `languageCode` to tell them apart; the reading we took
    /// before the call does. `cs` + refusal is theirs, `fr` + `fr 1.00` + refusal
    /// is ours.
    ///
    /// Language codes and shares only — the transcript itself never enters this log.
    case polishEngineFailed(reason: String, engine: String, mode: String, engineMs: Int,
                            detected: String, mix: String)

    /// Issue #490: the polish engine was NOT called, because nothing the transcript
    /// was measured to contain is in a language that backend reports it can read.
    ///
    /// Its own line rather than a `polishEngineFailed` with `engineMs=0`, because
    /// nothing failed and nothing was asked. The distinction is the point of the
    /// event: Apple returns `unsupportedLanguageOrLocale` for a language genuinely
    /// outside its set AND for one inside it that its classifier misread (#518), so
    /// a reader who finds this line knows which of the two they are looking at
    /// without inferring it from a latency.
    ///
    /// `detected` and `mix` are the reading the refusal was made on, in the same
    /// shape `polishEngineFailed` prints them, so one grep covers both.
    case polishInputLanguageRefused(engine: String, mode: String,
                                    detected: String, mix: String)

    /// Issue #80: the custom-vocabulary pass ran on a transcript.
    ///
    /// Emitted on **every** dictation, including when the feature is off, because
    /// the question this answers at diagnosis time is "did a correction happen?" —
    /// and a pass that says nothing is indistinguishable from a pass that was never
    /// wired in. #80's device test cost three round trips and an inspection of the
    /// App Group container from the Mac to establish that it was running.
    ///
    /// `enabled` is the entitlement and the toggle together, so "switched off" and
    /// "on but the vocabulary is empty" read differently. **Counters only, never a
    /// term and never a fragment of the transcript**: the persistent log ships in
    /// Release, which is the whole reason `autocorrectDebugLogging` is a separate
    /// DEBUG-only surface.
    case vocabularyApplied(enabled: Bool, entries: Int, replacements: Int, chars: Int)

    /// Issue #315: polish stopped calling its engine for the rest of this process,
    /// after `consecutiveRefusals` `rateLimited` results in a row.
    ///
    /// Emitted once, on the transition. Every dictation after it records
    /// `outcome = engineUnavailable` in the polish debug export, so the count of
    /// what a single outage cost is already answerable there; a line per skipped
    /// call here would only repeat it. What this log has that the export does not
    /// is everything else the app was doing, which is what says whether the user
    /// was told and what the keyboard was showing at the time.
    case polishEngineUnavailable(engine: String, reason: String, consecutiveRefusals: Int)

    /// Issue #361: one step of the raw-text hand-off between the two processes.
    ///
    /// The tail of a dictation now spans DictusApp and DictusKeyboard, and every
    /// interesting failure of it is an *absence* — the keyboard never claimed the
    /// raw, the app never heard that polish finished. An absence is only readable
    /// against the steps that did happen, so each one says what it was and how big
    /// the text was: `handedOff` (app wrote the raw), `claimed` (keyboard took it),
    /// `finished` (keyboard is done, whatever the outcome), `watchdog` (the app gave
    /// up waiting), `recovered` (a keyboard came back to an unclaimed record).
    case polishHandoff(step: String, outcome: String, chars: Int)

    /// Issue #361 decision 7: a finished generation was not typed, because the
    /// keyboard is no longer looking at the field the dictation was claimed from.
    ///
    /// `reason` says which half of the identity test failed — the document changed,
    /// or the host would not name one — and `ageMs` how long the generation took to
    /// come back, which is the measurement that says whether this was routine
    /// controller churn or the forty-four-minute resurrection #357 Q4 found.
    case polishInsertionRefused(reason: String, ageMs: Int)

    /// Issue #361 decisions 10 and 15: a new polish call cancelled one still in
    /// flight and took its place.
    ///
    /// Logged because the serialisation is explicit rather than incidental, and
    /// because a generation can sit suspended for tens of minutes — so "N+1
    /// cancelled N" is a normal event with an abnormal-looking `inflightMs`, and a
    /// reader needs to see both numbers to tell that from a stall.
    case polishCallSuperseded(inflightMs: Int)

    /// Issue #79: a Smart Mode's output was refused, so nothing was inserted.
    ///
    /// **Fail closed is the point of the line.** For the free polish, falling back to
    /// the deterministic floor is invisible and harmless; for a mode it would mean
    /// French sent to an American client, or two minutes of rambling pasted where
    /// three bullets were expected. So a refused mode inserts nothing — and an
    /// insertion that does not happen is an absence, which is only readable against
    /// the reason it did not.
    ///
    /// `outcome` is the `PolishMetrics.Outcome` that refused it (the contract
    /// rejected the output, the engine threw, the input did not fit); `reason` is the
    /// engine's own name for what it threw, or "-".
    ///
    /// `check` names the guardrail on an `outcome=rejectedGuardrail`, and is "-"
    /// otherwise. Without it that outcome logged `reason=-` and nothing else (#580):
    /// a rejection is the one refusal with a knowable cause, and `length`,
    /// `segmentOverlap` and `prefixAlignment` are three different bugs to open.
    case smartModeRefused(mode: String, outcome: String, reason: String, check: String)

    /// Issue #79: a dictation that had a mode armed is running Normal instead.
    ///
    /// The armed mode describes a transformation this build on this device cannot
    /// perform right now: the identifier belongs to no mode this build ships, or
    /// Apple Foundation Models is unavailable. Falling back to Normal is the honest
    /// degradation — failing closed here would leave the user with no text at all
    /// for a setting they made weeks ago.
    ///
    /// `disarmed` says whether the setting itself was cleared. It is only cleared on
    /// a condition that can never lift on its own (ineligible hardware, an OS too
    /// old); a model still downloading is recoverable, and a mode disarmed over it
    /// would be a setting silently lost to a temporary state.
    ///
    /// Since #587 round 4 it also records a mode skipped **by design**: a transcript
    /// shorter than the mode's `minimumInputCharacters`, with the reason
    /// `shortInput chars=<n> floor=<m>` and `disarmed=false`. Same outcome for the user
    /// — Normal instead of the mode, and no notice — for a different cause.
    case smartModeSkipped(mode: String, reason: String, disarmed: Bool)

    /// Issue #648: one Translate call, whatever became of it. Translate runs on Apple's
    /// Translation framework and falls back to Apple FM, and this line is the only
    /// place that says which, and why.
    ///
    /// Emitted on every Translate dictation and on no other. `outcome` is
    /// `translated` (the framework's output was used), `fallback` (Apple FM ran
    /// instead, for `reason`: `noSourceLanguage`, `sameLanguage`, `osBelow26.4`,
    /// `notInstalled`, `deadline8s`, `untranslated` or `error:<cause>`), or `failed`
    /// (the mode produced nothing: `reason=cancelled`, or `deadline<N>s` in DictusApp,
    /// whose budget scales with the input and does not fall back). `chunks` is how
    /// many sentence-aligned chunks were sent to the framework. `status` is
    /// `LanguageAvailability`'s verdict for the pair under the strategy, read before
    /// the call, `-` when the call stopped before reading it. `process` is `KBD` or `APP`, `appState` the
    /// caller's state (`extension` in the keyboard, which has no application state).
    /// Memory is the process's resident footprint in MB, before / peak while the
    /// framework ran / after. Codes, timings and counters only: no text.
    case translateEngineCall(strategy: String, status: String, source: String, target: String,
                             outcome: String, reason: String, chunks: Int, ms: Int, process: String,
                             appState: String, memBeforeMB: Int, memPeakMB: Int, memAfterMB: Int)

    // MARK: - Computed Properties

    /// Log level derived from the event type.
    /// Failures = error, deferred/warnings = warning, starts/completes = info,
    /// stops/internal state = debug.
    public var level: LogLevel {
        switch self {
        // A message nobody rendered is the failure this instrumentation exists to
        // catch (#261), so it is findable by level and not only by reading the count.
        case .dictationMessageCleared(_, let displayedCount):
            return displayedCount == 0 ? .warning : .info

        // Notice at least, the lowest level the unified log persists: this line is read
        // from a device capture taken after the process that wrote it is gone (#732). A
        // chunk refused for its length is the rarer, worse half, so it reads as a warning.
        case .modelDownloadOrphanedChunks(_, _, _, _, let discarded):
            return discarded.isEmpty ? .notice : .warning

        // Errors
        case .dictationFailed, .audioSessionFailed, .audioSessionActivationFailed, .transcriptionFailed,
             .modelDownloadFailed, .modelDeleteFailed,
             .liveActivityFailed, .subscriptionError, .idleInvariantViolation,
             .modelDownloadIntegrityFailed:
            return .error

        // Notice: an observation whose whole point is to be read after the process
        // that made it is gone (#23). Never a normal operation, never a problem.
        case .hostReturn:
            return .notice

        // Warnings
        case .dictationDeferred, .dictationStateReconciled, .recordingInterrupted,
             .watchdogReset, .stageWatchdogRearmed, .engineWarmUpFailed, .recordingTooShort,
             .waveformStall, .waveformTimelineNotFiring,
             .coldStartDarwinFallback, .coldStartStranded, .coldStartRetryAfterMediaServicesReset,
             .modelPrewarmTimeout,
             .audioInterruptionBegan, .audioMediaServicesLost, .audioMediaServicesReset,
             .modelDownloadStalled, .audioHapticsAllowanceFailed, .audioInputMuteFailed,
             .modelDownloadSizeMismatch, .modelDownloadRangeRejected,
             .modelDownloadOffline, .modelDownloadBackgroundTaskSilent:
            return .warning

        // Info (normal operations: starts, completes, selections, configs)
        case .onboardingKeyboardDetected, .onboardingFullAccessLinkOpened, .onboardingFullAccessExplainerOpened,
             .onboardingDictusKeyboardActivated, .onboardingGlobeTutorialTextDetected,
             .onboardingGlobeTutorialSkipped, .onboardingAppleIntelligenceChecked,
             .onboardingAppleIntelligenceDeferred, .onboardingAppleIntelligenceSettingUpShown,
             .onboardingAppleIntelligenceBecameAvailable,
             .onboardingSmartModesPicked, .onboardingSmartModePickSkipped,
             .onboardingSceneSequenceSkipped, .onboardingWentBack, .onboardingStopStandbyShown,
             .dictationStarted, .dictationCompleted,
             .audioEngineStarted, .audioSessionConfigured,
             // Info, not debug like its siblings: it is the one line that says why the
             // engine is cold, and a reader of the log has to find it (#715).
             .engineWarmUpSkipped,
             .transcriptionStarted, .transcriptionCompleted, .driftRetrySpanReplaced,
             .modelDownloadStarted, .modelDownloadCompleted, .modelDownloadProgress,
             .modelSelected, .modelCompilationStarted, .modelCompilationCompleted,
             .modelDeleted, .modelPrewarmStarted, .modelCleanupPerformed,
             .modelReconciledFromDisk,
             .modelDownloadResumed, .modelDownloadSessionRestored,
             // A handful of lines per relaunch and per cancel, never per byte: they are
             // the diagnosis #690 is waiting on, so they must survive a level filter.
             .modelDownloadTaskState, .modelDownloadTaskCancelled,
             .modelPrewarmPeakMemory, .modelLoadStateChanged, .transcriptionPerformance,
             .keyboardDidAppear, .keyboardMicTapped,
             .dictationMessageSet, .dictationMessageDisplayed,
             .appLaunched, .appLaunchState, .appBackgroundSessionEvents, .appWhisperKitLoaded,
             .reviewPromptRequested,
             .logExportCompleted,
             .deviceCapabilitySnapshot,
             .liveActivityStarted, .liveActivityTransition, .liveActivityEnded,
             .liveActivityStandbySkipped,
             .coldStartURLReceived, .coldStartFlagSet, .coldStartRetry,
             .overlayShown, .overlayHidden, .statusChanged, .stopTiming, .stopPostRoll,
             .waveformAppeared, .waveformDisappeared, .waveformRefreshIDChanged,
             .waveformEnergyTransition, .overlayBodyEvaluated, .overlayRecreated,
             .audioInterruptionEnded, .audioRouteChanged,
             .warmStateReleased, .idleReleaseArmed, .warmStateRestored, .audioHapticsAllowance, .audioInputMuted,
             .userDictionaryEvicted, .userDictionaryReset, .userDictionaryMigrated,
             .userDictionaryStaleDiscarded, .userDictionaryPruned,
             .hostFieldPolicyChanged:
            return .info

        // Debug (internal state transitions)
        case .onboardingScenePhaseChanged, .onboardingKeyboardCheckStarted,
             .onboardingKeyboardNotFound, .onboardingKeyboardCheckSkipped,
             .onboardingKeyboardRetry,
             .audioEngineStopped,
             .keyboardDidDisappear, .keyboardTextInserted,
             .keyRepeatStarted, .keyRepeatStopped, .deleteSwipeEnded,
             .swipeTypingConfigured, .spatialAutocorrectConfigured, .adaptiveTouchConfigured, .adaptiveTouchStatus, .swipeEnded,
             .retroactiveCorrectionConfigured, .typingSession,
             .appDidBecomeActive, .appWillResignActive, .appDidEnterBackground,
             .rapidTapRejected,
             .engineWarmUpAttempt, .engineWarmUpSuccess,
             .engineStateSnapshot, .engineCollectResult, .engineDarwinStartReceived,
             .waveformHeartbeat, .overlayTimerStarted, .overlayTimerStopped,
             .diagnosticProbe,
             // One line per 32 MB chunk: ~14 for the biggest model, which is the
             // grain a reader needs to see a resume land and still fits a 1 MB log.
             .modelDownloadChunk,
             // Debug, not info: one line per newly learned word is the finest grain
             // in this group. The eviction and reset lines are the ones a reader
             // scans for.
             .userDictionaryWordLearned:
            return .debug

        // Warning, not error: the user still gets their text (the deterministic
        // floor), only the polish is lost — but silently, which is the failure
        // worth finding in a log (#315).
        //
        // The same level for the unavailable transition, and for the same reason:
        // an enabled feature has stopped running. It is the more serious of the
        // two — it holds for the rest of the process — but not an error either,
        // because nothing broke and no text was lost.
        case .polishEngineFailed, .polishEngineUnavailable:
            return .warning

        // Info: the hand-off steps describe a dictation working as designed, and
        // the refusal is the guard doing its job rather than something going wrong.
        // A superseded call is likewise the documented behaviour of decision 15.
        // The pre-flight refusal joins them (#490): the check declining a call the
        // backend was going to refuse anyway is the guard working, not a fault. So
        // does the vocabulary pass (#80), which reports on every dictation whether
        // or not it had anything to do.
        case .polishHandoff, .polishInsertionRefused, .polishCallSuperseded,
             .polishInputLanguageRefused, .vocabularyApplied:
            return .info

        // Warning: a Smart Mode that refused its own output cost the user a
        // dictation they asked to be transformed, and one that was skipped ran a
        // dictation as Normal that the user had armed. Neither is an error -- both
        // are the design holding -- but both are the kind of thing a reader scanning
        // a capture for "why did nothing happen" needs to see.
        case .smartModeRefused, .smartModeSkipped:
            return .warning

        // Notice: a Translate report is triaged from these lines after the keyboard
        // process is gone, and `notice` is the lowest level the unified log persists.
        case .translateEngineCall:
            return .notice
        }
    }

    /// Formatted key=value parameters from associated values.
    /// Returns empty string for events with no associated values.
    public var message: String {
        switch self {
        // Dictation
        case .dictationStarted(let fromURL, let appState, let engineRunning):
            return "fromURL=\(fromURL) appState=\(appState) engineRunning=\(engineRunning)"
        case .dictationCompleted(let durationMs):
            return "duration=\(durationMs)ms"
        case .dictationFailed(let error):
            return "error=\(error)"
        case .dictationDeferred(let reason):
            return "reason=\(reason)"
        case .dictationStateReconciled(let source, let staleStatus, let heartbeatAgeMs):
            return "source=\(source) staleStatus=\(staleStatus) heartbeatAgeMs=\(heartbeatAgeMs)"
        case .recordingInterrupted(let status, let samples, let decision):
            let seconds = String(format: "%.2f", Double(samples) / 16000.0)
            return "status=\(status) samples=\(samples) seconds=\(seconds) decision=\(decision.rawValue)"

        // Audio
        case .audioEngineStarted, .audioEngineStopped:
            return ""
        case .audioSessionConfigured(let category, let purpose, let microphone, let requestedInput, let route):
            return "category=\(category) purpose=\(purpose) microphone=\(microphone) "
                + "requestedInput=\(requestedInput) route=\(route)"
        case .audioSessionFailed(let error):
            return "error=\(error)"
        case .audioSessionActivationFailed(let step, let domain, let code, let status, let errorDescription, let context):
            return "step=\(step) domain=\(domain) code=\(code) status=\(status) "
                + "description=\"\(errorDescription)\" \(context)"
        case .audioInterruptionBegan(let reason):
            return "reason=\(reason)"
        case .audioInterruptionEnded(let shouldResume, let restored):
            return "shouldResume=\(shouldResume) restored=\(restored)"
        case .audioRouteChanged(let reason, let details):
            return "reason=\(reason) details=\(details)"
        case .audioMediaServicesLost, .audioMediaServicesReset:
            return ""
        case .warmStateReleased(let idleSeconds, let reason):
            return "idleSeconds=\(idleSeconds) reason=\(reason)"
        case .idleReleaseArmed(let option, let timerSeconds, let context):
            return "option=\(option) timerSeconds=\(timerSeconds.map(String.init) ?? "none") context=\(context)"
        case .warmStateRestored(let context):
            return "context=\(context)"
        case .audioHapticsAllowance(let context, let allowed):
            return "context=\(context) allowed=\(allowed)"
        case .audioHapticsAllowanceFailed(let context, let error):
            return "context=\(context) error=\(error)"
        case .audioInputMuted(let context, let muted):
            return "context=\(context) muted=\(muted)"
        case .audioInputMuteFailed(let context, let muted, let error):
            return "context=\(context) muted=\(muted) error=\(error)"

        // Transcription
        case .transcriptionStarted(let modelName):
            return "model=\(modelName)"
        case .transcriptionCompleted(let durationMs, let wordCount, let confidence, let language, let promptId, let detected, let retry):
            // Absent, not zero, when the engine has no score (#554), when it has no
            // language to report (#558), and when it runs no drift retry (#623).
            let confidenceField = confidence.map { " confidence=\(String(format: "%.3f", $0))" } ?? ""
            let languageFields = [language.map { "language=\($0)" }, promptId.map { "promptId=\($0)" }, detected.map { "detected=\($0)" }]
                .compactMap { $0 }.map { " \($0)" }.joined()
            return "duration=\(durationMs)ms words=\(wordCount)\(confidenceField)\(languageFields)\(retry.map { " \($0.logFields)" } ?? "")"
        case .driftRetrySpanReplaced(let startMs, let endMs, let before, let after, let channel):
            switch channel {
            case .testBuild:
                return "startMs=\(startMs) endMs=\(endMs) before=\"\(before)\" after=\"\(after)\""
            case .appStore:
                return "startMs=\(startMs) endMs=\(endMs) beforeLen=\(before.count) afterLen=\(after.count)"
            }
        case .transcriptionFailed(let error):
            return "error=\(error)"
        case .recordingTooShort(let durationMs):
            return "duration=\(durationMs)ms"

        // Model
        case .modelDownloadStarted(let name, let sizeMB):
            return "name=\(name) size=\(sizeMB)MB"
        case .modelDownloadCompleted(let name):
            return "name=\(name)"
        case .modelDownloadFailed(let name, let error):
            return "name=\(name) error=\(error)"
        case .modelSelected(let name):
            return "name=\(name)"
        case .modelCompilationStarted(let name):
            return "name=\(name)"
        case .modelCompilationCompleted(let name, let durationMs):
            return "name=\(name) duration=\(durationMs)ms"
        case .modelDeleted(let name, let engine):
            return "name=\(name) engine=\(engine)"
        case .modelDeleteFailed(let name, let error):
            return "name=\(name) error=\(error)"
        case .modelPrewarmStarted(let name):
            return "name=\(name)"
        case .modelCleanupPerformed(let name, let reason):
            return "name=\(name) reason=\(reason)"
        case .modelReconciledFromDisk(let name):
            return "name=\(name)"
        case .modelLoadStateChanged(let from, let to, let reason):
            return "from=\(from) to=\(to) reason=\(reason)"
        case .modelDownloadProgress(let name, let percent, let mbDownloaded, let mbTotal):
            return "name=\(name) percent=\(percent) downloaded=\(mbDownloaded)MB total=\(mbTotal)MB"
        case .modelDownloadStalled(let name, let path, let timeoutSeconds, let attempt):
            return "name=\(name) path=\(path) timeout=\(timeoutSeconds)s attempt=\(attempt)"
        case .modelDownloadSizeMismatch(let name, let catalogMB, let actualMB):
            return "name=\(name) catalog=\(catalogMB)MB actual=\(actualMB)MB"
        case .modelDownloadResumed(let name, let path, let offsetMB, let totalMB, let source):
            return "name=\(name) path=\(path) offset=\(offsetMB)MB total=\(totalMB)MB source=\(source)"
        case .modelDownloadRangeRejected(let name, let path, let statusCode, let reason):
            return "name=\(name) path=\(path) status=\(statusCode) reason=\(reason)"
        case .modelDownloadChunk(
            let name, let path, let index, let count, let statusCode, let host, let validated
        ):
            return "name=\(name) path=\(path) chunk=\(index)/\(count) "
                + "status=\(statusCode) host=\(host) validated=\(validated)"
        case .modelDownloadIntegrityFailed(let name, let path, let reason):
            return "name=\(name) path=\(path) reason=\(reason)"
        case .modelDownloadSessionRestored(let tasks, let models):
            return "tasks=\(tasks) models=\(models)"
        case .modelDownloadOffline(let name, let path, let secondsWithoutProgress):
            return "name=\(name) path=\(path) noProgress=\(secondsWithoutProgress)s"
        case .modelDownloadTaskState(
            let name, let path, let chunk, let phase, let origin, let session, let state,
            let receivedBytes, let error
        ):
            return "name=\(name) path=\(path) chunk=\(chunk) phase=\(phase) origin=\(origin) "
                + "session=\(session) state=\(state) received=\(receivedBytes)B error=\(error)"
        case .modelDownloadBackgroundTaskSilent(
            let name, let path, let chunk, let origin, let secondsWithoutByte
        ):
            return "name=\(name) path=\(path) chunk=\(chunk) origin=\(origin) "
                + "noByte=\(secondsWithoutByte)s"
        case .modelDownloadTaskCancelled(let name, let path, let chunk, let caller):
            return "name=\(name) path=\(path) chunk=\(chunk) caller=\(caller)"
        case .modelDownloadOrphanedChunks(let name, let path, let file, let absorbed, let discarded):
            let absorbedList = absorbed.isEmpty ? "none" : absorbed.map(String.init).joined(separator: ",")
            let discardedList = discarded.isEmpty ? "none" : discarded.joined(separator: ",")
            return "name=\(name) path=\(path) file=\(file) absorbed=\(absorbedList) discarded=\(discardedList)"

        // Keyboard (no content parameters -- privacy)
        case .keyboardDidAppear, .keyboardDidDisappear,
             .keyboardMicTapped, .keyboardTextInserted:
            return ""
        case .hostReturn(let hostId, let outcome):
            return "hostId=\(hostId) outcome=\(outcome)"
        case .keyRepeatStarted:
            return ""
        case .keyRepeatStopped(let ticks, let reason):
            return "ticks=\(ticks) reason=\(reason)"
        case .swipeTypingConfigured(let on, let channel, let reason):
            return "on=\(on) channel=\(channel) reason=\(reason)"
        case .spatialAutocorrectConfigured(let on, let channel, let trigger):
            return "on=\(on) channel=\(channel) trigger=\(trigger)"
        case .adaptiveTouchConfigured(let on, let trigger):
            return "on=\(on) trigger=\(trigger)"
        case .adaptiveTouchStatus(let on, let stored, let status):
            let fields = status.map { " " + $0.logFields } ?? ""
            return on ? "on=true\(fields)" : "on=false stored=\(stored.rawValue)\(fields)"
        case .retroactiveCorrectionConfigured(let on, let trigger):
            return "on=\(on) trigger=\(trigger)"
        case .typingSession(let counters):
            return counters.logFields
        case .hostFieldPolicyChanged(let decision, let autocorrect, let suggestions, let reason, let traits):
            return "decision=\(decision) autocorrect=\(autocorrect) suggestions=\(suggestions) "
                + "reason=\"\(reason)\" \(traits)"
        case .swipeEnded(let points, let decodeMs, let readings, let outcome):
            return "points=\(points) decodeMs=\(String(format: "%.2f", decodeMs)) readings=\(readings) outcome=\(outcome)"
        case .deleteSwipeEnded(let words, let frozen):
            return "words=\(words) frozen=\(frozen)"

        // Engine Diagnostics
        case .engineWarmUpAttempt(let context):
            return "context=\(context)"
        case .engineWarmUpSuccess(let context):
            return "context=\(context)"
        case .engineWarmUpFailed(let context, let error):
            return "context=\(context) error=\(error)"
        case .engineWarmUpSkipped(let context, let reason):
            return "context=\(context) reason=\(reason)"
        case .engineStateSnapshot(let engineRunning, let isRecording, let hasWhisperKit, let sessionConfigured, let allowsHaptics, let context):
            return "engineRunning=\(engineRunning) isRecording=\(isRecording) hasWhisperKit=\(hasWhisperKit) sessionConfigured=\(sessionConfigured) allowsHaptics=\(allowsHaptics) context=\(context)"
        case .engineCollectResult(let sampleCount, let engineRunning):
            return "sampleCount=\(sampleCount) engineRunning=\(engineRunning)"
        case .engineDarwinStartReceived(let appState, let engineRunning):
            return "appState=\(appState) engineRunning=\(engineRunning)"

        // Onboarding
        case .onboardingScenePhaseChanged(let phase):
            return "phase=\(phase)"
        case .onboardingKeyboardCheckStarted(let modeCount):
            return "modeCount=\(modeCount)"
        case .onboardingKeyboardDetected(let identifier):
            return "identifier=\(identifier)"
        case .onboardingKeyboardNotFound(let modeCount):
            return "modeCount=\(modeCount)"
        case .onboardingKeyboardCheckSkipped(let reason):
            return "reason=\(reason)"
        case .onboardingKeyboardRetry, .onboardingFullAccessLinkOpened, .onboardingFullAccessExplainerOpened:
            return ""
        case .onboardingDictusKeyboardActivated, .onboardingGlobeTutorialTextDetected,
             .onboardingGlobeTutorialSkipped:
            return ""
        case .onboardingAppleIntelligenceChecked(let trigger, let state):
            return "trigger=\(trigger) state=\(state)"
        case .onboardingAppleIntelligenceDeferred(let state),
             .onboardingAppleIntelligenceSettingUpShown(let state):
            return "state=\(state)"
        case .onboardingAppleIntelligenceBecameAvailable(let afterSeconds):
            return "afterSeconds=\(afterSeconds)"
        case .onboardingSmartModesPicked(let identifiers):
            return "identifiers=\(identifiers)"
        case .onboardingSmartModePickSkipped:
            return ""
        case .onboardingSceneSequenceSkipped(let from, let to),
             .onboardingWentBack(let from, let to):
            return "from=\(from) to=\(to)"
        case .onboardingStopStandbyShown(let variant, let model):
            return "variant=\(variant) model=\(model)"

        // Live Activity
        case .liveActivityStarted(let id):
            return "id=\(id)"
        case .liveActivityTransition(let from, let to):
            return "from=\(from) to=\(to)"
        case .liveActivityFailed(let context, let error):
            return "context=\(context) error=\(error)"
        case .liveActivityEnded(let reason):
            return "reason=\(reason)"
        case .liveActivityStandbySkipped(let reason, let isEnabled, let activitiesEnabled, let activityState):
            return "reason=\(reason) isEnabled=\(isEnabled) areActivitiesEnabled=\(activitiesEnabled) activityState=\(activityState?.rawValue ?? "none")"

        // Lifecycle
        case .appLaunched(let version, let protectedData, let activePrewarm, let appGroup):
            var fields = "version=\(version)"
            if let protectedData { fields += " protectedData=\(protectedData)" }
            if let activePrewarm { fields += " activePrewarm=\(activePrewarm)" }
            if let appGroup { fields += " appGroup=\(appGroup)" }
            return fields
        case .appLaunchState(let state):
            return "state=\(state)"
        case .appBackgroundSessionEvents(let identifier):
            return "identifier=\(identifier)"
        case .appDidBecomeActive, .appWillResignActive, .appDidEnterBackground:
            return ""
        case .appWhisperKitLoaded(let modelName):
            return "model=\(modelName)"
        case .reviewPromptRequested(let version):
            return "version=\(version)"

        // Animation
        case .dictationMessageSet(let reason, let owner, let visible):
            return "reason=\(reason) owner=\(owner) visible=\(visible)"
        case .dictationMessageDisplayed(let rootView, let controller, let owner, let visible):
            return "rootView=\(rootView) controller=\(controller) owner=\(owner) visible=\(visible)"
        case .dictationMessageCleared(let reason, let displayedCount):
            return "reason=\(reason) displayedCount=\(displayedCount)"

        case .overlayShown(let status):
            return "status=\(status)"
        case .overlayHidden(let status):
            return "status=\(status)"
        case .statusChanged(let from, let to, let source):
            return "from=\(from) to=\(to) source=\(source)"
        case .stopTiming(let step, let sinceTapMs, let sessionID):
            return "step=\(step) sinceTapMs=\(sinceTapMs) sessionID=\(sessionID)"
        case .stopPostRoll(let keptAfterTapMs, let buffers, let ended, let sessionID):
            let kept = keptAfterTapMs.map(String.init) ?? "none"
            return "step=postRoll keptAfterTapMs=\(kept) buffers=\(buffers) ended=\(ended) sessionID=\(sessionID)"
        case .watchdogReset(let source, let staleState):
            return "source=\(source) staleState=\(staleState)"
        case .stageWatchdogRearmed(let status, let lateBy, let sinceStart):
            return "status=\(status) lateBySeconds=\(lateBy) sinceStageStart=\(sinceStart)"
        case .idleInvariantViolation(let from, let engineRunning):
            return "from=\(from) engineRunning=\(engineRunning)"
        case .rapidTapRejected:
            return ""

        // Waveform Diagnostics
        case .waveformAppeared(let refreshID, let isProcessing, let energyCount, let killedState):
            return "refreshID=\(refreshID) isProcessing=\(isProcessing) energyCount=\(energyCount) killed=\(killedState)"
        case .waveformDisappeared(let refreshID, let renderTick):
            return "refreshID=\(refreshID) renderTick=\(renderTick)"
        case .waveformHeartbeat(let renderTick, let avgLevel, let energyCount, let maxGapMs):
            return "renderTick=\(renderTick) avgLevel=\(String(format: "%.3f", avgLevel)) energyCount=\(energyCount) maxGapMs=\(maxGapMs)"
        case .waveformStall(let gapMs, let renderTick, let energyCount):
            return "gapMs=\(gapMs) renderTick=\(renderTick) energyCount=\(energyCount)"
        case .waveformRefreshIDChanged(let oldID, let newID, let status):
            return "oldID=\(oldID) newID=\(newID) status=\(status)"
        case .waveformEnergyTransition(let fromCount, let toCount, let status):
            return "fromCount=\(fromCount) toCount=\(toCount) status=\(status)"
        case .waveformTimelineNotFiring(let renderTick, let energyCount):
            return "renderTick=\(renderTick) energyCount=\(energyCount)"
        case .diagnosticProbe(let component, let instanceID, let action, let details):
            return "component=\(component) instanceID=\(instanceID) action=\(action) details=\(details)"

        // Overlay Diagnostics
        case .overlayBodyEvaluated(let status, let showsOverlay, let energyCount):
            return "status=\(status) showsOverlay=\(showsOverlay) energyCount=\(energyCount)"
        case .overlayTimerStarted, .overlayTimerStopped:
            return ""
        case .overlayRecreated(let reason, let status):
            return "reason=\(reason) status=\(status)"

        // Cold Start Diagnostics
        case .coldStartURLReceived(let isColdStart, let isEngineDead, let hasBeenActive):
            return "isColdStart=\(isColdStart) isEngineDead=\(isEngineDead) hasBeenActive=\(hasBeenActive)"
        case .coldStartFlagSet(let active, let context):
            return "active=\(active) context=\(context)"
        case .coldStartRetry(let keyboardStatus):
            return "keyboardStatus=\(keyboardStatus)"
        case .coldStartDarwinFallback(let elapsedMs, let status):
            return "elapsedMs=\(elapsedMs) status=\(status)"
        case .coldStartRetryAfterMediaServicesReset(let waitedMs, let failedAttempts):
            return "waitedMs=\(waitedMs) failedAttempts=\(failedAttempts)"
        case .coldStartStranded(let keyboardStatus, let action):
            return "keyboardStatus=\(keyboardStatus) action=\(action)"

        // Subscription
        case .subscriptionError(let action, let error, let product, let domain, let code):
            return "action=\(action)\(product.map { " product=\($0)" } ?? "") error=\(error)"
                + "\(domain.map { " domain=\($0)" } ?? "")\(code.map { " code=\($0)" } ?? "")"

        // Log Management
        case .logExportCompleted(let durationMs, let sizeBytes):
            return "duration=\(durationMs)ms size=\(sizeBytes)bytes"

        // Phase 37 — Turbo retest & device gating telemetry
        case .transcriptionPerformance(let modelName, let audioDurationMs, let transcriptionDurationMs, let peakMemoryMB):
            return "model=\(modelName) audioMs=\(audioDurationMs) transcribeMs=\(transcriptionDurationMs) peakMB=\(peakMemoryMB)"
        case .modelPrewarmPeakMemory(let modelName, let peakMB):
            return "model=\(modelName) peakMB=\(peakMB)"
        case .modelPrewarmTimeout(let name, let timeoutSeconds):
            return "name=\(name) timeout=\(timeoutSeconds)s"
        case .deviceCapabilitySnapshot(let model, let ramGB, let availableMemoryMB, let thermalState):
            return "model=\(model) ramGB=\(ramGB) availableMB=\(availableMemoryMB) thermal=\(thermalState)"

        // User dictionary (#307)
        case .userDictionaryWordLearned(let learnedCount):
            return "learnedCount=\(learnedCount)"
        case .userDictionaryEvicted(let removed, let learnedCount, let cap):
            return "removed=\(removed) learnedCount=\(learnedCount) cap=\(cap)"
        case .userDictionaryReset(let clearedCount):
            return "clearedCount=\(clearedCount)"
        case .userDictionaryMigrated(let stamped, let droppedStamps, let learnedCount):
            return "stamped=\(stamped) droppedStamps=\(droppedStamps) learnedCount=\(learnedCount)"
        case .userDictionaryStaleDiscarded(let removed, let learnedCount, let days):
            return "removed=\(removed) learnedCount=\(learnedCount) days=\(days)"
        case .userDictionaryPruned(let removed, let learnedCount):
            return "removed=\(removed) learnedCount=\(learnedCount)"

        // Polish (#315)
        case .polishEngineFailed(let reason, let engine, let mode, let engineMs, let detected, let mix):
            return "reason=\(reason) engine=\(engine) mode=\(mode) engineMs=\(engineMs) "
                + "detected=\(detected) mix=\(mix)"
        case .vocabularyApplied(let enabled, let entries, let replacements, let chars):
            return "enabled=\(enabled ? "yes" : "no") entries=\(entries) "
                + "replacements=\(replacements) chars=\(chars)"
        case .polishHandoff(let step, let outcome, let chars):
            return "step=\(step) outcome=\(outcome) chars=\(chars)"
        case .polishInsertionRefused(let reason, let ageMs):
            return "reason=\(reason) ageMs=\(ageMs)"
        case .polishCallSuperseded(let inflightMs):
            return "inflightMs=\(inflightMs)"
        case .smartModeRefused(let mode, let outcome, let reason, let check):
            return "mode=\(mode) outcome=\(outcome) reason=\(reason) check=\(check)"
        case .smartModeSkipped(let mode, let reason, let disarmed):
            return "mode=\(mode) reason=\(reason) disarmed=\(disarmed)"
        case .translateEngineCall(let strategy, let status, let source, let target, let outcome,
                                  let reason, let chunks, let ms, let process, let appState,
                                  let memBeforeMB, let memPeakMB, let memAfterMB):
            return "engine=translation strategy=\(strategy) status=\(status) source=\(source) "
                + "target=\(target) outcome=\(outcome) reason=\(reason) chunks=\(chunks) ms=\(ms) process=\(process) "
                + "appState=\(appState) memMB=\(memBeforeMB)/\(memPeakMB)/\(memAfterMB)"
        case .polishEngineUnavailable(let engine, let reason, let consecutiveRefusals):
            return "engine=\(engine) reason=\(reason) consecutiveRefusals=\(consecutiveRefusals)"
        case .polishInputLanguageRefused(let engine, let mode, let detected, let mix):
            return "engine=\(engine) mode=\(mode) detected=\(detected) mix=\(mix)"
        }
    }

    // MARK: - Formatting

    /// Static ISO8601 formatter -- reused across all calls to avoid allocation overhead.
    /// WHY static: ISO8601DateFormatter is expensive to create. Creating one per log call
    /// causes measurable performance overhead (research pitfall 3).
    private static let isoFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()

    /// Produces the full formatted log line.
    /// Format: `[ISO8601timestamp] LEVEL  [subsystem] eventName param=value ...`
    public func formatted() -> String {
        "[\(Self.timestamp())] " + payload()
    }

    /// The formatted line without its leading timestamp.
    ///
    /// WHY this is split out of `formatted()` (#255): PersistentLog collapses runs
    /// of identical consecutive lines, and two occurrences of the same event a
    /// second apart differ only by their timestamp. The timestamp-free part is
    /// therefore the comparison key, and it has to be produced by the same code
    /// path that produces the written line so the two can never drift.
    func payload() -> String {
        let src = PersistentLog.source
        let params = message
        if params.isEmpty {
            return "\(level.paddedName) [\(subsystem.rawValue)] <\(src)> \(name)"
        }
        return "\(level.paddedName) [\(subsystem.rawValue)] <\(src)> \(name) \(params)"
    }

    /// ISO8601 timestamp for a log line, taken at the moment of the `log()` call
    /// rather than at the moment of the write — the write is queued.
    static func timestamp(for date: Date = Date()) -> String {
        isoFormatter.string(from: date)
    }
}

// The case-name and subsystem tables live in an extension, not the enum body, for the
// reason the keyboard's large types do it: the body is at SwiftLint's `type_body_length`
// budget (650). #648's `translateEngineCall` put it over and moved the names; #851's
// `recordingInterrupted` did again and moved the subsystems. Same file, same tables.
extension LogEvent {
    /// The subsystem this event belongs to, derived from the case.
    public var subsystem: Subsystem {
        switch self {
        case .dictationStarted, .dictationCompleted, .dictationFailed, .dictationDeferred,
             .dictationStateReconciled, .recordingInterrupted:
            return .dictation
        case .audioEngineStarted, .audioEngineStopped, .audioSessionConfigured, .audioSessionFailed,
             .audioSessionActivationFailed, .audioInterruptionBegan, .audioInterruptionEnded, .audioRouteChanged,
             .audioMediaServicesLost, .audioMediaServicesReset, .warmStateReleased, .warmStateRestored,
             .idleReleaseArmed, .audioHapticsAllowance, .audioHapticsAllowanceFailed,
             .audioInputMuted, .audioInputMuteFailed:
            return .audio
        case .transcriptionStarted, .transcriptionCompleted, .driftRetrySpanReplaced, .transcriptionFailed,
             .recordingTooShort, .transcriptionPerformance:
            return .transcription
        case .modelDownloadStarted, .modelDownloadCompleted, .modelDownloadFailed,
             .modelSelected, .modelCompilationStarted, .modelCompilationCompleted,
             .modelDeleted, .modelDeleteFailed, .modelPrewarmStarted, .modelCleanupPerformed,
             .modelPrewarmPeakMemory, .modelPrewarmTimeout, .modelLoadStateChanged,
             .modelDownloadProgress, .modelDownloadStalled, .modelDownloadSizeMismatch,
             .modelReconciledFromDisk,
             .modelDownloadResumed, .modelDownloadRangeRejected, .modelDownloadChunk,
             .modelDownloadIntegrityFailed, .modelDownloadSessionRestored,
             .modelDownloadOffline, .modelDownloadTaskState, .modelDownloadBackgroundTaskSilent,
             .modelDownloadTaskCancelled, .modelDownloadOrphanedChunks:
            return .model
        case .keyboardDidAppear, .keyboardDidDisappear, .keyboardMicTapped, .keyboardTextInserted,
             .hostReturn, .hostFieldPolicyChanged,
             .keyRepeatStarted, .keyRepeatStopped, .deleteSwipeEnded,
             .swipeTypingConfigured, .spatialAutocorrectConfigured, .adaptiveTouchConfigured, .adaptiveTouchStatus, .swipeEnded,
             .retroactiveCorrectionConfigured, .typingSession,
             .overlayShown, .overlayHidden, .rapidTapRejected,
             .dictationMessageSet, .dictationMessageDisplayed, .dictationMessageCleared,
             .waveformAppeared, .waveformDisappeared, .waveformHeartbeat, .waveformStall,
             .waveformRefreshIDChanged, .waveformEnergyTransition, .waveformTimelineNotFiring,
             .overlayBodyEvaluated, .overlayTimerStarted, .overlayTimerStopped, .overlayRecreated,
             .diagnosticProbe,
             .userDictionaryWordLearned, .userDictionaryEvicted, .userDictionaryReset,
             .userDictionaryMigrated, .userDictionaryStaleDiscarded, .userDictionaryPruned:
            return .keyboard
        case .statusChanged, .stopTiming, .stopPostRoll, .watchdogReset, .stageWatchdogRearmed, .idleInvariantViolation:
            return .dictation
        case .engineWarmUpAttempt, .engineWarmUpSuccess, .engineWarmUpFailed,
             .engineWarmUpSkipped,
             .engineStateSnapshot, .engineCollectResult, .engineDarwinStartReceived:
            return .audio
        case .onboardingScenePhaseChanged, .onboardingKeyboardCheckStarted,
             .onboardingKeyboardDetected, .onboardingKeyboardNotFound,
             .onboardingKeyboardCheckSkipped, .onboardingKeyboardRetry,
             .onboardingFullAccessLinkOpened, .onboardingFullAccessExplainerOpened,
             .onboardingDictusKeyboardActivated, .onboardingGlobeTutorialTextDetected,
             .onboardingGlobeTutorialSkipped, .onboardingAppleIntelligenceChecked,
             .onboardingAppleIntelligenceDeferred, .onboardingAppleIntelligenceSettingUpShown,
             .onboardingAppleIntelligenceBecameAvailable,
             .onboardingSmartModesPicked, .onboardingSmartModePickSkipped,
             .onboardingSceneSequenceSkipped, .onboardingWentBack, .onboardingStopStandbyShown:
            return .lifecycle
        case .coldStartURLReceived, .coldStartFlagSet, .coldStartRetry, .coldStartDarwinFallback,
             .coldStartStranded, .coldStartRetryAfterMediaServicesReset:
            return .lifecycle
        case .logExportCompleted:
            return .lifecycle
        case .subscriptionError:
            return .lifecycle
        case .liveActivityStarted, .liveActivityTransition, .liveActivityFailed, .liveActivityEnded,
             .liveActivityStandbySkipped:
            return .lifecycle
        case .appLaunched, .appLaunchState, .appBackgroundSessionEvents, .appDidBecomeActive,
             .appWillResignActive,
             .appDidEnterBackground, .appWhisperKitLoaded, .reviewPromptRequested, .deviceCapabilitySnapshot:
            return .lifecycle
        // Polish is the stage after the STT result and before the App Group
        // write, so it reads with the transcription stream rather than as a
        // subsystem of its own (#315).
        case .polishEngineFailed, .polishEngineUnavailable, .polishHandoff,
             .polishInputLanguageRefused,
             .polishInsertionRefused, .polishCallSuperseded,
             .smartModeRefused, .smartModeSkipped, .vocabularyApplied,
             .translateEngineCall:
            return .transcription
        }
    }

    /// Event name as it appears in the log line (matches the enum case name).
    public var name: String {
        switch self {
        case .dictationStarted: return "dictationStarted"
        case .dictationCompleted: return "dictationCompleted"
        case .dictationFailed: return "dictationFailed"
        case .dictationDeferred: return "dictationDeferred"
        case .dictationStateReconciled: return "dictationStateReconciled"
        case .recordingInterrupted: return "recordingInterrupted"
        case .audioEngineStarted: return "audioEngineStarted"
        case .audioEngineStopped: return "audioEngineStopped"
        case .audioSessionConfigured: return "audioSessionConfigured"
        case .audioSessionFailed: return "audioSessionFailed"
        case .audioSessionActivationFailed: return "audioSessionActivationFailed"
        case .audioInterruptionBegan: return "audioInterruptionBegan"
        case .audioInterruptionEnded: return "audioInterruptionEnded"
        case .audioRouteChanged: return "audioRouteChanged"
        case .audioMediaServicesLost: return "audioMediaServicesLost"
        case .audioMediaServicesReset: return "audioMediaServicesReset"
        case .warmStateReleased: return "warmStateReleased"
        case .idleReleaseArmed: return "idleReleaseArmed"
        case .warmStateRestored: return "warmStateRestored"
        case .audioHapticsAllowance: return "audioHapticsAllowance"
        case .audioHapticsAllowanceFailed: return "audioHapticsAllowanceFailed"
        case .audioInputMuted: return "audioInputMuted"
        case .audioInputMuteFailed: return "audioInputMuteFailed"
        case .transcriptionStarted: return "transcriptionStarted"
        case .transcriptionCompleted: return "transcriptionCompleted"
        case .driftRetrySpanReplaced: return "driftRetrySpanReplaced"
        case .transcriptionFailed: return "transcriptionFailed"
        case .recordingTooShort: return "recordingTooShort"
        case .modelDownloadStarted: return "modelDownloadStarted"
        case .modelDownloadCompleted: return "modelDownloadCompleted"
        case .modelDownloadFailed: return "modelDownloadFailed"
        case .modelSelected: return "modelSelected"
        case .modelCompilationStarted: return "modelCompilationStarted"
        case .modelCompilationCompleted: return "modelCompilationCompleted"
        case .modelDeleted: return "modelDeleted"
        case .modelDeleteFailed: return "modelDeleteFailed"
        case .modelPrewarmStarted: return "modelPrewarmStarted"
        case .modelCleanupPerformed: return "modelCleanupPerformed"
        case .modelReconciledFromDisk: return "modelReconciledFromDisk"
        case .keyboardDidAppear: return "keyboardDidAppear"
        case .keyboardDidDisappear: return "keyboardDidDisappear"
        case .keyboardMicTapped: return "keyboardMicTapped"
        case .hostReturn: return "hostReturn"
        case .dictationMessageSet: return "dictationMessageSet"
        case .dictationMessageDisplayed: return "dictationMessageDisplayed"
        case .dictationMessageCleared: return "dictationMessageCleared"
        case .keyboardTextInserted: return "keyboardTextInserted"
        case .keyRepeatStarted: return "keyRepeatStarted"
        case .keyRepeatStopped: return "keyRepeatStopped"
        case .swipeTypingConfigured: return "swipeTypingConfigured"
        case .spatialAutocorrectConfigured: return "spatialAutocorrectConfigured"
        case .adaptiveTouchConfigured: return "adaptiveTouchConfigured"
        case .adaptiveTouchStatus: return "adaptiveTouchStatus"
        case .retroactiveCorrectionConfigured: return "retroactiveCorrectionConfigured"
        case .typingSession: return "typingSession"
        case .hostFieldPolicyChanged: return "hostFieldPolicyChanged"
        case .swipeEnded: return "swipeEnded"
        case .deleteSwipeEnded: return "deleteSwipeEnded"
        case .engineWarmUpAttempt: return "engineWarmUpAttempt"
        case .engineWarmUpSuccess: return "engineWarmUpSuccess"
        case .engineWarmUpFailed: return "engineWarmUpFailed"
        case .engineWarmUpSkipped: return "engineWarmUpSkipped"
        case .engineStateSnapshot: return "engineStateSnapshot"
        case .engineCollectResult: return "engineCollectResult"
        case .engineDarwinStartReceived: return "engineDarwinStartReceived"
        case .onboardingScenePhaseChanged: return "onboardingScenePhaseChanged"
        case .onboardingKeyboardCheckStarted: return "onboardingKeyboardCheckStarted"
        case .onboardingKeyboardDetected: return "onboardingKeyboardDetected"
        case .onboardingKeyboardNotFound: return "onboardingKeyboardNotFound"
        case .onboardingKeyboardCheckSkipped: return "onboardingKeyboardCheckSkipped"
        case .onboardingKeyboardRetry: return "onboardingKeyboardRetry"
        case .onboardingFullAccessLinkOpened: return "onboardingFullAccessLinkOpened"
        case .onboardingFullAccessExplainerOpened: return "onboardingFullAccessExplainerOpened"
        case .onboardingDictusKeyboardActivated: return "onboardingDictusKeyboardActivated"
        case .onboardingGlobeTutorialTextDetected: return "onboardingGlobeTutorialTextDetected"
        case .onboardingGlobeTutorialSkipped: return "onboardingGlobeTutorialSkipped"
        case .onboardingAppleIntelligenceChecked: return "onboardingAppleIntelligenceChecked"
        case .onboardingAppleIntelligenceDeferred: return "onboardingAppleIntelligenceDeferred"
        case .onboardingAppleIntelligenceSettingUpShown: return "onboardingAppleIntelligenceSettingUpShown"
        case .onboardingAppleIntelligenceBecameAvailable: return "onboardingAppleIntelligenceBecameAvailable"
        case .onboardingSmartModesPicked: return "onboardingSmartModesPicked"
        case .onboardingSmartModePickSkipped: return "onboardingSmartModePickSkipped"
        case .onboardingSceneSequenceSkipped: return "onboardingSceneSequenceSkipped"
        case .onboardingWentBack: return "onboardingWentBack"
        case .onboardingStopStandbyShown: return "onboardingStopStandbyShown"
        case .liveActivityStarted: return "liveActivityStarted"
        case .liveActivityTransition: return "liveActivityTransition"
        case .liveActivityFailed: return "liveActivityFailed"
        case .liveActivityEnded: return "liveActivityEnded"
        case .liveActivityStandbySkipped: return "liveActivityStandbySkipped"
        case .appLaunched: return "appLaunched"
        case .appLaunchState: return "appLaunchState"
        case .appBackgroundSessionEvents: return "appBackgroundSessionEvents"
        case .appDidBecomeActive: return "appDidBecomeActive"
        case .appWillResignActive: return "appWillResignActive"
        case .appDidEnterBackground: return "appDidEnterBackground"
        case .appWhisperKitLoaded: return "appWhisperKitLoaded"
        case .reviewPromptRequested: return "reviewPromptRequested"
        case .overlayShown: return "overlayShown"
        case .overlayHidden: return "overlayHidden"
        case .statusChanged: return "statusChanged"
        case .stopTiming, .stopPostRoll: return "stopTiming"
        case .watchdogReset: return "watchdogReset"
        case .stageWatchdogRearmed: return "stageWatchdogRearmed"
        case .idleInvariantViolation: return "idleInvariantViolation"
        case .rapidTapRejected: return "rapidTapRejected"
        case .waveformAppeared: return "waveformAppeared"
        case .waveformDisappeared: return "waveformDisappeared"
        case .waveformHeartbeat: return "waveformHeartbeat"
        case .waveformStall: return "waveformStall"
        case .waveformRefreshIDChanged: return "waveformRefreshIDChanged"
        case .waveformEnergyTransition: return "waveformEnergyTransition"
        case .waveformTimelineNotFiring: return "waveformTimelineNotFiring"
        case .diagnosticProbe: return "diagnosticProbe"
        case .overlayBodyEvaluated: return "overlayBodyEvaluated"
        case .overlayTimerStarted: return "overlayTimerStarted"
        case .overlayTimerStopped: return "overlayTimerStopped"
        case .overlayRecreated: return "overlayRecreated"
        case .coldStartURLReceived: return "coldStartURLReceived"
        case .coldStartFlagSet: return "coldStartFlagSet"
        case .coldStartRetry: return "coldStartRetry"
        case .coldStartDarwinFallback: return "coldStartDarwinFallback"
        case .coldStartStranded: return "coldStartStranded"
        case .coldStartRetryAfterMediaServicesReset: return "coldStartRetryAfterMediaServicesReset"
        case .subscriptionError: return "subscriptionError"
        case .logExportCompleted: return "logExportCompleted"
        case .transcriptionPerformance: return "transcriptionPerformance"
        case .modelPrewarmPeakMemory: return "modelPrewarmPeakMemory"
        case .modelPrewarmTimeout: return "modelPrewarmTimeout"
        case .deviceCapabilitySnapshot: return "deviceCapabilitySnapshot"
        case .modelLoadStateChanged: return "modelLoadStateChanged"
        case .modelDownloadProgress: return "modelDownloadProgress"
        case .modelDownloadStalled: return "modelDownloadStalled"
        case .modelDownloadSizeMismatch: return "modelDownloadSizeMismatch"
        case .modelDownloadResumed: return "modelDownloadResumed"
        case .modelDownloadRangeRejected: return "modelDownloadRangeRejected"
        case .modelDownloadChunk: return "modelDownloadChunk"
        case .modelDownloadIntegrityFailed: return "modelDownloadIntegrityFailed"
        case .modelDownloadSessionRestored: return "modelDownloadSessionRestored"
        case .modelDownloadOffline: return "modelDownloadOffline"
        case .modelDownloadTaskState: return "modelDownloadTaskState"
        case .modelDownloadBackgroundTaskSilent: return "modelDownloadBackgroundTaskSilent"
        case .modelDownloadTaskCancelled: return "modelDownloadTaskCancelled"
        case .modelDownloadOrphanedChunks: return "modelDownloadOrphanedChunks"
        case .polishEngineFailed: return "polishEngineFailed"
        case .vocabularyApplied: return "vocabularyApplied"
        case .polishEngineUnavailable: return "polishEngineUnavailable"
        case .polishInputLanguageRefused: return "polishInputLanguageRefused"
        case .polishHandoff: return "polishHandoff"
        case .polishInsertionRefused: return "polishInsertionRefused"
        case .polishCallSuperseded: return "polishCallSuperseded"
        case .smartModeRefused: return "smartModeRefused"
        case .smartModeSkipped: return "smartModeSkipped"
        case .translateEngineCall: return "translateEngineCall"
        case .userDictionaryWordLearned: return "userDictionaryWordLearned"
        case .userDictionaryEvicted: return "userDictionaryEvicted"
        case .userDictionaryReset: return "userDictionaryReset"
        case .userDictionaryMigrated: return "userDictionaryMigrated"
        case .userDictionaryStaleDiscarded: return "userDictionaryStaleDiscarded"
        case .userDictionaryPruned: return "userDictionaryPruned"
        }
    }
}
