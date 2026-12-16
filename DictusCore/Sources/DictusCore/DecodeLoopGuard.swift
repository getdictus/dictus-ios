// DictusCore/Sources/DictusCore/DecodeLoopGuard.swift
// #1276: what a speech decoder stuck in a loop is allowed to write.
import Foundation

/// Cuts the runaway end of a transcript whose decoder looped.
///
/// WHY: an autoregressive decoder can repeat a phrase until its token budget runs out. Cohere
/// Nano did on a real dictation: 6.8 s of audio gave 124 words of "qu'est-ce qu'il est".
/// FluidAudio applies no repetition penalty to this model and gives every window the same
/// budget (251 tokens), whatever the length of the audio.
///
/// Two rules, in this order:
/// 1. **Repetition**: the text ends on the same phrase at least `minimumOccurrences` times in
///    a row, over at least `minimumRepeatedWords` words. One occurrence is kept.
/// 2. **Duration cap**: what is left holds more words than anyone can say in the audio's
///    length (`maximumWordsPerSecond`). The text stops at the ceiling.
///
/// A text neither rule applies to is returned unchanged, character for character.
public enum DecodeLoopGuard {

    /// The rule that cut the text. `repetition` when both did.
    public enum Cause: String, Sendable {
        case repetition
        case durationCap
    }

    /// What was cut, for the log: counts only, never the text.
    public struct Cut: Equatable, Sendable {
        public let cause: Cause
        public let wordsBefore: Int
        public let wordsAfter: Int
    }

    /// The ceiling of the duration cap. Everyday dictation is around 2 to 3 words per second
    /// and a very fast talker about 5, so 8 leaves real speech alone while staying under half
    /// of what the loop produced (124 words in 6.8 s, 18 per second).
    public static let maximumWordsPerSecond = 8.0

    /// Occurrences in a row from which a phrase is a loop. High on purpose: people do say
    /// "non, non, non, non" or "un deux trois" four times to test a microphone, and a loop
    /// runs to the end of the budget, dozens of occurrences.
    static let minimumOccurrences = 6
    /// Words the repeated run must cover, so a short word needs more than six in a row.
    static let minimumRepeatedWords = 12

    /// `text` without its runaway end, and what was cut (`nil`: nothing).
    ///
    /// - Parameter audioSeconds: the length of the audio `text` was decoded from.
    public static func guarded(_ text: String, audioSeconds: Double) -> (text: String, cut: Cut?) {
        let all = units(of: text)
        var kept = all[...]
        var cause: Cause?
        if let count = unitsKeptOfALoop(in: all) {
            kept = all.prefix(count)
            cause = .repetition
        }
        let ceiling = unitsWithinCap(of: kept, audioSeconds: audioSeconds)
        if ceiling < kept.count {
            kept = kept.prefix(ceiling)
            cause = cause ?? .durationCap
        }
        guard let cause else { return (text, nil) }

        // A cut inside a sentence leaves the comma that led to the next occurrence.
        var end = kept.last?.end ?? text.startIndex
        while end > text.startIndex, ",;:、，".contains(text[text.index(before: end)]) {
            end = text.index(before: end)
        }
        return (String(text[..<end]),
                Cut(cause: cause, wordsBefore: words(in: all[...]), wordsAfter: words(in: kept)))
    }

    // MARK: - Rules

    /// Units to keep when the text ends on a repeated phrase: everything before the run, and
    /// one occurrence. `nil` when it does not.
    private static func unitsKeptOfALoop(in units: [Unit]) -> Int? {
        guard units.count >= minimumOccurrences else { return nil }
        // Shortest phrase first: the period of a loop, not a multiple of it.
        for period in 1...(units.count / minimumOccurrences) {
            // Walks back while each unit equals the one a period later, so a last occurrence
            // the budget stopped halfway belongs to the run too.
            var start = units.count - period
            while start > 0, units[start - 1].folded == units[start - 1 + period].folded { start -= 1 }
            let run = units[start...]
            if run.count / period >= minimumOccurrences, words(in: run) >= minimumRepeatedWords {
                return start + period
            }
        }
        return nil
    }

    /// How many of `units` fit under the duration cap.
    private static func unitsWithinCap(of units: ArraySlice<Unit>, audioSeconds: Double) -> Int {
        let budget = Int((max(0, audioSeconds) * maximumWordsPerSecond).rounded(.up)) * 2
        var spent = 0
        for (count, unit) in units.enumerated() {
            spent += unit.halfWords
            if spent > budget { return count }
        }
        return units.count
    }

    // MARK: - Units

    /// A word, or one character of a script written without spaces (Chinese, Japanese).
    private struct Unit {
        /// Letters and digits, lowercased: "Est," and "est" are the same word.
        let folded: String
        /// End of the unit in the text, its punctuation included.
        var end: String.Index
        /// 2 for a word, 1 for a Chinese or Japanese character: those languages take about
        /// two characters for one word, and a fast talker says more than 8 characters a second.
        let halfWords: Int
    }

    private static func words(in units: ArraySlice<Unit>) -> Int {
        (units.reduce(0) { $0 + $1.halfWords } + 1) / 2
    }

    private static func units(of text: String) -> [Unit] {
        var units: [Unit] = []
        var wordStart: String.Index?

        func closeWord(at end: String.Index) {
            guard let start = wordStart else { return }
            wordStart = nil
            let folded = text[start..<end].lowercased().filter { $0.isLetter || $0.isNumber }
            if !folded.isEmpty {
                units.append(Unit(folded: folded, end: end, halfWords: 2))
            } else if !units.isEmpty {
                // Punctuation standing alone ("est ?") goes with the word before it.
                units[units.count - 1].end = end
            }
        }

        for index in text.indices {
            let character = text[index]
            if character.isWhitespace {
                closeWord(at: index)
            } else if isWrittenWithoutSpaces(character) {
                closeWord(at: index)
                units.append(Unit(folded: String(character), end: text.index(after: index), halfWords: 1))
            } else if wordStart == nil {
                wordStart = index
            }
        }
        closeWord(at: text.endIndex)
        return units
    }

    /// Kana and Han. Korean is written with spaces.
    private static func isWrittenWithoutSpaces(_ character: Character) -> Bool {
        guard let scalar = character.unicodeScalars.first else { return false }
        switch scalar.value {
        case 0x3040...0x30FF, 0x3400...0x4DBF, 0x4E00...0x9FFF, 0xF900...0xFAFF, 0x20000...0x2FA1F: return true
        default: return false
        }
    }
}
