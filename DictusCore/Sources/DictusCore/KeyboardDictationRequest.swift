// DictusCore/Sources/DictusCore/KeyboardDictationRequest.swift
// What the keyboard writes to the App Group when a mic tap asks DictusApp for a dictation (#899).
import Foundation

/// The App Group writes of a keyboard mic tap.
///
/// ### Why a new tap clears a cancel nobody consumed (#899, attempt 2)
///
/// The keyboard's ✕ writes `SharedKeys.cancelRequested` and posts the Darwin cancel. DictusApp
/// clears the flag when it acts on the signal (`mayActOnKeyboardSignal`). When DictusApp is
/// suspended, nothing acts on it: the flag stays raised and the notification waits for the
/// process to resume. The next mic tap's URL is what resumes it, so the old cancel is handled
/// right then, `KeyboardSignalPolicy.decide` honours it because the flag is still raised, and
/// `cancelDictation` writes `idle` over the `requested` this tap just wrote. The 2026-11-04
/// capture shows exactly that: the keyboard drops from `requested` to `idle` about one second
/// after the URL, then `coldStartRetry keyboardStatus=idle` drops the parked start, and the
/// dictation neither records nor says it failed.
///
/// A cancel belongs to the dictation it was tapped on. A new tap supersedes it, and a flag
/// still raised at that tap is one DictusApp never got to, since a running app clears it within
/// milliseconds and a human takes far longer to tap ✕ and then the mic. With the flag cleared,
/// the late notification finds it false with the coordinator `idle`, and the policy ignores it.
public enum KeyboardDictationRequest {

    /// Mark a new dictation as requested: clear a cancel still pending from an earlier
    /// dictation, then write `requested`.
    ///
    /// `stopRequested` is left alone: a stop is only offered while DictusApp records, which
    /// keeps it running, and a stale one could only reach `stopDictation`, whose own guard
    /// refuses anything but a recording.
    ///
    /// - Returns: whether a pending cancel was cleared, for the caller's log.
    @discardableResult
    public static func markRequested(in defaults: UserDefaults) -> Bool {
        let clearedStaleCancel = defaults.bool(forKey: SharedKeys.cancelRequested)
        if clearedStaleCancel {
            defaults.set(false, forKey: SharedKeys.cancelRequested)
        }
        defaults.set(DictationStatus.requested.rawValue, forKey: SharedKeys.dictationStatus)
        defaults.synchronize()
        return clearedStaleCancel
    }
}
