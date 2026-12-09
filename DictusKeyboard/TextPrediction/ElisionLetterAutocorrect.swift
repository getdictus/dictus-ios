// DictusKeyboard/TextPrediction/ElisionLetterAutocorrect.swift
// The letter before an apostrophe, a doubled elision, and the missing apostrophe
// against the typos (#1079), behind « Lettre avant l'apostrophe ».
import DictusCore
import Foundation

/// Whether the « Lettre avant l'apostrophe » Experiments switch is on (#1079).
///
/// A value set at each appearance (`DictusKeyboardBridge.refreshExperiments`), as
/// `SpatialAutocorrect.isOn` is, so no keystroke reads the store. The bench sets it from
/// `KB_ELISION_LETTER`. Off by default; off, `checkWord` runs exactly as on develop.
enum ElisionLetterAutocorrect {
    static var isOn = KeyboardFeatureSettings.Defaults.elisionLetter
}

// WHY an extension in its own file: the class body is at SwiftLint's budget.
extension TextPredictionEngine {

    /// `checkWord`'s prefix branch: `elisionLetterRepair` when the switch is on, then
    /// develop's `ElisionRepair.repairPrefix` (`v'est` → `c'est`), moved here unchanged.
    func prefixCheck(_ word: String, previousWord: String?, isAtSentenceStart: Bool) -> CheckedWord? {
        if let repaired = elisionLetterRepair(of: word, previousWord: previousWord, isAtSentenceStart: isAtSentenceStart) {
            return repaired
        }
        if let repaired = profile?.elisionRepair?.repairPrefix(word, isWord: aospTrieEngine.wordExists), allowsElision(repaired) {
            let display = Self.capitalized(repaired, like: word)
            #if DEBUG
            AutocorrectDebugLog.autocorrectDecision(
                original: word, corrected: display, branch: "apostrophe-prefix", prevWord: nil
            )
            #endif
            return CheckedWord(correction: display, alternatives: [])
        }
        return nil
    }

    /// `c'c'est` → `c'est`, and `k'experiéce` → `l'expérience` (`ElisionLetter`). Nil
    /// leaves the word to the rest of `checkWord`, so develop's `prefixSlips` still
    /// repairs two-letter prefixes (`qj'on`).
    /// Nil whenever the switch is off.
    func elisionLetterRepair(of word: String, previousWord: String?, isAtSentenceStart: Bool) -> CheckedWord? {
        guard ElisionLetterAutocorrect.isOn, let profile, let onset = profile.elisionOnset else { return nil }
        let rule = ElisionLetter(onset: onset)

        if let single = rule.withoutDoubleElision(word) {
            let shown = Self.capitalized(single, like: word)
            let checked = checkWord(shown, isAtSentenceStart: isAtSentenceStart, previousWord: previousWord)
            #if DEBUG
            AutocorrectDebugLog.autocorrectDecision(
                original: word, corrected: checked?.proposal.autocorrection?.correction ?? shown,
                branch: "double-elision", prevWord: previousWord
            )
            #endif
            if let correction = checked?.proposal.autocorrection { return CheckedWord(.autocorrect(correction.correction, alternatives: correction.alternatives)) }
            return CheckedWord(.autocorrect(shown, alternatives: []))
        }

        let slip = profile.elisionRepair?.prefixSlips[String(word.lowercased().prefix(1))]
        let proximity = KeyboardProximity.costTable(for: loadedLayout ?? LayoutType.active)
        guard let misplaced = rule.misplaced(word, slip: slip, cost: proximity.cost) else { return nil }

        let restLower = misplaced.rest.lowercased()
        let readings = misplaced.letters.filter { rule.allows($0, after: previousWord) }.compactMap { letter -> ElisionLetter.Reading? in
            let candidate = "\(letter)'\(restLower)"
            let written: String
            if let checked = checkWord(candidate, isAtSentenceStart: isAtSentenceStart, previousWord: previousWord) {
                guard let correction = checked.proposal.autocorrection?.correction else { return nil }
                written = correction.lowercased()
            } else {
                // Nil is "already right" only for a word the dictionary has.
                guard aospTrieEngine.hasWord(restLower) else { return nil }
                written = candidate
            }
            guard written.hasPrefix("\(letter)'"), allowsElision(written) else { return nil }
            let rest = String(written.dropFirst(2))
            return ElisionLetter.Reading(
                letter: letter, written: written,
                afterPrevious: previousWord.map { aospTrieEngine.bigramScore(for: written, after: $0.lowercased()) } ?? 0,
                afterPrefix: aospTrieEngine.bigramScore(for: rest, after: "\(letter)'")
            )
        }
        let ranked = rule.ranked(readings).map { Self.capitalized($0.written, like: word) }
        guard let best = ranked.first else { return nil }
        #if DEBUG
        AutocorrectDebugLog.autocorrectDecision(original: word, corrected: best, branch: "elision-letter", prevWord: previousWord)
        #endif
        return CheckedWord(.autocorrect(best, alternatives: Array(ranked.dropFirst().prefix(2))))
    }

    /// `checkWord`'s contraction branch: `expanded` (`jai` → "j'ai"), unless the switch is on
    /// and a typo candidate beats it (`typoBeatingContraction`). Switch off: develop's branch,
    /// moved here unchanged.
    func contractionCheck(_ word: String, expanded: String, wordToCheck: String, previousWord: String?) -> CheckedWord {
        if ElisionLetterAutocorrect.isOn,
           let typo = typoBeatingContraction(word, expanded: expanded, wordToCheck: wordToCheck, previousWord: previousWord) {
            return typo
        }
        let isCapitalized = word.first?.isUppercase == true
        let corrected = isCapitalized ? expanded.capitalized : expanded
        #if DEBUG
        AutocorrectDebugLog.autocorrectDecision(
            original: word, corrected: corrected, branch: "contraction", prevWord: nil
        )
        #endif
        return CheckedWord(correction: corrected, alternatives: [])
    }

    /// The trie's typo candidate for a glued word, when it beats the contraction on the
    /// same score (`ElisionLetter.typoBeatingContraction`): `dair` after `a` is `fait`.
    /// Nil keeps develop's contraction.
    func typoBeatingContraction(_ word: String, expanded: String, wordToCheck: String, previousWord: String?) -> CheckedWord? {
        guard let apostrophe = expanded.lastIndex(of: "'") else { return nil }
        let suffix = String(expanded[expanded.index(after: apostrophe)...]).lowercased()
        let previous = previousWord?.lowercased()
        guard let typo = ElisionLetter.typoBeatingContraction(
            expanded.lowercased(),
            frequency: aospTrieEngine.wordFrequency(suffix),
            context: previous.map { aospTrieEngine.bigramScore(for: expanded.lowercased(), after: $0) } ?? 0,
            typos: rankedCandidates(for: wordToCheck, previousWord: previousWord)
        ) else { return nil }
        let isCapitalized = word.first?.isUppercase == true
        let shown = isCapitalized ? typo.capitalized : typo
        #if DEBUG
        AutocorrectDebugLog.autocorrectDecision(original: word, corrected: shown, branch: "contraction-vs-typo", prevWord: previousWord)
        #endif
        return CheckedWord(.autocorrect(shown, alternatives: [isCapitalized ? expanded.capitalized : expanded]))
    }
}
