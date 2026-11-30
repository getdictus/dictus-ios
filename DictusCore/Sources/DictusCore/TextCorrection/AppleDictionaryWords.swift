// DictusCore/Sources/DictusCore/TextCorrection/AppleDictionaryWords.swift
//
// English words Apple's dictionary knows (#1102), after Hex (github.com/anomalyco/hex,
// `dev` at 2f8c3b70, MIT, Copyright (c) 2026 Christopher Langton): Hex ships no English
// validity list on iOS and asks `UITextChecker` whether a word is a word
// (`ios/HEXShared/FullKeyboard/Autocorrect/AutocorrectEngine.swift:1215-1217`), gives a
// word Apple knows only with a capital that capital (`properNoun`, `:1243-1248`, applied
// through `:1258-1264`), and never rewrites its chat and tech shorthand
// (`AutocorrectEngine+Dictionaries.swift:27-34`).
import Foundation

/// Apple's system dictionary, as the rule asks it. The keyboard answers with its
/// `UITextChecker` (UIKit, so not in DictusCore); tests answer with a fixed table, so they
/// do not depend on the dictionary of the simulator or device they run on.
///
/// WHY no guesses: `UITextChecker.guesses` costs p50 1.2 ms, p95 2.4 ms a call against
/// p50 7 µs for a validity check (iOS 26.5 simulator, the #1101 run's 1,201 partial words,
/// 2026-11-28). Asked for every word the list lacks, it put 1.5 ms on the letter p95 and
/// 3 ms on the space p95 of the English runs, and on the #1101 run it gave nothing the
/// capitalised check below does not: every capital it found was the first letter's.
public protocol SystemSpellChecking {
    /// Whether the dictionary finds no misspelling in `word`, typed as is.
    func isWord(_ word: String) -> Bool
}

/// What an English keyboard does with a word its own list (`en_frequency.json`) does not
/// hold, before the fuzzy branches (the split, the trie, the spatial decoder) pick the
/// nearest frequent word for it.
///
/// WHY: on the #1101 run, 7 correctly typed words were changed, all because the 39,944-word
/// list lacks them and the trie then took the nearest frequent word with no context:
/// `venmo` → `venom`, `texted` → `tested`, `coworker` → `coworkers`, `idk` → `idl`. Apple's
/// dictionary knows 6 of the 7 (`docs/research/1101-english-autocorrect/out/textchecker.md`).
public enum AppleDictionaryWords {

    /// When the rule acts.
    public struct Conditions: Equatable, Sendable {
        /// The Experiments switch, as it acts (`KeyboardFeatureSettings.isAppleDictionaryEffective`).
        public var switchOn: Bool
        /// The host field capitalises (`autocapitalizationType` other than `.none`). When it
        /// does not, the rule adds no capital the user did not type: `venmo` stays `venmo`,
        /// as Hex does with its Auto-Capitalization off (`AutocorrectEngine.swift:268-274`,
        /// `:1171-1175`).
        public var hostAddsCapitals: Bool
        /// Everyday French words (#1078, `FrenchEverydayWords`), its own Experiments switch as
        /// it acts (`KeyboardFeatureSettings.isFrenchEverydayWordsEffective`). Here because
        /// these conditions already travel from the switches to every engine call, the bar's
        /// preview, the bilingual check and the bench included; it reads nothing of the above.
        public var frenchEverydayWords: Bool

        public init(switchOn: Bool, hostAddsCapitals: Bool, frenchEverydayWords: Bool = false) {
            self.switchOn = switchOn
            self.hostAddsCapitals = hostAddsCapitals
            self.frenchEverydayWords = frenchEverydayWords
        }

        /// The switch off: the keyboard is the one without the rule.
        public static let off = Conditions(switchOn: false, hostAddsCapitals: true)
    }

    /// What the rule decides for a word.
    public enum Verdict: Equatable, Sendable {
        /// A word: written as typed, and the fuzzy branches leave it alone.
        case keep
        /// The word with its first letter capitalised, as Apple's dictionary writes it
        /// (`venmo` → `Venmo`, `hulu` → `Hulu`).
        case spelling(String)

        /// The text the space bar writes for `typed`: `typed` itself for `.keep`.
        public func written(for typed: String) -> String {
            switch self {
            case .keep: return typed
            case .spelling(let spelling): return spelling
            }
        }
    }

    /// Chat and engineering shorthand never rewritten, Hex's `shorthandAllowlist`
    /// (`ios/HEXShared/FullKeyboard/Autocorrect/AutocorrectEngine+Dictionaries.swift:27-34`,
    /// Hex 2f8c3b70, MIT), copied as is. It holds what `UITextChecker` misses: `ngl` is
    /// "misspelled" for it (`out/textchecker.md`).
    public static let shorthand: Set<String> = [
        "ok", "okay", "ty", "thx", "pls", "plz", "tmrw", "tbh", "idk", "imo", "imho",
        "lol", "lmao", "omg", "brb", "btw", "afaik", "fyi", "nvm", "rn", "irl", "jk",
        "np", "yw", "smh", "ikr", "ngl", "fr", "gg", "dm", "pr", "prs", "ci", "ui",
        "ux", "ios", "macos", "api", "apis", "url", "urls", "json", "sql", "ssh", "cli",
        "gpu", "cpu", "ram", "sdk", "hex", "wisp", "seer", "rune", "kit", "gonna",
        "wanna", "gotta", "kinda", "sorta", "yeah", "yep", "nope", "nah", "hey", "yo"
    ]

    /// The rule's verdict on `word`, or nil to leave the word to the fuzzy branches.
    ///
    /// The caller has already found that its own list lacks the word: the rule only ever
    /// sees a word the trie would otherwise rewrite.
    ///
    /// - English only, with the switch on.
    /// - Two letters or more, letters only: no apostrophe, digit or hyphen.
    /// - Hex's shorthand, then a word `checker` finds no misspelling in: `.keep`.
    /// - A word typed all lowercase that `checker` knows only with a capital first letter:
    ///   `.spelling` of that (`venmo` → `Venmo`), as Hex's `properNoun`. When the host adds
    ///   no capital: `.keep`, since the word is still Apple's and only its capital is
    ///   withheld. A capital inside the word (`iPhone`) is the curated names' (`CuratedNames`).
    /// - Anything else: nil.
    public static func verdict(
        for word: String,
        language: SupportedLanguage?,
        conditions: Conditions,
        checker: any SystemSpellChecking
    ) -> Verdict? {
        guard conditions.switchOn, language == .english,
              word.count >= 2, word.allSatisfy({ $0.isASCII && $0.isLetter }) else { return nil }
        let lowered = word.lowercased()
        if shorthand.contains(lowered) || checker.isWord(word) { return .keep }
        guard word == lowered, let first = word.first else { return nil }
        let capitalised = first.uppercased() + word.dropFirst()
        guard checker.isWord(capitalised) else { return nil }
        return conditions.hostAddsCapitals ? .spelling(capitalised) : .keep
    }
}
