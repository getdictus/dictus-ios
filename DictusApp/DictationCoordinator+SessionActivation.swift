// DictusApp/DictationCoordinator+SessionActivation.swift
// A cold start whose audio session refused to activate: retry it, or fail with "tap again" (#775).
//
// WHY a file of its own: DictationCoordinator.swift sits at the file-length budget of #146,
// the same reason `DictationCoordinator+ModelLoad.swift` exists. The engine is passed in
// rather than exposed, and the rest is `mayReport` and the App Group defaults.
import AVFoundation
import Foundation
import UIKit
import DictusCore

extension DictationCoordinator {

    /// Backing store for `isRecoveringAudioSession`. Static because an extension cannot add a
    /// stored property, and the coordinator is a process-wide singleton (`shared`), so one
    /// value per process is one value per coordinator. It lives here rather than as an
    /// `@Published` in the class body because that body sits exactly at its #146 budget.
    private static var recoveringAudioSession = false

    /// A cold start's audio session refused to activate, or the audio server is down, and the
    /// start is recovering it (#853). While it is, the return to the host app holds the
    /// foreground (`returnToHostApp`) and the swipe-back overlay says the microphone is being
    /// prepared. Publishes through `objectWillChange` like an `@Published` would, so the
    /// overlay, which observes the coordinator, redraws on a change.
    var isRecoveringAudioSession: Bool {
        get { Self.recoveringAudioSession }
        set {
            guard newValue != Self.recoveringAudioSession else { return }
            objectWillChange.send()
            Self.recoveringAudioSession = newValue
        }
    }

    /// Permission denial can skip the activation helper. Clear the owning start's hold
    /// before publishing failure, or the host return can miss the failure notification.
    func endMicrophonePreparation() {
        guard preparingMicrophoneFor == dictationGeneration else { return }
        isRecoveringAudioSession = false
        preparingMicrophoneFor = nil
    }

    /// `startDictation`'s own activation, which also says whether a cold start will have to
    /// recover its session (#853).
    ///
    /// Raised here, not only in `activateSessionForColdStart`, because a URL launch first runs
    /// this from `.inactive` and parks the start until `didBecomeActive`. The host return's
    /// 250 ms ceiling lands in between (measured: `via=ceiling` before the retry's own
    /// activation line), so this first refusal is all it has to go on. A warm engine never
    /// recovers: its running engine means the session is up.
    ///
    /// A start `switching` microphones in the background configures its session during the
    /// switch, so it only claims the request here (#1327).
    func activateSessionAtStart(
        engine: UnifiedAudioEngine, microphone: AudioInputPreference, switching: Bool
    ) -> Result<Void, Error> {
        guard !switching else {
            claimMicrophoneSwitch()
            return .success(())
        }
        let activation = Result { try engine.configureAudioSession(for: .dictation, microphone: microphone) }
        // A Bluetooth microphone takes longer to come up than the host return's ceiling, so
        // that start holds the foreground like a recovering one (#1287). The setting and not
        // `usesBluetoothInput`: a start parked while inactive has not switched yet.
        isRecoveringAudioSession = !engine.isEngineRunning
            && (microphone == .bluetooth
                || ForegroundAudioRecoveryPolicy.sessionNeedsRecovery(
                    after: activation, mediaServicesLost: engine.mediaServicesLost,
                    preferredInputPending: engine.preferredInputPending))
        return activation
    }

    /// Get the warm engine ready for `microphone`: stopped if it would record from another
    /// one, unless this start moves it to the Bluetooth microphone from the background
    /// (#1327). A URL start is on its way to the front and never does.
    ///
    /// - Returns: whether the start switches microphones in the background.
    func prepareWarmEngine(
        _ engine: UnifiedAudioEngine, for microphone: AudioInputPreference, fromURL: Bool
    ) -> Bool {
        let switching = microphone.switchesWarmEngineInBackground(
            engineRunning: engine.isEngineRunning,
            inBackground: !fromURL && UIApplication.shared.applicationState == .background,
            isRecording: engine.isRecording,
            onBluetoothInput: engine.usesBluetoothInput && !engine.keepingVoiceNoteEngine)
        if !switching { engine.stopIfAnotherMicrophoneIsChosen(microphone) }
        return switching
    }

    /// Claim the keyboard's request before the switch: it outlasts the 500 ms after which the
    /// keyboard would open DictusApp.
    private func claimMicrophoneSwitch() {
        if dictationOrigin == .keyboard { MicrophoneSwitchClaim.claim(in: defaults) }
    }

    /// Start recording on the warm engine, moving it to the Bluetooth microphone first when
    /// `switching`. A refused switch gives a keyboard request back to the keyboard, which then
    /// opens DictusApp, the start this replaces; any other origin gets the error.
    ///
    /// - Returns: `true` once recording, `false` to drop the start silently.
    func startRecordingOnWarmEngine(
        _ engine: UnifiedAudioEngine, microphone: AudioInputPreference, switching: Bool, session: Int
    ) async throws -> Bool {
        guard switching else {
            try engine.startRecording(microphone: microphone)
            return true
        }
        // Between the two microphones the engine is stopped, and only it keeps the process awake.
        // Its own assertion, not the cold start's: every exit ends it, a cancel included, and
        // it can never end the one a newer start holds.
        let assertion = UIApplication.shared.beginBackgroundTask(withName: "dictus.microphoneSwitch")
        defer { UIApplication.shared.endBackgroundTask(assertion) }
        do {
            return try await engine.startRecordingOnBluetoothInBackground(
                ownsSession: { self.preparingMicrophoneFor == session && self.dictationGeneration == session },
                mayRecord: {
                    // The engine is released, so the URL start finds it dead and sends the
                    // user back to their app (#567).
                    if self.dictationOrigin == .keyboard, MicrophoneSwitchClaim.isOvertaken(in: self.defaults) {
                        throw MicrophoneSwitchOvertakenError()
                    }
                })
        } catch {
            guard dictationOrigin == .keyboard, dictationGeneration == session else { throw error }
            PersistentLog.log(.dictationDeferred(reason: error is MicrophoneSwitchOvertakenError
                ? "background microphone switch overtaken, keyboard is opening Dictus"
                : "background microphone switch refused, keyboard opens Dictus"))
            MicrophoneSwitchClaim.end(in: defaults)
            return false
        }
    }

    /// Make sure the audio session is active before a cold start reaches the engine.
    ///
    /// The rule is `AudioSessionActivationPolicy` and the loop is `AudioSessionActivationRun`,
    /// both in DictusCore where they are tested; this hands them the engine, the session
    /// generation and the keyboard's status. A start whose first activation worked returns at
    /// once and logs nothing extra.
    ///
    /// - Parameters:
    ///   - firstActivation: how `configureAudioSession()` went in `startDictation`.
    ///   - engine: the coordinator's engine, which owns the session and its loss flag.
    ///   - session: the dictation's generation, so an abandoned start stops retrying.
    ///   - origin: a keyboard start is only resumed after a media-services reset while the
    ///     keyboard still shows `requested`; past that, nobody is waiting for it.
    /// - Returns: `true` to go on and start the engine, `false` to drop the start silently
    ///   (the session was abandoned or its task cancelled, or the keyboard stopped waiting).
    /// - Throws: the last activation error when the policy gives up, so the caller's catch
    ///   logs it and shows "Dictation could not start. Tap the microphone again." Also
    ///   `ColdStartOutsideForegroundError`, with the same sentence, when the session came back
    ///   only after DictusApp had left the foreground (#853).
    func activateSessionForColdStart(
        after firstActivation: Result<Void, Error>,
        engine: UnifiedAudioEngine,
        session: Int,
        origin: DictationOrigin,
        microphone: AudioInputPreference
    ) async throws -> Bool {
        // Whatever happens below, the recovery is over when this returns (#853). Cleared
        // before the caller's catch reports a failure, and on an abandoned start too.
        var prepared = false
        defer {
            if preparingMicrophoneFor == session {
                isRecoveringAudioSession = false
                if !prepared && engine.sessionConfigured && !engine.isEngineRunning && !engine.isRecording {
                    engine.deactivateSession()
                }
            }
        }

        // The cold start's own abandonment check, moved in here so the coordinator's class
        // body stays inside its #146 length budget.
        guard mayReport(session, "cold start") else { return false }

        // A route change can finish during the permission await or begin after activation.
        // Keep the hold through the final foreground check even once the port is ready.
        let needsRecovery = isRecoveringAudioSession || engine.usesBluetoothInput
            || ForegroundAudioRecoveryPolicy.sessionNeedsRecovery(
                after: firstActivation, mediaServicesLost: engine.mediaServicesLost,
                preferredInputPending: engine.preferredInputPending)
        isRecoveringAudioSession = needsRecovery
        // A recovering start can wait seconds for the audio server, and with a host that has no
        // return scheme the user swipes back during that wait (#899). Without an assertion iOS
        // suspends DictusApp mid-wait, and the keyboard sat on `requested` until the user gave
        // up. Held, the run reaches its end in the background, where #853 refuses the engine
        // with "tap again". The cold-start task's `defer` releases it, like a #311 start's.
        if needsRecovery { beginColdStartAssertion() }

        let run = AudioSessionActivationRun(
            activate: { try engine.configureAudioSession(for: .dictation, microphone: microphone) },
            mediaServicesLost: { engine.mediaServicesLost },
            mediaServicesResetCount: { engine.mediaServicesResetCount },
            sleep: { await self.sleepUnlessCancelled(milliseconds: $0) },
            isStillWanted: { self.mayReport(session, $0) },
            reasonToDropAfterWait: {
                // The keyboard may have given up during the wait.
                let keyboardStatus = self.defaults.string(forKey: SharedKeys.dictationStatus) ?? "nil"
                guard origin == .keyboard && keyboardStatus != DictationStatus.requested.rawValue else { return nil }
                return "keyboardStatus=\(keyboardStatus)"
            },
            keyboardStillWaiting: {
                // #899: a reset that outlasts the wait still gets this start, but only for the
                // keyboard that is still showing it, and only in front: from the background
                // the engine cannot start (#853), so waiting there only delays "tap again".
                origin == .keyboard
                    && self.defaults.string(forKey: SharedKeys.dictationStatus) == DictationStatus.requested.rawValue
                    && UIApplication.shared.applicationState == .active
            },
            log: { self.logActivation($0, $1) }
        )
        guard try await run.run(after: firstActivation) else { return false }
        let input = await engine.waitForRequestedInput()
        guard input != .cancelled, !Task.isCancelled, mayReport(session, "microphone wait") else { return false }

        // The reset can land after DictusApp has left the foreground: a manual swipe during
        // the wait, or a host return that was not held (#853). iOS then refuses
        // `engine.start()` with `2003329396`, measured twice on 2026-10-28, and the start
        // failed on a CoreAudio error the user could do nothing with. Refused here with
        // "tap again" instead, which is what works: the second tap brings the app forward.
        let appState = UIApplication.shared.applicationState.sceneMarker
        guard ForegroundAudioRecoveryPolicy.mayStartEngine(afterRecovery: needsRecovery, appState: appState) else {
            logActivation("engineStartSkipped", "appState=\(appState.rawValue) reason=recoveredOutsideForeground")
            throw ColdStartOutsideForegroundError(appState: appState.rawValue)
        }
        func ownsSession() -> Bool {
            preparingMicrophoneFor == session
        }
        guard try await engine.prepareInputAfterWait(input, microphone: microphone, ownsSession: ownsSession),
              ownsSession(), !Task.isCancelled, dictationGeneration == session else { return false }
        // The user can swipe back while the standby route settles.
        let finalState = UIApplication.shared.applicationState.sceneMarker
        guard ForegroundAudioRecoveryPolicy.mayStartEngine(afterRecovery: needsRecovery, appState: finalState) else {
            throw ColdStartOutsideForegroundError(appState: finalState.rawValue)
        }
        prepared = true
        return true
    }

    /// Sleep, or return `false` when the start's task was cancelled during the pause.
    ///
    /// WHY not `try await Task.sleep` (Titus on PR #777): its `CancellationError` reached the
    /// caller's catch and was logged as `dictationFailed`. A cancel here is the user stopping
    /// or a newer start replacing this one, so it is logged as a cancel and the start is
    /// dropped silently, like any other abandoned one, before it can reach the engine.
    private func sleepUnlessCancelled(milliseconds: Int) async -> Bool {
        try? await Task.sleep(nanoseconds: UInt64(milliseconds) * 1_000_000)
        guard Task.isCancelled else { return true }
        logActivation("sessionActivationCancelled", "duringSleepMs=\(milliseconds)")
        return false
    }

    private func logActivation(_ action: String, _ details: String) {
        PersistentLog.log(.diagnosticProbe(
            component: "DictationCoordinator",
            instanceID: "coldStart",
            action: action,
            details: details
        ))
    }
}

/// A cold start whose audio session recovered after DictusApp left the foreground, so
/// `engine.start()` was not attempted (#853). Thrown into the cold start's own catch, which
/// logs it and reports it through `DictationFailureMessage` like any other failure.
struct ColdStartOutsideForegroundError: DiagnosableError {
    /// `active`, `inactive` or `background`, as `AppScenePhaseMarker` spells it.
    let appState: String

    /// The #311 sentence, deliberately: from the user's side this is the same event, a cold
    /// start that could not run because the app was no longer in front. The microphone is
    /// not missing, and the second tap works.
    var errorDescription: String? {
        String(localized: "Dictation could not start. Tap the microphone again.")
    }

    var diagnosticDescription: String {
        "audio session recovered with the app \(appState), engine.start not attempted (#853)"
    }
}

extension UIApplication.State {
    /// This state as the log and `ForegroundAudioRecoveryPolicy` spell it (#853).
    var sceneMarker: AppScenePhaseMarker {
        switch self {
        case .active: return .active
        case .inactive: return .inactive
        case .background: return .background
        @unknown default: return .unknown
        }
    }
}

#if DEBUG
/// DEBUG builds only: refuses every audio session activation with `'msrv'` for a while after
/// the first one of the process, so a simulator, whose audio server never resets, can show
/// the #853 path (the held host return and "Preparing the microphone…").
///
/// Off unless the key is set, on the device under test:
/// `xcrun simctl spawn <udid> defaults write com.pivi.dictus debugSimulateAudioServerResetMs -int 2500`.
/// 2500 ms outlasts the activation retry (250 ms) and ends inside the reset wait (3 s), so
/// the activation after the wait works, as it did on the 2026-10-28 device capture. Turn it
/// off with `defaults delete com.pivi.dictus debugSimulateAudioServerResetMs`.
///
/// #899: a second key, `debugSimulateAudioServerResetPostMs`, also posts
/// `mediaServicesWereResetNotification` that long after the first activation, so the late
/// reset can be shown: a window and a post at 6000 ms outlast the 3 s reset wait and land in
/// the late-reset wait.
enum SimulatedAudioServerReset {
    private static let defaultsKey = "debugSimulateAudioServerResetMs"
    private static let postResetKey = "debugSimulateAudioServerResetPostMs"
    private static var firstActivation: Date?

    static func throwWhileActive() throws {
        let windowMs = UserDefaults.standard.integer(forKey: defaultsKey)
        guard windowMs > 0 else { return }
        let start = firstActivation ?? Date()
        if firstActivation == nil {
            let postMs = UserDefaults.standard.integer(forKey: postResetKey)
            if postMs > 0 {
                DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(postMs)) {
                    NotificationCenter.default.post(
                        name: AVAudioSession.mediaServicesWereResetNotification,
                        object: AVAudioSession.sharedInstance())
                }
            }
        }
        firstActivation = start
        guard Date().timeIntervalSince(start) * 1000 < Double(windowMs) else { return }
        // 'msrv', what `setCategory` threw on device while the audio server was going down.
        throw NSError(domain: NSOSStatusErrorDomain, code: 1_836_282_486)
    }
}
#endif

/// The keyboard opened DictusApp before the switch to the Bluetooth microphone finished (#1327).
/// Never shown: the start the URL brings replaces the one that throws it.
private struct MicrophoneSwitchOvertakenError: Error {}
