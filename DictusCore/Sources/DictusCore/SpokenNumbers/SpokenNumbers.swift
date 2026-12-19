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
/// hundred"), an ordinal outside a date ("premier ministre"), or an idiom of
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
/// and the polish (`DictationTranscript.withSpokenNumbers`), only while the Experiments switch
/// is on (`KeyboardFeatureSettings.isSpokenNumbersToDigitsEffective`).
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
    public static func converted(_ text: String, languageCode: String?) -> String {
        guard let language = Language(code: languageCode) else { return text }
        return converted(text, language: language)
    }

    public static func converted(_ text: String, language: Language) -> String {
        let sentence = SpokenNumberSentence(text)
        guard !sentence.words.isEmpty else { return text }
        let rules = SpokenNumberRules(sentence: sentence, lexicon: .lexicon(for: language), isFrench: language == .french)
        let output = rules.rewritten()
        return output
    }
}

/// A text cut into words and the separators between them, so a rewrite of some words can put
/// every other character back exactly as it was.
struct SpokenNumberSentence {

    struct Word {
        /// As written.
        let text: String
        /// Lowercased, for the lexicon.
        let key: String
        /// The characters between the previous word (or the start) and this one.
        let gapBefore: String
    }

    let words: [Word]
    /// The characters after the last word.
    let trailing: String

    /// A word is a run of letters, or a run of digits, or one of the symbols a unit can be
    /// written with (€, $, %, °). Everything else is separator.
    init(_ text: String) {
        var words: [Word] = []
        var gap = ""
        var current = ""
        var currentKind: Kind?

        func flush() {
            guard !current.isEmpty else { return }
            words.append(Word(text: current, key: current.lowercased(), gapBefore: gap))
            gap = ""
            current = ""
            currentKind = nil
        }

        for character in text {
            let kind = Kind(character)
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
        }
        flush()
        self.words = words
        self.trailing = gap
    }

    private enum Kind {
        case letters
        case digits
        case symbol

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
