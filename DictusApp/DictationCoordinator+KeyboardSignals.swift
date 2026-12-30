// DictusApp/DictationCoordinator+KeyboardSignals.swift
// The keyboard's stop/cancel signals and the onboarding gate on its start, moved out of
// DictationCoordinator.swift unchanged: that file sits at the `file_length` budget, and
// neither extension reaches a private member.
import DictusCore
import UIKit

// MARK: - Keyboard stop and cancel (#868)

extension DictationCoordinator {

    /// Decide a keyboard stop or cancel, clear its flag when it is acted on, and log it when
    /// it is not acted on, or acted on with the flag reading false.
    ///
    /// WHY BOTH LOG LINES: before #868 an ignored stop left nothing in the log, and twelve
    /// taps in a row read as the app never receiving them. `stopIgnored` / `cancelIgnored`
    /// say a signal arrived and why nothing happened; `…HonoredWithoutFlag` says the App
    /// Group read was stale, which is the evidence a launch before first unlock leaves.
    func mayActOnKeyboardSignal(_ signal: KeyboardSignal, flagKey: String) -> Bool {
        let requested = defaults.bool(forKey: flagKey)
        let decision = KeyboardSignalPolicy.decide(
            signal, flagRequested: requested, status: status,
            cancelledRequestID: KeyboardDictationRequest.cancelledRequestID(in: defaults),
            latestRequestID: KeyboardDictationRequest.latestRequestID(in: defaults),
            liveRequestID: liveKeyboardRequestID)
        switch decision {
        case .honor:
            // Always, even when it read false: in a stale view the keyboard's `true` is on
            // disk, and only this write can clear it for the next session.
            defaults.set(false, forKey: flagKey)
            defaults.synchronize()
            if !requested {
                PersistentLog.log(.diagnosticProbe(
                    component: "KeyboardSignal",
                    instanceID: signal.rawValue,
                    action: "\(signal.rawValue)HonoredWithoutFlag",
                    details: "status=\(status.rawValue)"
                ))
            }
            return true
        case .ignore(let reason):
            // A superseded cancel leaves its flag raised on purpose (#899): clearing it here
            // could erase a ✕ the keyboard writes on the new request in the meantime, and a
            // raised flag decides nothing before the ids are compared.
            PersistentLog.log(.diagnosticProbe(
                component: "KeyboardSignal",
                instanceID: signal.rawValue,
                action: "\(signal.rawValue)Ignored",
                details: "reason=\(reason)"
            ))
            return false
        }
    }
}

// MARK: - Which keyboard request a cancel belongs to (#899)

extension DictationCoordinator {

    /// Called with each status `updateStatus` publishes to the App Group, right after the write
    /// and before `statusChanged`. `nil` in the app; a hosted test sets it to see every value the
    /// keyboard could read (#899), since `UserDefaults.didChangeNotification` is not posted for
    /// the App Group suite there.
    static var sharedStatusPublished: ((DictationStatus) -> Void)?

    /// The keyboard request each session serves. Static because an extension cannot add a
    /// stored property and the coordinator is the process-wide `shared`, the same reason as
    /// `recoveringAudioSession`.
    private static var keyboardRequestOfSession: (session: Int, requestID: String?)?

    /// The keyboard request a start was refused for (#933). In memory: what refuses it, a
    /// dictation or a retry under way, does not outlive the process either.
    private static var refusedKeyboardRequestID: String?

    /// Whether the keyboard's latest mic tap may start a dictation. The tap reaches the app twice,
    /// by its Darwin notification and by its URL, in either order: once one finds another dictation
    /// or a retry under way, the tap is refused for good, and the other must not open the microphone
    /// later (#933). The next tap has a new id. The second delivery of the tap the dictation under
    /// way serves is not refused: its URL still owes the user the return to their app.
    func acceptsKeyboardRequest() -> Bool {
        guard KeyboardDictationRequest.mayTakeUp(in: defaults) else { return false }
        let latest = KeyboardDictationRequest.latestRequestID(in: defaults)
        if !ColdStartResolutionPolicy.canStartNewDictation(from: status), latest != liveKeyboardRequestID {
            if isLiveDictationCalledOff { handleKeyboardCancel() }
            if !ColdStartResolutionPolicy.canStartNewDictation(from: status) { Self.refusedKeyboardRequestID = latest }
        }
        return latest != Self.refusedKeyboardRequestID
    }

    /// Whether the keyboard dictation under way was called off before the latest tap, its cancel
    /// notification still to come: it must not refuse the tap that replaces it (#899). A raised flag
    /// alone does not say so. The keyboard raises it with no id when it gives up on a recording, and
    /// if Dictus was dead by then, it stays raised through the next dictation or retry (#933).
    private var isLiveDictationCalledOff: Bool {
        guard defaults.bool(forKey: SharedKeys.cancelRequested), let live = liveKeyboardRequestID else { return false }
        guard let cancelled = KeyboardDictationRequest.cancelledRequestID(in: defaults) else { return status == .recording }
        return cancelled == live
    }

    /// Remember the keyboard's latest request id for the session `startDictation` just began.
    /// Read when the session begins, which is after the tap that asked for it wrote the id.
    func recordKeyboardRequest(for origin: DictationOrigin) {
        Self.keyboardRequestOfSession = (
            dictationGeneration,
            origin == .keyboard ? KeyboardDictationRequest.latestRequestID(in: defaults) : nil)
    }

    /// The keyboard's cancel notification, as the Darwin observer runs it. Internal so a hosted
    /// test drives the same path (#899).
    func handleKeyboardCancel() {
        let live = liveKeyboardRequestID
        guard mayActOnKeyboardSignal(.cancel, flagKey: SharedKeys.cancelRequested) else { return }
        // The keyboard giving up on a recording names no request: it is the live one. Named, it can
        // end neither the wait nor the dictation of a newer tap (#933).
        if let live, KeyboardDictationRequest.cancelledRequestID(in: defaults) == nil {
            defaults.set(live, forKey: SharedKeys.cancelledRequestID)
        }
        // One write, so the keyboard never reads an `idle` meant for the earlier request.
        cancelDictation(sharedStatus: sharedStatusAfterKeyboardCancel())
    }

    /// The App Group status an honoured keyboard cancel publishes, or `nil` for `idle` (#899).
    /// `requested` when the cancel ended an earlier request a newer tap is still waiting behind:
    /// `cancelDictation` publishes it in place of `idle`, in one write, so the keyboard never
    /// sees the newer tap ended and its 500 ms URL fallback still fires.
    func sharedStatusAfterKeyboardCancel() -> DictationStatus? {
        let status = KeyboardSignalPolicy.sharedStatusAfterHonouredCancel(
            cancelledRequestID: KeyboardDictationRequest.cancelledRequestID(in: defaults),
            latestRequestID: KeyboardDictationRequest.latestRequestID(in: defaults))
        if let status {
            PersistentLog.log(.diagnosticProbe(
                component: "KeyboardSignal", instanceID: "cancel", action: "newerRequestKept",
                details: "status=\(status.rawValue)"))
        }
        return status
    }

    /// Whether a concluded hand-off leaves the App Group status alone instead of writing `idle`:
    /// a newer mic tap is waiting on the `requested` it wrote there (#1381).
    ///
    /// The release that ends a hand-off holds the main thread, and the keyboard can be tapped
    /// meanwhile: `idle` over that `requested` ends the new dictation. Read at the end of the
    /// release. Two taps do not count as waiting: one the keyboard gave up on, which has put the
    /// status back to `idle` itself, and one cancelled with ✕, which leaves `requested` behind
    /// until this app handles the cancel. The keyboard's write is kept rather than written again,
    /// so an `idle` it writes after this read stands.
    func newerRequestOutlivesHandoff() -> Bool {
        defaults.synchronize()
        guard let record = Self.keyboardRequestOfSession, record.session == dictationGeneration,
              let served = record.requestID,
              let latest = KeyboardDictationRequest.latestRequestID(in: defaults), latest != served,
              latest != KeyboardDictationRequest.cancelledRequestID(in: defaults),
              defaults.string(forKey: SharedKeys.dictationStatus) == DictationStatus.requested.rawValue
        else { return false }
        PersistentLog.log(.diagnosticProbe(
            component: "KeyboardSignal", instanceID: "handoff", action: "newerRequestKept",
            details: "served=\(served) latest=\(latest)"))
        return true
    }

    /// The keyboard request DictusApp's live dictation serves, or `nil` when nothing is live:
    /// no recording, transcription or processing, and no start parked or preparing its
    /// microphone. A cancel aimed at that request is honoured even after a newer tap (#899).
    var liveKeyboardRequestID: String? {
        guard let record = Self.keyboardRequestOfSession, record.session == dictationGeneration else { return nil }
        let live = status == .recording || status == .transcribing || status == .processing
            || preparingMicrophoneFor == dictationGeneration || pendingColdStartDictation == dictationGeneration
        return live ? record.requestID : nil
    }
}

// MARK: - Onboarding gate (#827)

extension DictationCoordinator {

    /// The app state `startDictation` decides on. A hosted test replaces it, because its app is
    /// always active and a start is only parked while it is not.
    static var applicationState: () -> UIApplication.State = { UIApplication.shared.applicationState }

    /// What brings the user back to the app they were typing in. A hosted test replaces it: the
    /// real one would send the test's own app to the background.
    static var openHostApp: (URL, @escaping @MainActor @Sendable (Bool) -> Void) -> Void = {
        UIApplication.shared.open($0, options: [:], completionHandler: $1)
    }

    /// Whether a `dictate` URL starts nothing: it reached DictusApp after its request was over
    /// (#1393), or while another dictation or a retry runs, which the return to the host app would
    /// take off screen (#933). Only the keyboard's recording URL has a request: the widget's has no
    /// intent, and `prepare` records nothing.
    func refusesDictateURL(intent: KeyboardDictationIntent?) -> Bool {
        guard intent == .record else { return false }
        guard !acceptsKeyboardRequest() else { return false }
        PersistentLog.log(.dictationDeferred(
            reason: "\(isRetryUnderWay ? "a retry is under way" : "keyboard request is over"), dictate URL refused"))
        return true
    }

    /// Start the dictation the keyboard asked for over the Darwin notification, unless
    /// onboarding is not done and the app is not in the foreground.
    ///
    /// Safety net for a keyboard built before #827, or one that read a stale app phase:
    /// before onboarding there is no model, so a dictation started here would fail and
    /// leave its error behind. The onboarding test dictation is unaffected — it runs with
    /// the app active, which `KeyboardOnboardingGate.appMayStartKeyboardDictation` lets
    /// through.
    func startKeyboardDictationUnlessBeforeOnboarding(appState: UIApplication.State) {
        guard KeyboardOnboardingGate.appMayStartKeyboardDictation(
            onboardingCompleted: KeyboardOnboardingGate.isOnboardingCompleted(in: defaults),
            appIsActive: appState == .active
        ) else {
            PersistentLog.log(.dictationDeferred(reason: "keyboard start before onboarding with app not active"))
            return
        }
        // iOS can hold the notification until DictusApp resumes, long after the tap (#1393).
        guard acceptsKeyboardRequest() else {
            PersistentLog.log(.dictationDeferred(reason: "keyboard request is over"))
            return
        }
        // This tap's URL can get here before its Darwin notification, which iOS holds while
        // DictusApp is suspended. The notification then has nothing to start, and must not
        // begin a session: that would abandon the start already waiting for DictusApp to become
        // active or for its microphone, and the first tap would never record (#1342).
        // With no such start, `startDictation` still begins one: that is what stops the
        // previous dictation's delayed reset from landing on this request (#60).
        if appState != .active && !isEngineRunning && preparingMicrophoneFor == dictationGeneration {
            PersistentLog.log(.dictationDeferred(
                reason: "no engine running, appState=\(appState.rawValue), start already waiting"))
            return
        }
        startDictation(origin: .keyboard)
    }
}
