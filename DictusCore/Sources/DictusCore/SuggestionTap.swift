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
        /// False when two fingers were down at once: which one lifts is not known.
        public var isAlone: Bool

        public init(bar: Bar, slot: Int, field: Field, isSettled: Bool, isAlone: Bool = true) {
            self.bar = bar
            self.slot = slot
            self.field = field
            self.isSettled = isSettled
            self.isAlone = isAlone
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

    /// Why a tap wrote nothing. For the Debug log only: it holds no word.
    public enum Refusal: String, CaseIterable, Sendable {
        /// The slot's word had just changed when the finger landed.
        case fading
        case twoFingers
        /// The bar had no word in this slot when the finger landed.
        case noWord
        case barEmptied
        /// The bar now serves another use, or undoes another correction.
        case barMovedOn
        case otherField
        /// A space, a deletion, the cursor moved, or the bar's word is not the field's.
        case textChanged
        /// The word goes on, and what was touched does not hold any more.
        case letterAdded
        /// The corrected or swiped word is no longer in the field.
        case wordGone
    }

    public struct Outcome: Equatable {
        public var action: Action
        /// The word adaptive touch learns from, nil when this tap teaches it nothing.
        public var learns: String?
        /// Set when `action` is `.nothing`.
        public private(set) var refusal: Refusal?

        public init(action: Action, learns: String? = nil) {
            self.action = action
            self.learns = learns
        }

        static func refused(_ refusal: Refusal) -> Outcome {
            var outcome = Outcome(action: .nothing)
            outcome.refusal = refusal
            return outcome
        }
    }
}

// MARK: - The rule

extension SuggestionTap {
    /// What lifting the finger does: `touch` as it landed, `bar` and `field` as they are now.
    public static func lift(_ touch: Touch, bar: Bar, field: Field) -> Outcome {
        guard touch.bar.words.indices.contains(touch.slot) else { return .refused(.noWord) }
        guard touch.isAlone else { return .refused(.twoFingers) }
        guard touch.isSettled else { return .refused(.fading) }
        guard !bar.words.isEmpty else { return .refused(.barEmptied) }
        guard use(of: bar.mode) == use(of: touch.bar.mode) else { return .refused(.barMovedOn) }
        guard field.document == touch.field.document else { return .refused(.otherField) }
        guard let typed = lettersTyped(from: touch.field, to: field) else { return .refused(.textChanged) }
        let word = touch.bar.words[touch.slot]

        switch touch.bar.mode {
        case .idle, .swipePreview:
            return .refused(.noWord)
        case .swipeAlternatives:
            return typed.isEmpty ? Outcome(action: .replaceSwipedWord(with: word)) : .refused(.letterAdded)
        case .predictions:
            // The bar may still show next words when the next word has begun.
            guard typed.isEmpty, !endsMidWord(field.before) else { return .refused(.letterAdded) }
            return Outcome(action: .insertPrediction(word))
        case .undoAvailable:
            // The chip undoes one correction: the one it showed when the finger landed.
            if touch.slot == 0 {
                return bar.words.first == word ? Outcome(action: .undoCorrection) : .refused(.barMovedOn)
            }
            // Slots 1-2 hold next words after a space, completions of the word being typed
            // otherwise (#335): the field says which.
            if SuggestionTapRouting.decide(context: touch.field.before, currentWord: touch.bar.currentWord) == .insert {
                return typed.isEmpty ? Outcome(action: .insertPrediction(word)) : .refused(.letterAdded)
            }
            return replaceWord(touch, typed: typed, with: word, learns: nil)
        case .corrections, .candidates, .completions:
            return replaceWord(touch, typed: typed, with: word, learns: word)
        }
    }

    /// What the bar is for. A tap that begins on one use never ends on another; completions,
    /// corrections and candidates are one use, the word being typed.
    enum Use { case none, word, nextWord, undo, swipe }

    static func use(of mode: SuggestionMode) -> Use {
        switch mode {
        case .idle, .swipePreview: return .none
        case .completions, .corrections, .candidates: return .word
        case .predictions: return .nextWord
        case .undoAvailable: return .undo
        case .swipeAlternatives: return .swipe
        }
    }

    /// The letters typed since the finger landed, "" when the field is as it was. Nil when
    /// anything else happened: a space, a deletion, the cursor moved.
    private static func lettersTyped(from landing: Field, to now: Field) -> Substring? {
        guard now.after == landing.after, now.selected == landing.selected,
              now.before.hasPrefix(landing.before) else { return nil }
        let typed = now.before.dropFirst(landing.before.count)
        return typed.allSatisfy(isWordCharacter) ? typed : nil
    }

    private static func replaceWord(_ touch: Touch, typed: Substring, with word: String, learns: String?) -> Outcome {
        guard let (count, late) = wordBeforeCursor(touch.field.before, startingWith: touch.bar.currentWord) else {
            return .refused(.textChanged)
        }
        let added = late + typed.count
        // The typed word itself: with a letter more it is no longer what was touched.
        if word == touch.bar.currentWord, added > 0 { return .refused(.letterAdded) }
        if touch.slot == 0, touch.bar.mode == .corrections || touch.bar.mode == .candidates {
            return Outcome(action: .keepTypedWord(word), learns: learns)
        }
        return Outcome(action: .replaceWord(with: word, deleteCount: count + typed.count), learns: learns)
    }

    /// The length of the word that ends `before` and starts with `start`, the word the bar was
    /// computed from, and how many letters it has past it: the bar follows the field by a few
    /// milliseconds. Nil when the field's last word is another one.
    private static func wordBeforeCursor(_ before: String, startingWith start: String) -> (count: Int, late: Int)? {
        var head = before
        var late = 0
        while true {
            if case .ok(let count) = AutocorrectReplacement.check(context: head, word: start) {
                return (count + late, late)
            }
            guard let last = head.last, isWordCharacter(last) else { return nil }
            head.removeLast()
            late += 1
        }
    }

    private static func endsMidWord(_ text: String) -> Bool {
        text.last.map(isWordCharacter) ?? false
    }

    private static func isWordCharacter(_ character: Character) -> Bool {
        character.isLetter || character.isNumber
    }
}
