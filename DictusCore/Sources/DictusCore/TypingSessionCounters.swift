// DictusCore/Sources/DictusCore/TypingSessionCounters.swift
//
// What one keyboard session did, in counts: the `typingSession` log line written when the
// keyboard goes away. It is the measurement behind the Adaptive touch (#1014) and
// "Fix the previous word" (#980) A/B/A protocol: the same user, days with the switch on,
// days with it off, compared by `tools/typing-session-report`.
//
// Counts only, never a character, a word or a key name: privacy by construction, as every
// `LogEvent`. The keyboard calls one method where each thing happens; the rules of what
// counts live here, where `swift test` reaches them.

import Foundation

/// The counters of one keyboard session, from its appearance to its disappearance.
///
/// WHY a value type the keyboard keeps in a static (`TypingSessionLog.counters`): the
/// keyboard's handlers are main-thread only, so a plain `var` needs no lock, and a struct
/// makes the reset between sessions a single assignment that cannot forget a field.
public struct TypingSessionCounters: Equatable, Sendable {

    /// What the space bar or a punctuation mark wrote over the typed text, which is also what
    /// the suggestion bar's undo chip would take back.
    public enum Correction: Equatable, Sendable {
        /// An autocorrection: a misspelled word, an elision across the space (`l ami` ->
        /// `l'ami`), or an English contraction revision (`well see` -> `we'll see`, #1104).
        case autocorrection
        /// "Fix the previous word" (#980): the word just committed corrected the one before.
        case retroRevision
        /// The user's own text replacement shortcut (#1022). Not a correction: neither it nor
        /// its undo is counted.
        case textReplacement
    }

    /// The daily-totals entry a session's counts went to: the time it ended (for its day) and
    /// the switches it ran with.
    public struct Bucket: Equatable, Sendable {
        public let endedAt: Date
        public let adaptive: Bool
        public let retro: Bool
    }

    /// A correction the undo chip took back, with the entry its correction was counted in.
    /// An undo rate's numerator must sit with its denominator: the chip can outlive its
    /// session, across a switch change or midnight, and its undo then belongs to the entry of
    /// the session that counted the correction, not to the one that tapped it (#1250 review).
    /// Counts and switch states only.
    public struct UndoneCorrection: Equatable, Sendable {
        public let correction: Correction
        /// Where the correction was counted: nil when it was this same session, whose own
        /// entry it then shares, set by `end(at:)` when the chip outlives its session.
        public let countedIn: Bucket?
    }

    /// Character keys: letters, digits, punctuation, the accent key and the space bar.
    /// Return, emoji and swiped words are not counted.
    public private(set) var keys = 0
    /// Deletions issued by the backspace key: the press, and each auto-repeat tick of a held
    /// backspace (character or word). A delete swipe (#609) counts its press only.
    public private(set) var backspaces = 0
    public private(set) var autocorrections = 0
    /// Autocorrections taken back with the suggestion bar's undo chip. Backspace never
    /// restores a corrected word in Dictus, so the chip is the only way.
    public private(set) var autocorrectionsUndone = 0
    /// Taps on a suggestion bar slot that write a word (the undo chip aside).
    public private(set) var suggestionsPicked = 0
    public private(set) var retroRevisions = 0
    public private(set) var retroUndone = 0

    /// The two switches as they act this session (`isAdaptiveTouchEffective`,
    /// `isRetroactiveCorrectionEffective`), read when it appears. Kept across `end()`:
    /// they describe the keyboard, not the session's typing.
    public private(set) var adaptive = false
    public private(set) var retro = false

    /// The undos of this session, each with the entry its correction was counted in
    /// (`TypingSessionDailyTotals` counts them there). `autocorrectionsUndone` and
    /// `retroUndone` stay the session's own taps.
    public private(set) var undone: [UndoneCorrection] = []

    /// What the undo chip on screen would take back, so an undo is counted against the right
    /// feature and entry. Kept across `end(at:)`: the chip can outlive a session.
    private var undoChip: UndoneCorrection?

    public init() {}

    // MARK: - Events

    /// The switches were read for the session that is starting.
    public mutating func configured(adaptive: Bool, retro: Bool) {
        self.adaptive = adaptive
        self.retro = retro
    }

    /// A character key was typed.
    public mutating func keyTyped() {
        keys += 1
    }

    /// Backspace deleted something.
    public mutating func backspaced() {
        backspaces += 1
    }

    /// The space bar or a punctuation mark wrote `correction` and armed the undo chip with it.
    public mutating func correctionApplied(_ correction: Correction) {
        switch correction {
        case .autocorrection: autocorrections += 1
        case .retroRevision: retroRevisions += 1
        case .textReplacement: break
        }
        undoChip = UndoneCorrection(correction: correction, countedIn: nil)
    }

    /// The undo chip put the typed text back. Counted against what armed the chip; an undo
    /// with no correction recorded (which no keyboard path produces) counts nothing.
    public mutating func correctionUndone() {
        defer { undoChip = nil }
        guard let chip = undoChip else { return }
        switch chip.correction {
        case .autocorrection: autocorrectionsUndone += 1
        case .retroRevision: retroUndone += 1
        case .textReplacement: return
        }
        undone.append(chip)
    }

    /// A suggestion bar slot was tapped and wrote its word.
    public mutating func suggestionPicked() {
        suggestionsPicked += 1
    }

    // MARK: - Session end

    /// Whether nothing was counted this session.
    public var isEmpty: Bool {
        keys == 0 && backspaces == 0 && autocorrections == 0 && autocorrectionsUndone == 0
            && suggestionsPicked == 0 && retroRevisions == 0 && retroUndone == 0
    }

    /// Ends the session at `date`: returns its `typingSession` event, nil when nothing was
    /// counted, and starts the next session at zero (`undone` included). The switches and the
    /// undo chip carry over; a chip armed this session remembers this session's entry
    /// (`date`, switches), where the daily totals count its correction.
    public mutating func end(at date: Date = Date()) -> LogEvent? {
        let event: LogEvent? = isEmpty ? nil : .typingSession(self)
        var next = TypingSessionCounters()
        next.adaptive = adaptive
        next.retro = retro
        if let chip = undoChip {
            next.undoChip = chip.countedIn != nil ? chip : UndoneCorrection(
                correction: chip.correction,
                countedIn: Bucket(endedAt: date, adaptive: adaptive, retro: retro)
            )
        }
        self = next
        return event
    }

    /// The fields of the `typingSession` line, in a fixed order the report script parses.
    public var logFields: String {
        "keys=\(keys) backspaces=\(backspaces) autocorrections=\(autocorrections) "
            + "autocorrectionsUndone=\(autocorrectionsUndone) suggestionsPicked=\(suggestionsPicked) "
            + "retroRevisions=\(retroRevisions) retroUndone=\(retroUndone) "
            + "adaptive=\(adaptive ? "on" : "off") retro=\(retro ? "on" : "off")"
    }
}
