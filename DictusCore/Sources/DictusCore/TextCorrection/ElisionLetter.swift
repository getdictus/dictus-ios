// DictusCore/Sources/DictusCore/TextCorrection/ElisionLetter.swift
// The letter before an apostrophe, and a doubled elision (#1079).
import Foundation

/// The prefix of an elision, read like any other typed letter (#1079), behind the
/// « Lettre avant l'apostrophe » Experiments switch:
///
/// - **A doubled elision is never kept:** `c'c'est` → `c'est`. Each piece is valid on its
///   own, so the corrector, which checks only what follows the last apostrophe, kept it.
/// - **The letter before the apostrophe is corrected** when it is not an elision and a
///   key next to it is: `k'experiéce` → `l'expérience`, `k'ai` → `j'ai`, `f'accord` →
///   `d'accord`. Develop corrects only what follows the apostrophe (`k'expérience`), and
///   maps a wrong letter to one fixed letter (`ElisionRepair.prefixSlips`, `k` → `j`),
///   only when what follows is already a word.
/// - **A missing apostrophe competes with the typos** (`contractionCost`): `dair` is
///   `d'air` or `fait`, and the same score that ranks the trie's candidates decides.
///
/// Pure: the caller hands in the key distances and the dictionary's answers.
public struct ElisionLetter: Sendable {

    /// The elision prefixes, lowercase, each ending with its apostrophe: `d'`, `qu'`.
    public let prefixes: Set<String>

    /// The one-letter elisions without their apostrophe, most frequent first in the
    /// French frequency list (`fr_frequency.json`: l' 951k, d' 862k, n' 803k, s' 331k,
    /// t' 327k; j', c' and m' are counted only glued to their word). The last tie-break.
    public let letters: [Character]

    /// A key at most this far from the typed one, on `KeyboardProximity`'s scale, is a
    /// neighbour: 0.4 beside it, 0.45 diagonally, 0.8 two keys away.
    public static let neighbourCost: Float = 0.5

    /// What a missing apostrophe costs on the trie's edit scale
    /// (`CorrectionCandidate.cost`): one neighbouring-key slip.
    public static let contractionCost = 0.4

    public init(prefixes: Set<String>, letters: [Character]) {
        self.prefixes = prefixes
        self.letters = letters
    }

    /// French: the prefixes of `ElisionOnset`, and its one-letter elisions by frequency.
    public init(onset: ElisionOnset) {
        let order: [Character] = ["l", "d", "n", "s", "t", "j", "c", "m"]
        self.init(prefixes: onset.prefixes, letters: order.filter { onset.prefixes.contains("\($0)'") })
    }

    /// `c'c'est` → `c'est`: the word from its last elision prefix on, when every piece
    /// before it is an elision prefix too. Nil for one elision or none (`aujourd'hui`,
    /// `presqu'île`), or when nothing follows the last apostrophe. Keeps the typed case.
    public func withoutDoubleElision(_ word: String) -> String? {
        let chars = Array(word)
        let apostrophes = chars.indices.filter { Self.isApostrophe(chars[$0]) }
        guard apostrophes.count >= 2, let last = apostrophes.last, last + 1 < chars.count else { return nil }
        var start = 0
        for apostrophe in apostrophes {
            let piece = String(chars[start...apostrophe]).lowercased().replacingOccurrences(of: "\u{2019}", with: "'")
            guard prefixes.contains(piece) else { return nil }
            start = apostrophe + 1
        }
        let penultimate = apostrophes[apostrophes.count - 2]
        return String(chars[(penultimate + 1)...])
    }

    /// A word typed with one letter before its only apostrophe, that letter not an elision.
    public struct Misplaced: Equatable, Sendable {
        /// What follows the apostrophe, as typed.
        public let rest: String
        /// The elisions to try in its place, most frequent first: `k` → `l`, `j`.
        public let letters: [Character]
    }

    /// The elision letters `word`'s first letter may stand for: the keys next to it
    /// that are elisions, and `slip`, the letter `ElisionRepair.prefixSlips` maps it to.
    /// Nil when the word has no such prefix, or no neighbour is an elision.
    /// - Parameter cost: the distance between two keys of the active layout.
    public func misplaced(_ word: String, slip: String?, cost: (Character, Character) -> Float) -> Misplaced? {
        let chars = Array(word.lowercased())
        guard chars.count >= 3, Self.isApostrophe(chars[1]), chars[0].isLetter,
              !chars.dropFirst(2).contains(where: Self.isApostrophe),
              !prefixes.contains("\(chars[0])'") else { return nil }
        let typed = chars[0]
        let candidates = letters.filter { (slip?.count == 1 && $0 == slip?.first) || cost(typed, $0) <= Self.neighbourCost }
        guard !candidates.isEmpty else { return nil }
        return Misplaced(rest: String(Array(word).dropFirst(2)), letters: candidates)
    }

    /// Whether `letter` may stand for the typed one after `previousWord`: `je j'ai` is never
    /// French, so after `je` the `j` is not a reading (`je k'ai` → `je l'ai`).
    public func allows(_ letter: Character, after previousWord: String?) -> Bool {
        !(letter == "j" && previousWord?.lowercased() == "je")
    }

    /// One way to write the word with an elision letter, and what the n-grams say of it.
    public struct Reading: Equatable, Sendable {
        /// The elision letter tried.
        public let letter: Character
        /// The word as the corrector writes it with that letter: `l'expérience`.
        public let written: String
        /// The bigram score of `written` after the previous word (`je` `l'ai`).
        public let afterPrevious: UInt16
        /// The bigram score of what follows the apostrophe after the prefix (`j'` `ai`).
        public let afterPrefix: UInt16

        public init(letter: Character, written: String, afterPrevious: UInt16, afterPrefix: UInt16) {
            self.letter = letter
            self.written = written
            self.afterPrevious = afterPrevious
            self.afterPrefix = afterPrefix
        }
    }

    /// The readings best first: seen after the previous word, then seen after the
    /// prefix, then the more frequent elision.
    public func ranked(_ readings: [Reading]) -> [Reading] {
        func rank(_ letter: Character) -> Int { letters.firstIndex(of: letter) ?? letters.count }
        return readings.sorted { lhs, rhs in
            if lhs.afterPrevious != rhs.afterPrevious { return lhs.afterPrevious > rhs.afterPrevious }
            if lhs.afterPrefix != rhs.afterPrefix { return lhs.afterPrefix > rhs.afterPrefix }
            return rank(lhs.letter) < rank(rhs.letter)
        }
    }

    /// The decision between a glued contraction and the trie's typo candidates, on
    /// `CorrectionRanking`'s score: the replacement when a typo candidate wins, nil when
    /// the contraction does or no reading is sure enough (the contraction then stays,
    /// as on develop).
    /// - Parameters:
    ///   - contraction: the expansion, `d'air`, with its suffix's frequency and its bigram
    ///     after the previous word.
    ///   - typos: the trie's candidates for the glued word, with their context.
    public static func typoBeatingContraction(
        _ contraction: String, frequency: UInt16, context: UInt16, typos: [CorrectionCandidate]
    ) -> String? {
        guard !typos.isEmpty else { return nil }
        let elision = CorrectionCandidate(word: contraction, cost: contractionCost, frequency: frequency, context: context)
        // Only a typo the n-grams have seen after the previous word: without context the
        // missing apostrophe stays the reading (`Can` at a sentence start stays develop's).
        guard let replacement = CorrectionRanking.decide([elision] + typos).replacement,
              replacement != contraction,
              typos.contains(where: { $0.word == replacement && $0.context > 0 }) else { return nil }
        return replacement
    }

    private static func isApostrophe(_ char: Character) -> Bool {
        char == "'" || char == "\u{2019}"
    }
}
