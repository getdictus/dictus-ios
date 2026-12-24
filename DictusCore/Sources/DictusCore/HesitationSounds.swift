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

    /// The French sounds, and the English ones an engine writes in French speech. Not "mm",
    /// which in French is only the millimetre.
    private static let frenchSounds = ["eu+h+", "heu+", "hum+", "hm+", "mm+h+", "uh+", "um+", "uhm+", "erm+"]

    /// In capitals these are names, not sounds: "HM Treasury", "UM Montpellier".
    private static let acronyms: Set<String> = ["HM", "MM", "UH", "UM"]

    /// Right after a number these are units: "a 5 mm screw".
    private static let units: Set<String> = ["hm", "mm"]

    /// `text` without its hesitation sounds. Empty when it held nothing else.
    ///
    /// - Parameter keeping: words to leave as written: the user's own vocabulary.
    public static func removed(from text: String, languageCode: String?, keeping: Set<String> = []) -> String {
        guard let language = SpokenNumbers.Language(code: languageCode) else { return text }
        let pattern = "^(?:" + (language == .french ? frenchSounds : englishSounds).joined(separator: "|") + ")$"
        let sentence = SpokenNumberSentence(text)
        let words = sentence.words
        // gaps[i] comes before word i, gaps[i + 1] after it.
        let gaps = words.map(\.gapBefore) + [sentence.trailing]

        let isSound = words.indices.map { index in
            let word = words[index].text
            return word.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
                && !acronyms.contains(word) && !keeping.contains(word)
                && (index == 0 || !gluesWords(gaps[index]))
                && (index == words.count - 1 || !gluesWords(gaps[index + 1]))
                && !isQuoted(before: gaps[index], after: gaps[index + 1])
                && !(units.contains(word) && index > 0 && words[index - 1].text.allSatisfy(\.isNumber)
                     && gaps[index].allSatisfy(\.isWhitespace))
        }
        guard isSound.contains(true) else { return text }

        var output = ""
        var gap = gaps[0]
        var capitalizesNext = false
        for (index, word) in words.map(\.text).enumerated() {
            if isSound[index] {
                // A capital that opened a sentence passes to the word that now opens it.
                let opensSentence = output.isEmpty || hasMark(gap)
                if opensSentence, word.first?.isUppercase == true { capitalizesNext = true }
                if !output.isEmpty { gap = merged(gap, gaps[index + 1]) }
            } else {
                let takesCapital = capitalizesNext && word == word.lowercased() && !keeping.contains(word)
                output += gap + (takesCapital ? word.prefix(1).uppercased() + word.dropFirst() : word)
                capitalizesNext = false
                gap = gaps[index + 1]
            }
        }
        guard !output.isEmpty else { return "" }
        guard isSound.last == true else { return output + gap }
        // A sound that ended the text leaves its full stop, never a comma or a space.
        return hasMark(gap) ? (output + gap).trimmingCharacters(in: .whitespacesAndNewlines) : output
    }

    /// The one gap that replaces the two around a removed sound. A full stop, a question mark
    /// or any other mark wins over a comma, and the sound's own comma goes with it:
    /// "un petit euh, peut-être" → "un petit peut-être".
    private static func merged(_ before: String, _ after: String) -> String {
        hasMark(before) || !hasMark(after) ? before : after
    }

    /// Whether `gap` holds more than spaces, commas and dashes.
    private static func hasMark(_ gap: String) -> Bool {
        gap.contains { !" \u{A0}\u{202F},-–—".contains($0) }
    }

    /// Whether `gap` makes one word of its two sides: "uh-huh", "d'euh", "5um".
    private static func gluesWords(_ gap: String) -> Bool {
        ["", "-", "'", "’"].contains(gap)
    }

    /// A sound between marks that come in pairs is quoted, not hesitated: « il a dit "euh" ».
    private static func isQuoted(before: String, after: String) -> Bool {
        hasMark(before) && after.contains { "«»“”\"()[]".contains($0) }
    }
}
