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

    /// The two-letter forms are also units, "in mm", so they go only where a pause is clear.
    private static let shortForms: Set<String> = ["hm", "mm"]

    /// The units that "mm" and "hm" are listed with: "cm, mm, km".
    private static let otherUnits: Set<String> = ["nm", "µm", "μm", "cm", "dm", "m", "km", "inch", "inches"]

    /// `text` without its hesitation sounds. Empty when it held nothing else.
    ///
    /// In doubt the text stays: a sound left in is a small fault, a lost word or symbol is not.
    /// Beside a sound, only spaces, commas and the marks of `merged` can go.
    ///
    /// - Parameter protecting: UTF-8 ranges of `text` to leave as written, in ascending order:
    ///   what the custom vocabulary wrote.
    public static func removed(from text: String, languageCode: String?, protecting: [Range<Int>] = []) -> String {
        outcome(text, languageCode: languageCode, protecting: protecting).text
    }

    /// The cleaned text, and where the ranges of `protecting` are in it, for `HesitationRepeats`.
    static func outcome(_ text: String, languageCode: String?,
                        protecting: [Range<Int>]) -> (text: String, protected: [Range<Int>]) {
        guard let language = SpokenNumbers.Language(code: languageCode) else { return (text, protecting) }
        let pattern = "^(?:" + (language == .french ? frenchSounds : englishSounds).joined(separator: "|") + ")$"
        let sentence = SpokenNumberSentence(text, protecting: protecting, keepsSpansWhole: true)
        let words = sentence.words
        // gaps[i] comes before word i, gaps[i + 1] after it.
        let gaps = words.map(\.gapBefore) + [sentence.trailing]

        let isSound = words.indices.map { index in
            let word = words[index].text
            return word.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
                && !acronyms.contains(word) && !words[index].isProtected
                && standsAlone(before: gaps[index], after: gaps[index + 1], isFirst: index == 0, isLast: index == words.count - 1)
                && !isQuoted(before: gaps[index], after: gaps[index + 1])
                && (!shortForms.contains(word.lowercased()) || isPause(at: index, words: words, gaps: gaps))
        }
        guard isSound.contains(true) else { return (text, protecting) }

        var output = ""
        var protected: [Range<Int>] = []
        var gap = gaps[0]
        var capitalizesNext = false
        for index in words.indices {
            let word = words[index].text
            let after = gaps[index + 1]
            if isSound[index] {
                let left = Before(gap, opensText: output.isEmpty)
                let right = After(after, endsText: index == words.count - 1)
                // A capital that opened a sentence passes to the word that now opens it, but
                // not past a closing quote: "We go. Um" she said.
                if left.opensSentence, word.first?.isUppercase == true { capitalizesNext = true }
                if !output.isEmpty, right.closes { capitalizesNext = false }
                gap = merged(left, right)
            } else {
                let takesCapital = capitalizesNext && word == word.lowercased() && !words[index].isProtected
                    && isPlainWord(word, before: gap, after: after, isLast: index == words.count - 1)
                output += gap + (takesCapital ? word.prefix(1).uppercased() + word.dropFirst() : word)
                if words[index].isProtected {
                    protected.append(output.utf8.count - word.utf8.count..<output.utf8.count)
                }
                capitalizesNext = false
                gap = after
            }
        }
        // Nothing but sounds and punctuation is silence; an emoji beside them is not.
        if output.isEmpty, !gap.contains(where: { !isSeparator($0) && !quotes.contains($0) }) { return ("", []) }
        guard isSound.last == true else { return (output + gap, protected) }
        // A sound that ended the text leaves its full stop or its quote, never a comma or a space.
        let ended = (output + gap)
            .replacingOccurrences(of: #"[ \t\u00A0\u202F,\-‐‑–—]+$"#, with: "", options: .regularExpression)
        return (ended, protected)
    }

    // MARK: - Is it a sound?

    /// Whether nothing is attached to the word: "uh-huh", "d'euh", "@um", "um.com" and "mm/s"
    /// are not hesitations. Dashes and dots may touch it: "I—um—think", "well...um...yes".
    private static func standsAlone(before: String, after: String, isFirst: Bool, isLast: Bool) -> Bool {
        let free = #"^(?:,|–|—|…|\.{2,})$"#
        func isFree(_ gap: String) -> Bool {
            gap.contains(where: \.isWhitespace) || gap.range(of: free, options: .regularExpression) != nil
        }
        return (isFirst || isFree(before)) && (isLast || isFree(after))
            && before.range(of: #"(?:^|[\s,–—…«“‘(\["]|\.\.)$"#, options: .regularExpression) != nil
            && after.range(of: #"^(?:$|[\s,;:.!?–—…»”’)\]"])"#, options: .regularExpression) != nil
    }

    /// Whether the sound stands alone in quotes or brackets, « il a dit "euh" »: then it is
    /// quoted, not hesitated. Its own punctuation may come before the closing mark: “Um,”.
    private static func isQuoted(before: String, after: String) -> Bool {
        let pairs: [Character: Character] = ["«": "»", "“": "”", "‘": "’", "(": ")", "[": "]"]
        let closing = after.first { !$0.isWhitespace && !".,!?…:;".contains($0) }
        if before.last == "\"" { return closing == "\"" }
        guard let opener = before.last(where: { !$0.isWhitespace }), let closer = pairs[opener] else { return false }
        return closing == closer
    }

    /// Whether "mm" or "hm" is a pause and not a unit: it opens a sentence or follows a comma,
    /// a semicolon or a full stop, it has a mark of its own, and no unit is listed beside it.
    /// "Hm, yes" and "five, mm, maybe six", but not "in mm.", "mm is the unit" or "cm, mm, km".
    private static func isPause(at index: Int, words: [SpokenNumberSentence.Word], gaps: [String]) -> Bool {
        func isUnit(_ index: Int) -> Bool {
            // The "m" of "I'm" is not a metre.
            words.indices.contains(index) && otherUnits.contains(words[index].text.lowercased())
                && !["'", "’"].contains(words[index].gapBefore)
        }
        let start = #"[,;.!?…][»”’"]*\s*[«“"]?\s*$"# + (index == 0 ? #"|^\s*[«“"]?\s*$"# : "")
        let isFollowed = index == words.count - 1
            || gaps[index + 1].range(of: #"^\s*[,;:.!?…–—»”"\n-]"#, options: .regularExpression) != nil
        return isFollowed && gaps[index].range(of: start, options: .regularExpression) != nil
            && !isUnit(index - 1) && !isUnit(index + 1)
    }

    // MARK: - What stays around it

    private static let quotes: Set<Character> = ["«", "»", "“", "”", "‘", "’", "(", ")", "[", "]", "\""]

    private static func isMark(_ character: Character) -> Bool { ".!?…;:-‐‑–—".contains(character) }

    /// The only characters that may go with a sound.
    private static func isSeparator(_ character: Character) -> Bool {
        character.isWhitespace || character == "," || isMark(character)
    }

    /// How much a run of separators separates its two sides.
    private enum Strength: Int, Comparable {
        case comma, dash, mark, terminator

        init(_ separator: String) {
            if separator.contains(where: { ".!?…".contains($0) }) {
                self = .terminator
            } else if separator.contains(where: { ";:".contains($0) }) {
                self = .mark
            } else {
                self = separator.contains(where: isMark) ? .dash : .comma
            }
        }

        static func < (left: Strength, right: Strength) -> Bool { left.rawValue < right.rawValue }
    }

    /// The gap before a sound: `kept` up to its last symbol, then only separators.
    private struct Before {
        let kept: String
        let separator: String
        /// Whether the sound opens its text, its quote, its line or its sentence.
        let opens: Bool
        let opensSentence: Bool

        init(_ gap: String, opensText: Bool) {
            let end = gap.lastIndex { !isSeparator($0) }.map(gap.index(after:)) ?? gap.startIndex
            kept = String(gap[..<end])
            separator = String(gap[end...])
            let opensQuote = kept.last.map { "«“‘([".contains($0) } == true
                || kept.range(of: #"(?:^|\s)"$"#, options: .regularExpression) != nil && !separator.contains(where: \.isWhitespace)
            opens = opensText || opensQuote
            // A bracket inside a sentence opens none: "we go (Um, maybe)".
            let opensBracket = kept.last.map { "([".contains($0) } == true && Strength(kept) != .terminator
            opensSentence = opensText || (opensQuote && !opensBracket)
                || Strength(separator) == .terminator || separator.contains(where: \.isNewline)
        }
    }

    /// The gap after a sound: only separators, then `kept` from its first symbol. A mark
    /// attached to what follows is part of it: "-5", ".5", ":)".
    private struct After {
        let separator: String
        let kept: String
        /// Whether `kept` begins with a closing quote or bracket.
        let closes: Bool

        init(_ gap: String, endsText: Bool) {
            var start = gap.firstIndex { !isSeparator($0) } ?? gap.endIndex
            // A mark before a closing quote ends the sentence, « oui, euh ? », but ":)" is a smiley.
            let isClosing = start < gap.endIndex && "»”’)]\"".contains(gap[start])
            if gap[start...].first == ")" && ":;-".contains(gap[..<start].last ?? " ") || !isClosing && (start < gap.endIndex || !endsText) {
                let run = gap[..<start].reversed().prefix(while: isMark).count
                let runStart = gap.index(start, offsetBy: -run)
                if runStart > gap.startIndex, gap[gap.index(before: runStart)].isWhitespace { start = runStart }
            }
            separator = String(gap[..<start])
            kept = String(gap[start...])
            // A straight quote closes unless the next word touches it.
            closes = kept.range(of: #"^(?:[»”’)\]]|"[\s,;:.!?…–—»”’)\]])"#, options: .regularExpression) != nil
                || (endsText && kept.first == "\"")
        }
    }

    /// The one gap that replaces the two around a removed sound: every symbol and line break of
    /// both, and one separator between them. The stronger one stays, the first when they are
    /// equal, so the sound's own comma goes with it: "un petit euh, peut-être" → "un petit
    /// peut-être", “red”, um. → “red”.
    private static func merged(_ left: Before, _ right: After) -> String {
        let breaks = right.separator.firstIndex(where: \.isNewline).map { String(right.separator[$0...]) } ?? ""
        if left.opens { return left.kept + left.separator.trimmed(before: breaks) + breaks + right.kept }
        if right.closes {
            // (now! Um) → (now!), « Oui, euh » → « Oui »
            let strongest = Strength(right.separator) > Strength(left.separator) ? right.separator : left.separator
            let mark = Strength(strongest) >= .mark ? strongest.filter { !$0.isNewline }.trimmed() : ""
            let lines = (left.separator + right.separator).filter(\.isNewline)
            let space = right.separator.reversed().prefix { $0.isWhitespace && !$0.isNewline }
            return left.kept + mark + lines + String(space.reversed()) + right.kept
        }
        let isNewLine = left.separator.contains(where: \.isNewline)
        guard !isNewLine, Strength(right.separator) > Strength(left.separator) else {
            // "yes,um, no" keeps the space of its second gap.
            let needsSpace = left.separator.last?.isWhitespace == false && right.separator.last?.isWhitespace == true
            let separator = left.separator + (needsSpace && breaks.isEmpty ? " " : "")
            return left.kept + separator.trimmed(before: breaks) + breaks + right.kept
        }
        // “Stop!” um. → “Stop!”: the sentence already has its end.
        if Strength(left.kept) == .terminator, Strength(right.separator) == .terminator {
            return left.kept + (breaks.isEmpty ? " " : breaks) + right.kept
        }
        // “red,” um. → “red”.
        let kept = left.kept.replacingOccurrences(of: #"^,(?=\s*[»”’)\]"])"#, with: "", options: .regularExpression)
        return kept + right.separator + right.kept
    }

    /// Whether a capital suits the word: not "@alice", ".gitignore", "--help",
    /// "alice@example.com" or "km/h". An ellipsis before the word is not part of it.
    private static func isPlainWord(_ word: String, before: String, after: String, isLast: Bool) -> Bool {
        let isAttached = (before.last.map { !$0.isWhitespace && !quotes.contains($0) && !isSeparator($0) } ?? false)
            || before.range(of: #"(?:^|[^.])\.$|[:;-]$"#, options: .regularExpression) != nil
        let isAddress = !isLast && !after.contains(where: \.isWhitespace) && after.first.map { "@./_\\:".contains($0) } == true
        return !isAttached && !isAddress && !otherUnits.contains(word) && !shortForms.contains(word)
    }
}

private extension String {
    /// Without the spaces, commas and dashes at its end.
    func trimmed() -> String {
        String(reversed().drop { ($0.isWhitespace && !$0.isNewline) || ",-‐‑–—".contains($0) }.reversed())
    }

    /// Without them only when a line break follows.
    func trimmed(before breaks: String) -> String { breaks.isEmpty ? self : trimmed() }
}
