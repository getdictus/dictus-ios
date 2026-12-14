// DictusKeyboard/TypingSessionLog.swift
//
// The keyboard's side of the `typingSession` line: the one set of counters this process
// keeps, and the write when the keyboard goes away. What counts is `TypingSessionCounters`
// in DictusCore; the handlers each call one of its methods where the thing happens.
import DictusCore

/// The current keyboard session's counters (Adaptive touch / "Fix the previous word"
/// measurement). Diagnostic only: nothing reads them back, and no behavior depends on them.
enum TypingSessionLog {
    /// Main thread only, as every keystroke handler that bumps it.
    static var counters = TypingSessionCounters()

    /// Logs the session that ends with the keyboard's disappearance, unless it counted
    /// nothing, and starts the next one at zero.
    static func end() {
        if let event = counters.end() {
            PersistentLog.log(event)
        }
    }
}
