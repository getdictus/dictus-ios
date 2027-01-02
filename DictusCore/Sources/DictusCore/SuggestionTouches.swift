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
    }

    /// Reads the host's field. Set by the keyboard.
    public var readField: () -> SuggestionTap.Field = { SuggestionTap.Field(before: nil) }

    private let clock: () -> TimeInterval
    private var bar = SuggestionTap.Bar(words: [], mode: .idle, currentWord: "")
    /// Since when each slot has shown its word.
    private var since: [TimeInterval] = []
    private var emptiedAt = -TimeInterval.infinity
    private var landing: Landing?

    public init(clock: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime }) {
        self.clock = clock
    }

    /// The bar has just been drawn with `newBar`.
    public func show(_ newBar: SuggestionTap.Bar) {
        let now = clock()
        if newBar.words.isEmpty, !bar.words.isEmpty { emptiedAt = now }
        since = newBar.words.indices.map { slot in
            // Another number of slots moves every word; the undo chip is not the word it holds.
            let isSame = bar.words.count == newBar.words.count && bar.words[slot] == newBar.words[slot]
                && isUndo(slot, in: bar) == isUndo(slot, in: newBar)
            return isSame ? since[slot] : now
        }
        bar = newBar
    }

    /// A finger landed above the keys at `time`. `isAlone`: no other finger is down there.
    public func land(at time: TimeInterval, isAlone: Bool) {
        guard isAlone || landing == nil else {
            landing?.isAlone = false
            return
        }
        let field = bar.words.isEmpty ? SuggestionTap.Field(before: nil) : readField()
        landing = Landing(time: time, bar: bar, since: since, field: field, isAlone: isAlone)
    }

    /// The last finger is gone, and what it pressed has acted.
    public func forget() {
        landing = nil
    }

    /// What a tap on `slot` chose: what the finger landed on, or, when no finger did
    /// (VoiceOver, Switch Control), what the slot shows.
    public func touch(on slot: Int) -> SuggestionTap.Touch {
        let pressed = landing ?? Landing(time: clock(), bar: bar, since: since, field: readField())
        let isSettled = pressed.isAlone && pressed.since.indices.contains(slot)
            && pressed.time - pressed.since[slot] >= SuggestionTap.fade
        return SuggestionTap.Touch(bar: pressed.bar, slot: slot, field: pressed.field, isSettled: isSettled)
    }

    /// Whether the finger now down landed as the bar emptied: it was going for a suggestion,
    /// so what has taken the bar's place must not take it.
    public var landedAsTheBarEmptied: Bool {
        guard let landing else { return false }
        return landing.time - emptiedAt < SuggestionTap.fade
    }

    private func isUndo(_ slot: Int, in bar: SuggestionTap.Bar) -> Bool {
        slot == 0 && bar.mode == .undoAvailable
    }
}
