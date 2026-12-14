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
    /// `isRetroactiveCorrectionEffective`), read at each appearance. Kept across `end()`:
    /// they describe the keyboard, not the session's typing.
    public private(set) var adaptive = false
    public private(set) var retro = false

    /// What the undo chip on screen would take back, so an undo is counted against the right
    /// feature. Kept across `end()`: the chip can outlive a session.
    private var undoChip: Correction?

    public init() {}

    // MARK: - Events

    /// The switches were read (a new keyboard view, an appearance).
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
        undoChip = correction
    }

    /// The undo chip put the typed text back. Counted against what armed the chip; an undo
    /// with no correction recorded (which no keyboard path produces) counts nothing.
    public mutating func correctionUndone() {
        switch undoChip {
        case .autocorrection: autocorrectionsUndone += 1
        case .retroRevision: retroUndone += 1
        case .textReplacement, nil: break
        }
        undoChip = nil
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

    /// Ends the session: returns its `typingSession` event, nil when nothing was counted, and
    /// starts the next session at zero. The switches and the undo chip carry over.
    public mutating func end() -> LogEvent? {
        let event: LogEvent? = isEmpty ? nil : .typingSession(self)
        var next = TypingSessionCounters()
        next.adaptive = adaptive
        next.retro = retro
        next.undoChip = undoChip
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
