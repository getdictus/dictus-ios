// DictusCore/Sources/DictusCore/SuggestionTap.swift
// What a tap on the suggestion bar writes (issue #1478).
//
// THE BUG THIS PREVENTS:
// The bar can change while a finger is down on it: the other thumb types a letter. The tap
// used to read its slot when the finger lifted, so it wrote the word that had taken the place
// of the one touched: "Toujo", finger on "Tout", "u" typed, lift -> "Toutou".
//
// THE INVARIANT:
// A tap writes the word that was under the finger when it landed, or nothing. Never another
// word. Every doubt ends in nothing: a tap that does nothing can be done again.

import Foundation

/// The current mode of the suggestion bar.
///
/// WHY an enum:
/// The suggestion bar displays different content depending on context. The UI layer uses this
/// to style the bar differently per mode, and `SuggestionTap` to know what a tap means.
public enum SuggestionMode: Equatable, Sendable {
    /// Empty bar (user just typed a space or field is empty).
    case idle
    /// Word completions for partial input.
    case completions
    /// Spell corrections for a misspelled word. Slot 0 is the typed word.
    case corrections
    /// Typed word kept, in slot 0: candidates offered for a tap, none applied on space (#993).
    case candidates
    /// After space: n-gram predicted next words.
    case predictions
    /// After autocorrect: slot 0 undoes the previous correction.
    case undoAvailable
    /// While swiping: what the path reads as so far (#948).
    case swipePreview
    /// After a swipe: its other readings, a tap replaces the word (#948).
    case swipeAlternatives
}

public enum SuggestionTap {

    /// How long a word must have been in its slot before a finger can choose it: the bar's
    /// fade. Until then the word that was there before is still on screen.
    public static let fade: TimeInterval = 0.15

    /// What the bar shows, and the word being typed it was computed from.
    public struct Bar: Equatable {
        public var words: [String]
        public var mode: SuggestionMode
        public var currentWord: String

        public init(words: [String], mode: SuggestionMode, currentWord: String) {
            self.words = words
            self.mode = mode
            self.currentWord = currentWord
        }
    }

    /// The host's field, as the keyboard can read it.
    public struct Field: Equatable {
        public var document: String?
        public var before: String
        public var after: String
        public var selected: String

        public init(document: String? = nil, before: String?, after: String? = nil, selected: String? = nil) {
            self.document = document
            self.before = before ?? ""
            self.after = after ?? ""
            self.selected = selected ?? ""
        }
    }

    /// A finger landing on a slot: everything the tap depends on, read at that moment.
    public struct Touch: Equatable {
        public var bar: Bar
        public var slot: Int
        public var field: Field
        /// False when the slot's word had changed less than `fade` before the finger landed.
        public var isSettled: Bool

        public init(bar: Bar, slot: Int, field: Field, isSettled: Bool) {
            self.bar = bar
            self.slot = slot
            self.field = field
            self.isSettled = isSettled
        }
    }

    public enum Action: Equatable {
        case nothing
        /// Delete `deleteCount` characters, the whole word being typed, then write `word`
        /// and a space.
        case replaceWord(with: String, deleteCount: Int)
        /// Slot 0 of a corrections or candidates row: the typed word stays, a space follows.
        case keepTypedWord(String)
        /// The cursor is after a finished word: write `word` and a space.
        case insertPrediction(String)
        /// Put back what the user typed before the last correction.
        case undoCorrection
        /// Another reading of the word just swiped takes its place.
        case replaceSwipedWord(with: String)
    }

    public struct Outcome: Equatable {
        public var action: Action
        /// The word adaptive touch learns from, nil when this tap teaches it nothing.
        public var learns: String?

        public init(action: Action, learns: String? = nil) {
            self.action = action
            self.learns = learns
        }

        public static let nothing = Outcome(action: .nothing)
    }
}

// MARK: - The rule as develop has it

extension SuggestionTap {
    /// What lifting the finger does. For now the decisions of develop's `handleSuggestionTap`,
    /// copied as they are: the slot is read in the bar of the lift.
    public static func lift(_ touch: Touch, bar: Bar, field: Field) -> Outcome {
        guard bar.words.indices.contains(touch.slot) else { return .nothing }
        let word = bar.words[touch.slot]
        switch bar.mode {
        case .swipeAlternatives:
            return Outcome(action: .replaceSwipedWord(with: word))
        case .swipePreview, .idle:
            return .nothing
        case .predictions:
            return Outcome(action: .insertPrediction(word))
        case .undoAvailable:
            if touch.slot == 0 { return Outcome(action: .undoCorrection) }
            switch SuggestionTapRouting.decide(context: field.before, currentWord: bar.currentWord) {
            case .insert: return Outcome(action: .insertPrediction(word))
            case .replace(let count): return Outcome(action: .replaceWord(with: word, deleteCount: count))
            case .abort: return .nothing
            }
        case .corrections, .candidates:
            if touch.slot == 0 { return Outcome(action: .keepTypedWord(word), learns: bar.currentWord) }
            return replace(bar: bar, word: word, field: field)
        case .completions:
            return replace(bar: bar, word: word, field: field)
        }
    }

    private static func replace(bar: Bar, word: String, field: Field) -> Outcome {
        switch AutocorrectReplacement.check(context: field.before, word: bar.currentWord) {
        case .ok(let count): return Outcome(action: .replaceWord(with: word, deleteCount: count), learns: word)
        case .failed: return Outcome(action: .nothing, learns: word)
        }
    }
}
