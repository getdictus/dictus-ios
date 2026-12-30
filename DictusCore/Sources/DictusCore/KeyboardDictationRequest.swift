// DictusCore/Sources/DictusCore/KeyboardDictationRequest.swift
// Which keyboard dictation request a mic tap made, and which one a cancel was tapped on (#899).
import Foundation

/// The App Group writes of a keyboard mic tap and of the keyboard's cancel.
///
/// ### Why a cancel carries the request it was tapped on (#899, attempt 2)
///
/// The keyboard's ✕ writes `SharedKeys.cancelRequested` and posts the Darwin cancel. When
/// DictusApp is suspended, nothing acts on it: the notification waits for the process to
/// resume. The next mic tap's URL is what resumes it, so the old cancel is handled right then,
/// honoured, and `cancelDictation` writes `idle` over the `requested` the new tap just wrote.
/// The 2026-11-04 capture shows exactly that: the keyboard drops from `requested` to `idle`
/// about one second after the URL, `coldStartRetry keyboardStatus=idle` drops the parked
/// start, and the dictation neither records nor says it failed.
///
/// A Darwin notification carries nothing, so the app cannot tell that cancel from one tapped
/// on the new dictation. The request id does: each mic tap writes a new one, each cancel
/// records the one that was current when it was tapped, and DictusApp remembers which request
/// its live dictation belongs to. `KeyboardSignalPolicy` then ignores only a cancel aimed at a
/// request a newer tap has replaced and that no live dictation still belongs to. A cancel that
/// still has work to end (the earlier dictation recording, transcribing, or still preparing
/// its microphone) is honoured as before, so no dictation the user called off can go on.
///
/// The keys live in the App Group rather than in `KeyboardState`, because the keyboard that
/// taps ✕ is not always the instance that tapped the mic.
public enum KeyboardDictationRequest {

    /// How long a request can be taken up, by the keyboard and by DictusApp (#1393). Above the
    /// 15 s the keyboard's watchdog gives a cold start.
    public static let lifetime: TimeInterval = 30

    /// Mark a new dictation as requested under `requestID`, then write `requested`.
    public static func markRequested(in defaults: UserDefaults, requestID: String, now: Date = Date()) {
        defaults.set(now.timeIntervalSince1970, forKey: SharedKeys.keyboardRequestedAt)
        defaults.set(requestID, forKey: SharedKeys.keyboardRequestID)
        defaults.set(DictationStatus.requested.rawValue, forKey: SharedKeys.dictationStatus)
        defaults.synchronize()
    }

    /// Raise the cancel flag for the request that is current now, so DictusApp can tell it
    /// from a cancel tapped on a later request. With no known request the id is removed, and the
    /// app honours the cancel exactly as before #899.
    public static func markCancelled(in defaults: UserDefaults) {
        if let current = latestRequestID(in: defaults) {
            defaults.set(current, forKey: SharedKeys.cancelledRequestID)
        } else {
            defaults.removeObject(forKey: SharedKeys.cancelledRequestID)
        }
        defaults.set(true, forKey: SharedKeys.cancelRequested)
        defaults.synchronize()
    }

    /// Raise the cancel flag when the keyboard gives up on a recording it believes dead
    /// (`KeyboardState.reconcileAbandonedDictation`). Aimed at whatever the app still records, so
    /// it names no request, and the app honours it exactly as before #899.
    public static func markGivenUp(in defaults: UserDefaults) {
        defaults.removeObject(forKey: SharedKeys.cancelledRequestID)
        defaults.set(true, forKey: SharedKeys.cancelRequested)
        defaults.synchronize()
    }

    /// Whether the latest request may still start a dictation (#1393): not the one ✕ was tapped
    /// on, and at most `lifetime` old. One with no date, or a date in the future, is too old.
    public static func mayTakeUp(in defaults: UserDefaults, now: Date = Date()) -> Bool {
        defaults.synchronize()
        guard let latest = latestRequestID(in: defaults), latest != cancelledRequestID(in: defaults),
              let requestedAt = defaults.object(forKey: SharedKeys.keyboardRequestedAt) as? Double
        else { return false }
        return (0...lifetime).contains(now.timeIntervalSince1970 - requestedAt)
    }

    /// The id of the keyboard's latest mic tap, or `nil` when none was written.
    public static func latestRequestID(in defaults: UserDefaults) -> String? {
        defaults.string(forKey: SharedKeys.keyboardRequestID)
    }

    /// The request the last cancel was tapped on, or `nil` when unknown.
    public static func cancelledRequestID(in defaults: UserDefaults) -> String? {
        defaults.string(forKey: SharedKeys.cancelledRequestID)
    }
}
