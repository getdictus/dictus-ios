// DictusCore/Sources/DictusCore/KeyboardSignalPolicy.swift
// Whether DictusApp acts on a stop or cancel the keyboard posted (#868).
import Foundation

/// The two keyboard signals that end a dictation.
public enum KeyboardSignal: String, Sendable {
    case stop
    case cancel
}

/// What the app does with one keyboard signal.
public enum KeyboardSignalDecision: Equatable, Sendable {
    case honor
    /// Not acted on. `reason` goes on the `stopIgnored` / `cancelIgnored` line.
    case ignore(reason: String)
}

/// Decides a Darwin `stopRecording` / `cancelRecording` notification.
///
/// WHY THE NOTIFICATION DECIDES AND NOT THE FLAG: only the keyboard posts these two
/// notifications, and only after writing the flag. A process started before first unlock
/// can go on reading the flag as false for its whole life (#868, log B: twelve stop taps,
/// no reaction, no log line). So while a dictation the signal can end is running, the
/// notification is acted on whatever the flag reads. The flag still settles the other
/// case: outside such a dictation a true flag is honored as before, and a false one is a
/// repeat or a late signal, ignored with a reason.
public enum KeyboardSignalPolicy {

    /// - Parameters:
    ///   - signal: which notification arrived.
    ///   - flagRequested: `SharedKeys.stopRequested` / `cancelRequested` as the app reads it.
    ///   - status: the coordinator's status when the notification is handled.
    ///   - cancelledRequestID: for a cancel, the keyboard request it was tapped on (#899).
    ///   - latestRequestID: the keyboard's latest request.
    ///   - liveRequestID: the request DictusApp's live dictation belongs to, `nil` when it has
    ///     none (nothing recording, transcribing, processing or preparing its microphone).
    ///   The three default to `nil`, which keeps the rule as it was before #899.
    public static func decide(
        _ signal: KeyboardSignal,
        flagRequested: Bool,
        status: DictationStatus,
        cancelledRequestID: String? = nil,
        latestRequestID: String? = nil,
        liveRequestID: String? = nil
    ) -> KeyboardSignalDecision {
        // Checked before the flag (#899): the flag of a cancel DictusApp was suspended through
        // is still raised when the next tap resumes it, and honouring it would end that tap's
        // dictation. Only when both ids are known, so a stale App Group read (#868) keeps the
        // old rule.
        if signal == .cancel, let cancelled = cancelledRequestID, let latest = latestRequestID,
           cancelled != latest, cancelled != liveRequestID {
            return .ignore(reason: "superseded cancelled=\(cancelled) latest=\(latest)")
        }
        if flagRequested { return .honor }
        switch signal {
        case .stop:
            // Only a recording can be stopped: a stop during `transcribing` is a repeat
            // tap, which `stopDictation`'s own guard would refuse anyway.
            if status == .recording { return .honor }
        case .cancel:
            // The keyboard drops to idle as soon as it posts a cancel, so the app honors
            // it while the audio is still being captured. Not during `transcribing` or
            // `processing`: `KeyboardState.reconcileAbandonedDictation` also posts a
            // cancel, for a recording it judged stale, and honoring that without its flag
            // would throw away a transcription that is about to arrive.
            if status == .requested || status == .recording { return .honor }
        }
        return .ignore(reason: "flagFalse status=\(status.rawValue)")
    }

    /// The shared status an honoured cancel leaves behind (#899), or `nil` for the usual `idle`.
    ///
    /// A cancel honoured for an earlier request a newer tap has replaced (its dictation was
    /// still live) must not end the newer one too. `cancelDictation` writes `idle`, which is
    /// right for the dictation it ends, but the App Group status belongs to the newer tap: left
    /// at `idle`, that tap's parked cold start is dropped (`coldStartRetry keyboardStatus=idle`).
    /// So it goes back to `requested`. Only when both ids are known, as in `decide`.
    public static func sharedStatusAfterHonouredCancel(
        cancelledRequestID: String?,
        latestRequestID: String?
    ) -> DictationStatus? {
        guard let cancelled = cancelledRequestID, let latest = latestRequestID, cancelled != latest else {
            return nil
        }
        return .requested
    }

    /// The shared status the end of a hand-off leaves behind (#1327), or `nil` for the usual
    /// `idle`.
    ///
    /// Giving the Bluetooth microphone back holds DictusApp's main thread for about a second
    /// at that very moment. A tap made meanwhile writes `requested`, which the hand-off's
    /// `idle` must not erase: the keyboard would drop the tap, and could not open DictusApp
    /// if iOS then refused the microphone switch. Only when both ids are known, as in `decide`.
    public static func sharedStatusAfterHandoffEnded(
        storedStatus: DictationStatus?,
        servedRequestID: String?,
        latestRequestID: String?
    ) -> DictationStatus? {
        guard storedStatus == .requested, let served = servedRequestID, let latest = latestRequestID,
              served != latest else { return nil }
        return .requested
    }
}
