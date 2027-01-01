// DictusCore/Sources/DictusCore/SpokenNumbers/SpokenNumbers.swift
// Writes numbers dictated in words as digits, narrowly and deterministically (#1068, option C).
import Foundation

/// The spoken-number pass: "mille soixante-cinq" → "1065", "quatorze heures trente" →
/// "14 h 30", "le sept décembre" → "le 7 décembre", in French and English.
///
/// ### Why it exists
///
/// Nemotron writes every number in words, and Parakeet leaves a few English ones ("three
/// PRs", "two thirty"). The #1068 diagnosis measured NeMo's full inverse normalization on
/// Parakeet's own outputs and found it damaged 23 of 76 dictations (`plus` → `+`, `at` →
/// `@`, wrong ordinals), so this pass converts only what is listed and leaves every other
/// word alone. No model, no dependency.
///
/// ### What converts
///
/// A run of number words ("span") is read as one or more cardinals
/// (`SpokenNumberParser`). A cardinal is written in digits only when one of these holds:
/// - it is compound: two words or more ("vingt-trois", "trois cents");
/// - its value is 13 or more ("quinze", "vingt");
/// - it is followed by a unit, a percent, a month or an acronym ("trois euros", "trois
///   PR"), or it is the day of an English date ("December seven");
/// - it comes right after a numbering word ("numéro cinq", "page trois", "issue five",
///   `SpokenNumberLexicon.numberingWords`).
///
/// Never: the article ("un", "une", "one") or a scale word alone ("Mille excuses", "a
/// hundred", "des millions"), an ordinal outside a date ("premier ministre"), compound ones
/// included ("vingt-deuxième", "twenty-first"), or an idiom of
/// `SpokenNumberLexicon.idioms` ("cent fois"). "deux ou trois choses" stays: each number is
/// small, simple and followed by nothing that counts. Nor a span that touches a digit run
/// ("5 cent 6 euros", "2 millions", #1221): the engine wrote that number half in digits, and
/// it stays as written. Only the day of an English date may touch its digit year.
///
/// Dates, times, decimals, percents and phone numbers are the small rules of
/// `SpokenNumberRules`, each with its own trigger.
///
/// ### Where it runs
///
/// In DictusApp, on the transcript, right after the custom vocabulary and before the hand-off
/// and the polish (`DictationTranscript.withSpokenNumbers`), for every dictation on every build:
/// its Experiments switch was removed on 2026-12-21 (Pierre).
public enum SpokenNumbers {

    /// The languages the pass knows. Any other leaves the text unchanged.
    public enum Language: Equatable, Sendable {
        case french
        case english

        /// From a language code: "fr", "fr-FR", "en-US"… Nil for any other language.
        public init?(code: String?) {
            guard let prefix = code?.lowercased().prefix(2) else { return nil }
            switch prefix {
            case "fr": self = .french
            case "en": self = .english
            default: return nil
            }
        }
    }

    /// `text` with its spoken numbers written in digits, or `text` itself when the language
    /// is not French or English or nothing converts.
    ///
    /// - Parameter protecting: UTF-8 ranges of `text` to copy as written, in ascending order:
    ///   what the custom vocabulary wrote (`VocabularyReplacer.Outcome.writtenRanges`).
    public static func converted(_ text: String, languageCode: String?, protecting: [Range<Int>] = []) -> String {
        outcome(text, languageCode: languageCode, protecting: protecting).text
    }

    public static func converted(_ text: String, language: Language, protecting: [Range<Int>] = []) -> String {
        outcome(text, language: language, protecting: protecting).text
    }

    /// The converted text, and where the ranges of `protecting` are in it, symbols included:
    /// digits are shorter than words, so every offset after a number moves (#1376).
    static func outcome(_ text: String, languageCode: String?,
                        protecting: [Range<Int>]) -> (text: String, protected: [Range<Int>]) {
        guard let language = Language(code: languageCode) else { return (text, protecting) }
        return outcome(text, language: language, protecting: protecting)
    }

    private static func outcome(_ text: String, language: Language,
                                protecting: [Range<Int>]) -> (text: String, protected: [Range<Int>]) {
        let sentence = SpokenNumberSentence(text, protecting: protecting)
        guard !sentence.words.isEmpty else { return (text, protecting) }
        let rewritten = SpokenNumberRules(sentence: sentence, lexicon: .lexicon(for: language), isFrench: language == .french)
            .rewritten()
        let protected = protecting.map { range in
            let shift = rewritten.shifts.last { $0.end <= range.lowerBound }?.shift ?? 0
            return (range.lowerBound + shift)..<(range.upperBound + shift)
        }
        return (rewritten.text, protected)
    }
}

/// A text cut into words and the separators between them, so a rewrite of some words can put
/// every other character back exactly as it was.
struct SpokenNumberSentence {

    struct Word {
        /// As written.
        let text: String
        /// Lowercased, for the lexicon. Empty for a protected word: no lexicon holds the
        /// empty string, so no rule can read the word as a number, take it into a span or
        /// rewrite it.
        let key: String
        /// The characters between the previous word (or the start) and this one.
        let gapBefore: String

        var isProtected: Bool { key.isEmpty }
    }

    let words: [Word]
    /// The characters after the last word.
    let trailing: String

    /// A word is a run of letters, or a run of digits, or one of the symbols a unit can be
    /// written with (€, $, %, °). Everything else is separator.
    ///
    /// - Parameters:
    ///   - protecting: UTF-8 ranges of `text`, ascending; a word touching one is protected.
    ///   - keepsSpansWhole: makes each range one protected word, its symbols and spaces
    ///     included ("@alice"), instead of protecting the words in it.
    init(_ text: String, protecting: [Range<Int>] = [], keepsSpansWhole: Bool = false) {
        var words: [Word] = []
        var gap = ""
        var current = ""
        var currentKind: Kind?
        var remaining = protecting[...]
        /// The UTF-8 offset of the end of `current`.
        var offset = 0

        func flush() {
            guard !current.isEmpty else { return }
            let start = offset - current.utf8.count
            while let first = remaining.first, first.upperBound <= start { remaining.removeFirst() }
            let isProtected = remaining.first.map { $0.lowerBound < offset } ?? false
            words.append(Word(text: current, key: isProtected ? "" : current.lowercased(), gapBefore: gap))
            gap = ""
            current = ""
            currentKind = nil
        }

        var spans = keepsSpansWhole ? protecting[...] : []
        for character in text {
            while let span = spans.first, span.upperBound <= offset {
                flush()
                spans.removeFirst()
            }
            let isInSpan = spans.first.map { $0.contains(offset) } ?? false
            let kind = isInSpan ? .span : Kind(character)
            if let kind, kind == currentKind, kind != .symbol {
                current.append(character)
            } else if let kind {
                flush()
                current.append(character)
                currentKind = kind
            } else {
                flush()
                gap.append(character)
            }
            offset += character.utf8.count
        }
        flush()
        self.words = words
        self.trailing = gap
    }

    private enum Kind {
        case letters
        case digits
        case symbol
        /// A whole protected range.
        case span

        init?(_ character: Character) {
            if character.isLetter {
                self = .letters
            } else if character.isNumber {
                self = .digits
            } else if "€$%°".contains(character) {
                self = .symbol
            } else {
                return nil
            }
        }
    }

    /// The words `range` with the gaps between them, as written.
    func original(_ range: Range<Int>) -> String {
        range.map { index in index == range.lowerBound ? words[index].text : words[index].gapBefore + words[index].text }
            .joined()
    }

    /// Whether the gap before word `index` lets it continue a number: one or more spaces, or
    /// one hyphen. A comma, a full stop or a new line ends the number.
    func joinsNumber(_ index: Int) -> Bool {
        let gap = words[index].gapBefore
        return gap == "-" || (!gap.isEmpty && gap.allSatisfy { $0 == " " })
    }
}
