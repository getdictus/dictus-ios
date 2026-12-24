// DictusCore/Sources/DictusCore/HesitationSounds.swift
// Takes "euh", "hum", "um" out of a dictation and closes the gap they leave (#1376).
import Foundation

/// The hesitation pass: "un petit, euh, peut-être" → "un petit, peut-être",
/// "Euh, je pense" → "Je pense".
///
/// It removes pure sounds and nothing else. "ben", "bah", "hein", "bon", "voilà", "tu vois",
/// "like" and "you know" carry meaning (#602) and always stay. It never adds a word.
///
/// Only in French and English: "um" is a common word in German and in Portuguese, so any
/// other language is returned unchanged.
///
/// It runs in DictusApp right after `SpokenNumbers`, for every dictation, with no switch
/// (`DictationTranscript.withoutHesitations`).
public enum HesitationSounds {

    /// Each sound with its lengthened forms ("ummm", "hmmm"), lowercased. The English list is
    /// the Mac app's. "hum" is not in it: in English it is a word ("the hum of the fridge").
    private static let englishSounds = ["uh+", "um+", "uhm+", "erm+", "hm+", "mm+"]

    /// The French sounds. Not the English ones: Pierre approved these five only.
    private static let frenchSounds = ["eu+h+", "heu+", "hum+", "hm+", "mm+h+"]

    /// In capitals these are names, not sounds: "HM Treasury", "UM Montpellier".
    private static let acronyms: Set<String> = ["HM", "MM", "UH", "UM"]

    /// Right after a number, in digits or in words, these are units: "a 5 mm screw", "five mm".
    private static let units: Set<String> = ["hm", "mm"]

    /// `text` without its hesitation sounds. Empty when it held nothing else.
    ///
    /// - Parameter protecting: UTF-8 ranges of `text` to leave as written, in ascending order:
    ///   what the custom vocabulary wrote.
    public static func removed(from text: String, languageCode: String?, protecting: [Range<Int>] = []) -> String {
        guard let language = SpokenNumbers.Language(code: languageCode) else { return text }
        let pattern = "^(?:" + (language == .french ? frenchSounds : englishSounds).joined(separator: "|") + ")$"
        let sentence = SpokenNumberSentence(text, protecting: protecting)
        let words = sentence.words
        // gaps[i] comes before word i, gaps[i + 1] after it.
        let gaps = words.map(\.gapBefore) + [sentence.trailing]

        let lexicon = SpokenNumberLexicon.lexicon(for: language)
        var isSound: [Bool] = []
        for index in words.indices {
            let word = words[index].text
            // The word this one will follow once the sounds between them are gone.
            let previous = isSound.lastIndex(of: false).map { words[$0].text } ?? ""
            let followsNumber = previous.first?.isNumber == true || lexicon.isNumberWord(previous.lowercased())
            isSound.append(
                word.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
                    && !acronyms.contains(word) && !words[index].isProtected
                    && (index == 0 || !gluesWords(gaps[index]))
                    && (index == words.count - 1 || !gluesWords(gaps[index + 1]))
                    && !isQuoted(before: gaps[index], after: gaps[index + 1])
                    && !(units.contains(word) && followsNumber && gaps[index].allSatisfy(\.isWhitespace))
            )
        }
        guard isSound.contains(true) else { return text }

        var output = ""
        var gap = gaps[0]
        var capitalizesNext = false
        for index in words.indices {
            let word = words[index].text
            if isSound[index] {
                // A capital that opened a sentence passes to the word that now opens it.
                let opensSentence = output.isEmpty || strength(of: gap) >= .mark || !split(gap).opening.isEmpty
                if opensSentence, word.first?.isUppercase == true { capitalizesNext = true }
                // Not past a closing quote: "We go. Um" she said.
                if !output.isEmpty, gaps[index + 1].range(of: closingMark, options: .regularExpression) != nil {
                    capitalizesNext = false
                }
                gap = merged(gap, gaps[index + 1], opensText: output.isEmpty)
            } else {
                let takesCapital = capitalizesNext && word == word.lowercased() && !words[index].isProtected
                output += gap + (takesCapital ? word.prefix(1).uppercased() + word.dropFirst() : word)
                capitalizesNext = false
                gap = gaps[index + 1]
            }
        }
        guard !output.isEmpty else { return "" }
        guard isSound.last == true else { return output + gap }
        // A sound that ended the text leaves its full stop or its quote, never a comma or a space.
        return (output + gap).replacingOccurrences(of: #"[\s,\-–—]+$"#, with: "", options: .regularExpression)
    }

    /// How much a gap separates its two sides, quotes and brackets aside.
    private enum Strength: Int, Comparable {
        case comma, dash, mark, terminator

        static func < (left: Strength, right: Strength) -> Bool { left.rawValue < right.rawValue }
    }

    private static func strength(of gap: String) -> Strength {
        if gap.contains(where: { ".!?…".contains($0) }) { return .terminator }
        if gap.contains(where: { !" \u{A0}\u{202F},-\u{2010}\u{2011}–—«»“”‘’()[]\"".contains($0) }) { return .mark }
        return gap.contains { "-\u{2010}\u{2011}–—".contains($0) } ? .dash : .comma
    }

    /// The one gap that replaces the two around a removed sound. The stronger separator stays,
    /// the first one when they are equal, so the sound's own comma goes with it:
    /// "un petit euh, peut-être" → "un petit peut-être". Every quote and bracket belongs to the
    /// words around the sound and stays: “red”, um. → “red”.
    private static func merged(_ before: String, _ after: String, opensText: Bool) -> String {
        let (left, opened) = split(before)
        let (right, opening) = split(after)
        let closing = right.range(of: closingMark, options: .regularExpression)?.lowerBound
        // Nothing comes before the sound in its sentence or its quote: its own marks go.
        if opensText || !opened.isEmpty {
            return before + (closing.map { String(right[$0...]) } ?? "") + opening
        }
        // `closed` ends with the last quote or bracket the previous words close.
        let closedEnd = left.range(of: "^.*(?:\(closingMark))", options: .regularExpression)?.upperBound ?? left.startIndex
        let closed = String(left[..<closedEnd])
        let separator = String(left[closedEnd...])
        guard let closing else {
            guard strength(of: right) > strength(of: separator) else { return before + opening }
            // “Stop!” um. → “Stop!”: the sentence already has its end.
            let isEnded = strength(of: closed) == .terminator && strength(of: right) == .terminator
            // “Red,” um. → “Red”.
            let quoted = closed.replacingOccurrences(of: "^,(?=\(closingMark))", with: "", options: .regularExpression)
            return quoted + (isEnded ? " " : right) + opening
        }
        // Only the end of a sentence stays before a closing mark: (now! Um) → (now!).
        let end = [separator, String(right[..<closing])].first { strength(of: $0) == .terminator } ?? ""
        return closed + end.replacingOccurrences(of: "\\s+$", with: "", options: .regularExpression)
            + right[closing...] + opening
    }

    /// A gap, and the quotes and brackets at its end that open what follows.
    private static func split(_ gap: String) -> (separator: String, opening: String) {
        guard let start = gap.range(of: openingMarks, options: .regularExpression)?.lowerBound else { return (gap, "") }
        return (String(gap[..<start]), String(gap[start...]))
    }

    /// The quotes and brackets that end a gap and open what follows, inner spacing included.
    /// A straight quote opens after a space and closes otherwise.
    private static let openingMarks = #"(?:[«“‘(\[]|(?<=\s)")[«“‘(\["\s]*$"#
    private static let closingMark = #"\s*[»”’)\]]|(?<!\s)""#

    /// Whether `gap` makes one word of its two sides: "uh-huh" (with any hyphen), "d'euh", "5um".
    private static func gluesWords(_ gap: String) -> Bool {
        ["", "-", "\u{2010}", "\u{2011}", "'", "’"].contains(gap)
    }

    /// Whether the sound stands alone in quotes or brackets, « il a dit "euh" »: then it is
    /// quoted, not hesitated. Its own punctuation may come before the closing mark: “Um,”.
    private static func isQuoted(before: String, after: String) -> Bool {
        let pairs: [Character: Character] = ["«": "»", "“": "”", "‘": "’", "(": ")", "[": "]"]
        let inner = after.drop { ".,!?…".contains($0) }
        if before.last == "\"" { return inner.first == "\"" }
        guard let opener = before.last(where: { !$0.isWhitespace }), let closer = pairs[opener] else { return false }
        return after.first { !$0.isWhitespace && !".,!?…".contains($0) } == closer
    }
}
