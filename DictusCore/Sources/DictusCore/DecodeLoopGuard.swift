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
/// A decode that ended by itself (EOS) at a speakable rate is returned unchanged, character for
/// character: "zéro" twelve times may be a code being dictated. Otherwise:
/// 1. **Repetition**: the same phrase at least `minimumOccurrences` times in a row, over at
///    least `minimumRepeatedWords` words, is kept once. Needs a decode out of budget, or more
///    words than the audio can hold.
/// 2. **Duration cap**: a decode out of budget that still holds more words than anyone can say
///    in the audio's length (`maximumWordsPerSecond`) stops at that ceiling. Never applied to a
///    decode that ended by itself.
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

    /// `text` without its runaway part, and what was cut (`nil`: nothing).
    ///
    /// - Parameters:
    ///   - audioSeconds: the length of the audio `text` was decoded from.
    ///   - isCapped: the decoder ran out of budget instead of ending by itself.
    ///   - language: the language the decode was forced to, `nil` when detected.
    public static func guarded(
        _ text: String, audioSeconds: Double, isCapped: Bool, language: String?
    ) -> (text: String, cut: Cut?) {
        let before = units(of: text, language: language)
        let ceiling = Int((max(0, audioSeconds) * maximumWordsPerSecond).rounded(.up))
        guard isCapped || words(in: before[...]) > ceiling else { return (text, nil) }

        var result = text
        var kept = before
        var cause: Cause?
        while let run = repeatedRun(in: kept) {
            result.removeSubrange(kept[run.lowerBound].end..<kept[run.upperBound].end)
            kept = units(of: result, language: language)
            cause = .repetition
        }
        if isCapped, words(in: kept[...]) > ceiling {
            var count = kept.count
            while words(in: kept.prefix(count)) > ceiling { count -= 1 }
            result = count == 0 ? "" : String(result[..<kept[count - 1].end])
            kept = Array(kept.prefix(count))
            cause = cause ?? .durationCap
        }
        guard let cause else { return (text, nil) }

        // A cut inside a sentence leaves the comma that led to the next occurrence.
        while let last = result.last, last.isWhitespace || ",;:、，・".contains(last) { result.removeLast() }
        return (result, Cut(cause: cause, wordsBefore: words(in: before[...]), wordsAfter: words(in: kept[...])))
    }

    /// Whether a phrase is repeated like a loop anywhere in `text`. A suspicion, not a verdict:
    /// people also dictate codes.
    public static func hasRepeatedRun(_ text: String, language: String?) -> Bool {
        repeatedRun(in: units(of: text, language: language)) != nil
    }

    // MARK: - Repetition

    /// The first repeated run, as the last unit of its first occurrence and its last unit:
    /// what lies between the two ends is what to remove.
    private static func repeatedRun(in units: [Unit]) -> ClosedRange<Int>? {
        guard units.count >= minimumOccurrences else { return nil }
        // Shortest phrase first: the period of a loop, not a multiple of it.
        for period in 1...(units.count / minimumOccurrences) {
            var start = 0
            for index in period...units.count {
                if index < units.count, units[index].folded == units[index - period].folded { continue }
                let run = units[start..<index]
                if run.count / period >= minimumOccurrences, words(in: run) >= minimumRepeatedWords {
                    // The budget can end inside a word: "qu" for "qu'est-ce".
                    let endsInsideAWord = index == units.count - 1
                        && units[index - period].folded.hasPrefix(units[index].folded)
                    return (start + period - 1)...(endsInsideAWord ? index : index - 1)
                }
                start = index - period + 1
            }
        }
        return nil
    }

    // MARK: - Units

    /// A word; or, in a language that does not put its spaces between words, what it does write
    /// apart: a character in Chinese and Japanese, a syllable in Vietnamese.
    private struct Unit {
        /// Letters and digits, lowercased: "Est," and "est" are the same word.
        let folded: String
        /// End of the unit in the text, its punctuation included.
        var end: String.Index
        /// 2 for a word, 1 for a character or a syllable: those languages take about two for
        /// one word, and a fast talker says more than 8 a second.
        let halfWords: Int
    }

    private static func words(in units: ArraySlice<Unit>) -> Int {
        (units.reduce(0) { $0 + $1.halfWords } + 1) / 2
    }

    private static func units(of text: String, language: String?) -> [Unit] {
        let halfWordsPerSpacedUnit = language == "vi" ? 1 : 2
        var units: [Unit] = []
        var wordStart: String.Index?

        func closeWord(at end: String.Index) {
            guard let start = wordStart else { return }
            wordStart = nil
            let folded = text[start..<end].lowercased().filter { $0.isLetter || $0.isNumber }
            if !folded.isEmpty {
                units.append(Unit(folded: folded, end: end, halfWords: halfWordsPerSpacedUnit))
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

    /// Kana and Han, not their punctuation ("・"). Korean is written with spaces.
    private static func isWrittenWithoutSpaces(_ character: Character) -> Bool {
        guard character.isLetter, let scalar = character.unicodeScalars.first else { return false }
        switch scalar.value {
        case 0x3040...0x30FF, 0x3400...0x4DBF, 0x4E00...0x9FFF, 0xF900...0xFAFF, 0x20000...0x2FA1F: return true
        default: return false
        }
    }
}
