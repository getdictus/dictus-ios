// DictusKeyboard/TypingSessionLog.swift
//
// The keyboard's side of the `typingSession` line: the one set of counters this process
// keeps, and what is written when the keyboard goes away, the log line and the daily
// totals. What counts is `TypingSessionCounters` in DictusCore; the handlers each call one
// of its methods where the thing happens.
import DictusCore
import Foundation

/// The current keyboard session's counters (Adaptive touch / "Fix the previous word"
/// measurement). Diagnostic only: no behavior depends on them.
enum TypingSessionLog {
    /// Main thread only, as every keystroke handler that bumps it.
    static var counters = TypingSessionCounters()

    /// A keyboard appearance (`viewWillAppear`): first closes whatever session is still open,
    /// under the switches it ran with, then starts this one under the switches just read.
    ///
    /// WHY close here: the counters are per process, and iOS caches keyboard controllers and
    /// may never send a stale one `viewDidDisappear` (#128). Without this, the next
    /// controller's appearance would relabel the open counts with its switches and its
    /// disappearance would write both sessions as one (#1250 review). A controller that did
    /// disappear left nothing open, so this writes nothing. Not at a new view: the controller
    /// rebuilds its view mid-appearance (layout, language), which is not a new session.
    static func appeared(adaptive: Bool, retro: Bool) {
        end()
        counters.configured(adaptive: adaptive, retro: retro)
    }

    /// Logs the session that ends now, unless it counted nothing, adds it to the day's totals
    /// in the App Group (`TypingSessionDailyStore`, which outlives the rotating log), and
    /// starts the next session at zero. One date for both, so a pending undo chip points at
    /// the entry its correction went to.
    static func end() {
        let now = Date()
        let session = counters
        guard let event = counters.end(at: now) else { return }
        PersistentLog.log(event)
        TypingSessionDailyStore.record(session, endedAt: now)
    }
}
