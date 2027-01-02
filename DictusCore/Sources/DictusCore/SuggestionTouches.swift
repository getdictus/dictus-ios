// DictusCore/Sources/DictusCore/SuggestionTouches.swift
// What the suggestion bar showed when a finger landed on it (issue #1478).

import Foundation

/// Keeps what is on screen in the suggestion bar and, while a finger is down, what was there
/// when it landed. Main thread only.
///
/// WHY not the view's own gestures: a SwiftUI button only speaks when the finger lifts, and a
/// gesture beside it hears the landing up to 100 ms late, or not at all on a tap shorter than
/// that (measured in the keyboard, iOS 27.2). `SuggestionTouchRecognizer` hears every landing
/// at once, with the time of the touch.
///
/// Every time here is the system's uptime, as `UITouch.timestamp`.
public final class SuggestionTouches {
    private struct Landing {
        let time: TimeInterval
        let bar: SuggestionTap.Bar
        let since: [TimeInterval]
        let field: SuggestionTap.Field
        /// Two fingers on the bar at once: which one lifts is not known.
        var isAlone = true
        /// When the last finger joined: later than `time` when another was already down.
        var lastFingerAt: TimeInterval
    }

    private struct Emptied {
        let time: TimeInterval
        let bar: SuggestionTap.Bar
        let since: [TimeInterval]
    }

    /// Reads the host's field. Set by the keyboard.
    public var readField: () -> SuggestionTap.Field = { SuggestionTap.Field(before: nil) }

    private let clock: () -> TimeInterval
    private var bar = SuggestionTap.Bar(words: [], mode: .idle, currentWord: "")
    /// Since when each slot has shown its word.
    private var since: [TimeInterval] = []
    /// What the bar showed when it last emptied. Its words take the fade to leave the screen.
    private var emptied: Emptied?
    private var landing: Landing?

    public init(clock: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime }) {
        self.clock = clock
    }

    /// The bar has just been drawn with `newBar`.
    public func show(_ newBar: SuggestionTap.Bar) {
        let now = clock()
        var (old, oldSince) = (bar, since)
        if old.words.isEmpty, let emptied, now - emptied.time < SuggestionTap.fade,
           SuggestionTap.use(of: emptied.bar.mode) == SuggestionTap.use(of: newBar.mode) {
            // Emptied and filled again before its words had left the screen.
            (old, oldSince) = (emptied.bar, emptied.since)
        }
        if newBar.words.isEmpty, !bar.words.isEmpty { emptied = Emptied(time: now, bar: bar, since: since) }
        since = newBar.words.indices.map { slot in
            // Another number of slots moves every word; the undo chip is not the word it holds.
            let isSame = old.words.count == newBar.words.count && old.words[slot] == newBar.words[slot]
                && isUndo(slot, in: old) == isUndo(slot, in: newBar)
            return isSame ? oldSince[slot] : now
        }
        bar = newBar
    }

    /// A finger landed above the keys at `time`. `isAlone`: no other finger is down there.
    public func land(at time: TimeInterval, isAlone: Bool) {
        guard isAlone || landing == nil else {
            landing?.isAlone = false
            landing?.lastFingerAt = time
            return
        }
        let field = bar.words.isEmpty ? SuggestionTap.Field(before: nil) : readField()
        landing = Landing(time: time, bar: bar, since: since, field: field, isAlone: isAlone, lastFingerAt: time)
    }

    /// The last finger is gone, and what it pressed has acted.
    public func forget() {
        landing = nil
    }

    /// What a tap on `slot` chose: what the finger landed on, or, when no finger did
    /// (VoiceOver, Switch Control), what the slot shows.
    public func touch(on slot: Int) -> SuggestionTap.Touch {
        let now = clock()
        let pressed = landing ?? Landing(time: now, bar: bar, since: since, field: readField(), lastFingerAt: now)
        let isSettled = pressed.since.indices.contains(slot)
            && pressed.time - pressed.since[slot] >= SuggestionTap.fade
        return SuggestionTap.Touch(
            bar: pressed.bar, slot: slot, field: pressed.field, isSettled: isSettled, isAlone: pressed.isAlone
        )
    }

    /// Whether the last finger down landed as the bar emptied, or before: it was going for a
    /// suggestion, so what has taken the bar's place must not take it. A finger that lands later
    /// saw what it touched, even if another one has stayed on the bar.
    public var landedAsTheBarEmptied: Bool {
        guard let landing, let emptied else { return false }
        return landing.lastFingerAt - emptied.time < SuggestionTap.fade
    }

    private func isUndo(_ slot: Int, in bar: SuggestionTap.Bar) -> Bool {
        slot == 0 && bar.mode == .undoAvailable
    }
}
