// DictusCore/Sources/DictusCore/TextCorrection/EnglishPairRanking.swift
//
// English trie corrections ranked with the word pairs of the English typing model
// (`en.hextm`) when the n-grams know nothing of the previous word (#1106). In the #1101 run,
// every trie candidate of a wrong word had bigram score 0, so cost and frequency alone
// decided: `than expectd` became `expects` and `he wnats` became `whats`.
//
// The weight is Hex's: its spatial decoder adds `lmWeight` x -ln P(word | previous) to each
// reading's cost, with `lmWeight` 1.5 for English (github.com/anomalyco/hex, branch `dev` at
// 2f8c3b70, MIT, Copyright (c) 2026 Christopher Langton,
// `ios/HEXShared/FullKeyboard/TypingDecoder.swift:394-398`).
import Foundation

/// How much the word before makes each English trie candidate likelier, on the trie's score
/// scale, read from the typing model's pairs.
///
/// WHY only when no candidate has n-gram context: the n-grams' bigram score is what the
/// trie's ranking was fitted with (#993), and where it knows the previous word it decides as
/// before. The pairs fill the gap it leaves, which in English is nearly every typo (#1101).
///
/// WHY the pairs of `en.hextm` and not a new table: the file already ships for the spatial
/// decoder, swipe typing and the contraction choice, mapped once for all of them; it holds
/// Google Books' English pairs, far richer than the n-grams' English bigrams.
public enum EnglishPairRanking {
    /// Hex's weight of the word-pair cost against the reading's own cost, for English
    /// (`TypingDecoder.swift:396` at 2f8c3b70).
    public static let lmWeight = 1.5
    /// One nat on the trie's score scale. The trie stores a word's frequency as
    /// `65535 * ln(1 + count) / ln(1 + maxCount)` (`tools/dict_builder.py`), and
    /// `en_spellcheck.dict` holds `maxCount` 2^32 - 1: ln(2^32) = 22.18 nats make the full
    /// frequency scale, 1.0 of `CorrectionRanking`'s score.
    static let nat = 1 / 22.18
    /// -ln P of a candidate the model lacks, or one not looked up: as
    /// `EnglishContextChoice.unknownCost`.
    static let unknownCost = EnglishContextChoice.unknownCost
    /// Pair lookups per corrected word: the best candidates before context, at most this
    /// many. The trie offers up to ten; the rest are too dear or too rare to win.
    public static let maxLookups = 5
    /// The dearest candidate the pairs may rank: Hex's bound on a dictionary guess
    /// (`ios/HEXShared/FullKeyboard/Autocorrect/AutocorrectEngine.swift:1144` at 2f8c3b70,
    /// `bestScore <= 1.35`). A dearer candidate is not looked up: it can neither switch the
    /// rule on nor win through it. Measured: `We bookes` on the #1009 pair replay's English
    /// run on AZERTY offers `looked` (cost 1.40, `we looked` a pair), whose pair alone let
    /// the unigram backoff pick `books` over `booked`.
    public static let maxCost = 1.35

    /// What the model says of a candidate after the previous word: -ln P(word | previous) in
    /// nats, and whether the pair is in the model (`attested`) or the cost is the unigram
    /// backoff. Nil when the model lacks the word.
    public typealias PairCost = (cost: Double, attested: Bool)

    /// The score each candidate gains from the word before, for `CorrectionRanking.decide`:
    /// 0 for the likeliest after `previous`, below 0 for the others, in proportion to how
    /// much less likely they are (Hex's `lmWeight` x -ln P, on the trie's scale). Nil when
    /// the rule does not act: another language, no model, no previous word, fewer than two
    /// candidates, a candidate with n-gram context, or no looked-up candidate the model has a
    /// pair for after `previous`. Only candidates costing `maxCost` or less are looked up;
    /// the others gain as a word the model lacks.
    ///
    /// WHY an attested pair is required: without one, every cost is the model's unigram
    /// backoff, which says nothing of the word before and only counts frequency a second
    /// time, the trie's score already holding it. Measured on the #954 `en` run: `we bookes`
    /// became `books` (unigram 9.79 nats) over `booked` (13.67), neither seen after `we`.
    /// The #1101 fixes all have one: `than expected` 6.25, `he wants` 6.0, `so good` 5.6.
    ///
    /// - Parameters:
    ///   - candidates: the trie's candidates for the typed word, each with its bigram score.
    ///   - previous: the word before, any case; nil at a field's start or after punctuation.
    ///   - language: the language the trie corrects in.
    ///   - model: the typing model of that language (`en.hextm`), nil when not mapped.
    public static func evidence(
        for candidates: [CorrectionCandidate],
        previous: String?,
        language: SupportedLanguage?,
        model: SpatialDecoderModel?
    ) -> [String: Double]? {
        guard language == .english, let model, model.language == SupportedLanguage.english.rawValue,
              let previous = previous?.lowercased(), !previous.isEmpty else { return nil }
        let previousIndex = model.index(of: previous)
        return evidence(for: candidates) { word in
            guard let i = model.index(of: word) else { return nil }
            let backoff = 0.92 + model.unigramCost(i)
            guard let a = previousIndex, let pair = model.bigramCost(a, i) else { return (backoff, false) }
            return (min(pair, backoff), true)
        }
    }

    /// `evidence(for:previous:language:model:)` over `pairCost`, the model's answer for one
    /// candidate after the previous word, asked at most `maxLookups` times.
    static func evidence(for candidates: [CorrectionCandidate], pairCost: (String) -> PairCost?) -> [String: Double]? {
        guard candidates.count > 1, candidates.allSatisfy({ $0.context == 0 }) else { return nil }
        var costs: [String: Double] = [:]
        var attested = false
        let near = CorrectionRanking.byPrior(candidates).filter { $0.cost <= maxCost }
        for candidate in near.prefix(maxLookups) where costs[candidate.word] == nil {
            let answer = pairCost(candidate.word.lowercased())
            costs[candidate.word] = answer?.cost ?? unknownCost
            attested = attested || answer?.attested == true
        }
        guard attested, let best = costs.values.min() else { return nil }
        var evidence: [String: Double] = [:]
        for candidate in candidates {
            evidence[candidate.word] = -lmWeight * nat * ((costs[candidate.word] ?? unknownCost) - best)
        }
        return evidence
    }
}
