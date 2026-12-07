// DictusCore/Sources/DictusCore/ProperNounGuard.swift
// Conservative proper-noun detection for autocorrect (issue #199).
//
// WHY: for a keyboard, a false-positive correction is worse than a missed one.
// Names, brands and acronyms are usually not in the dictionary, are edit-
// distance-close to common words, and are typed once — so the correction
// pipeline "fixes" them into dictionary words before user-learning can help
// ("Mathilde" -> "matinée"-class corrections). An unknown capitalized word in
// the middle of a sentence is far more likely an intentional name than a typo:
// preserve it.
//
// WHAT THIS IS NOT: a general named-entity recognizer. The rules are pure
// string analysis, deliberately conservative, and only consulted for words the
// dictionary does not know (the caller checks validity/user-dictionary first).

import Foundation

public enum ProperNounGuard {

    /// Whether an unknown word looks like an intentional proper noun / acronym
    /// that autocorrect must preserve.
    ///
    /// Rules:
    /// - Contains a digit or any non-letter character (apostrophes, hyphens):
    ///   not our call — contraction/split branches own those tokens.
    /// - ALL-CAPS with 2+ letters ("SNCF", "EDF", "GPT"): preserve regardless
    ///   of sentence position — sentence-start capitalization never produces
    ///   all-caps.
    /// - Capitalized word (first letter uppercase, rest lowercase) of 3+
    ///   letters in the MIDDLE of a sentence ("vu Mathilde", "avec Pivi"):
    ///   preserve. At sentence start the capitalization is just autocap
    ///   ("Jai faim" must still correct), so the rule is inactive there.
    /// - `acronymAfterElision` (#1108, « Lettre avant l'apostrophe » on): an
    ///   acronym after an elision too (`isAcronymAfterElision`). False, the
    ///   rules above alone, as before #1108.
    public static func isLikelyProperNoun(word: String, isAtSentenceStart: Bool, acronymAfterElision: Bool = false) -> Bool {
        guard !word.isEmpty else { return false }
        if acronymAfterElision, isAcronymAfterElision(word) { return true }
        guard word.allSatisfy({ $0.isLetter }) else { return false }

        // All-caps acronym: position-independent.
        if word.count >= 2 && word.allSatisfy({ $0.isUppercase }) {
            return true
        }

        // Capitalized word: only meaningful mid-sentence.
        guard !isAtSentenceStart else { return false }
        guard word.count >= 3 else { return false }
        guard let first = word.first, first.isUppercase else { return false }
        guard word.dropFirst().allSatisfy({ $0.isLowercase }) else { return false }
        return true
    }

    /// Whether the part after the elision is an all-caps acronym of 2+ letters (#1108):
    /// `L'IA`, `d'UX`, `l'ONU`. The rule above turns down every word with an apostrophe,
    /// so the trie read `IA` as `ia` and wrote `L'ai`. Only the part after the apostrophe
    /// counts: the elision's letter takes a sentence-start capital (`L'IA`) or none
    /// (`l'ONU`). Hex leaves an all-caps token alone the same way, before its decoder and
    /// its dictionary (anomalyco/hex, branch dev,
    /// `ios/HEXShared/FullKeyboard/Autocorrect/AutocorrectEngine.swift:1059-1083`).
    public static func isAcronymAfterElision(_ word: String) -> Bool {
        guard let apostrophe = word.lastIndex(of: "'") else { return false }
        let elision = word[..<apostrophe]
        let acronym = word[word.index(after: apostrophe)...]
        return !elision.isEmpty && elision.allSatisfy(\.isLetter)
            && acronym.count >= 2 && acronym.allSatisfy { $0.isLetter && $0.isUppercase }
    }

    /// Whether `word` sits at the start of a sentence within `context`
    /// (the text before the cursor, ending with `word`).
    ///
    /// Mirrors the autocapitalization rules: start-of-field, after a newline,
    /// or after sentence-ending punctuation (. ! ? …) all count as sentence
    /// start. Returns `true` (the conservative answer — proper-noun rule
    /// stays inactive, corrections still allowed) when the context does not
    /// end with the word, e.g. under proxy desync.
    ///
    /// KNOWN LIMITATION: abbreviation periods ("M. Dupont") read as sentence
    /// ends, so the name after them is not protected by the mid-sentence rule.
    public static func isAtSentenceStart(context: String, word: String) -> Bool {
        guard !word.isEmpty, context.hasSuffix(word) else { return true }
        let preceding = context.dropLast(word.count)
        if preceding.isEmpty { return true }
        if preceding.last == "\n" { return true }
        let trimmed = preceding.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return true }
        if let last = trimmed.last, ".!?…".contains(last) { return true }
        return false
    }
}
