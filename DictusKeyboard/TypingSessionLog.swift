// DictusKeyboard/TypingSessionLog.swift
//
// The keyboard's side of the `typingSession` line: the one set of counters this process
// keeps, and what is written when the keyboard goes away, the log line and the daily
// totals. What counts is `TypingSessionCounters` in DictusCore; the handlers each call one
// of its methods where the thing happens.
import DictusCore

/// The current keyboard session's counters (Adaptive touch / "Fix the previous word"
/// measurement). Diagnostic only: no behavior depends on them.
enum TypingSessionLog {
    /// Main thread only, as every keystroke handler that bumps it.
    static var counters = TypingSessionCounters()

    /// Logs the session that ends with the keyboard's disappearance, unless it counted
    /// nothing, adds it to the day's totals in the App Group (`TypingSessionDailyStore`, which
    /// outlives the rotating log), and starts the next session at zero.
    static func end() {
        let session = counters
        guard let event = counters.end() else { return }
        PersistentLog.log(event)
        TypingSessionDailyStore.record(session)
    }
}
