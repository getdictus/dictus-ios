// DictusCore/Sources/DictusCore/TextCorrection/CorrectionRanking.swift
// Decides whether an unknown typed word is replaced, and by which candidate (#993).
import Foundation

/// A dictionary word the trie offers for an unknown typed word.
public struct CorrectionCandidate: Equatable, Sendable {
    /// The dictionary word, lowercased, without any apostrophe prefix.
    public let word: String
    /// Weighted edit cost from the typed word, as the trie scores it: about 0.4 for a
    /// neighbouring key, 0.15 for a missing accent, 0.35 for two swapped letters alone
    /// (0.7 with another edit, #1110), 1.0 for a letter too many or too few.
    public let cost: Double
    /// The trie's frequency, log-normalized to 0...65535.
    public let frequency: UInt16
    /// The bigram score of this word after the previous word, 0 when the n-gram data
    /// has no such pair or there is no previous word.
    public let context: UInt16
    /// The keyboard's language model's verdict on this word after the text before it
    /// (#996): its log-probability minus the best candidate's, in nats, so 0 for the
    /// model's favourite and below 0 for the others. 0 when no model ran.
    public let languageModel: Double

    public init(word: String, cost: Double, frequency: UInt16, context: UInt16 = 0, languageModel: Double = 0) {
        self.word = word
        self.cost = cost
        self.frequency = frequency
        self.context = context
        self.languageModel = languageModel
    }

    /// The same candidate with the language model's verdict (#996).
    public func scored(byLanguageModel languageModel: Double) -> CorrectionCandidate {
        CorrectionCandidate(word: word, cost: cost, frequency: frequency, context: context, languageModel: languageModel)
    }
}

/// Ranks the trie's candidates for an unknown word and says whether the best one is
/// sure enough to replace what was typed (#993).
///
/// Before this, the first of the trie's top five won whatever it was, and the bigram
/// rerank broke its ties in `Dictionary` order. So `boue` became `blue` or `bone`,
/// and `meef` became `meer` or `meet`, depending on the process's hash seed.
///
/// The score is the candidate's frequency minus what it costs to reach from the
/// typed word, both on the trie's scales:
///
///     score = frequency / 65535 - costWeight * cost
///
/// Three rules sit on top of it:
/// - **Context only between near neighbours.** A bigram after the previous word adds
///   to a candidate's score only when that candidate costs at most `contextWindow`
///   more than the winner without context, one more neighbouring-key slip. So
///   `an boue` gives `hour` (0.85) over `blue` (0.41), and `vers lidi` still gives
///   `midi` (0.40), not the far more frequent `lui` (1.40) that the bigram favours.
///   The window is anchored on that winner, not on the cheapest candidate: a rare
///   cheap word (`if` for German `ic`) must not shut `wenn ich` out.
/// - **Close readings are settled, not kept** (#997 device test). When the runner-up
///   costs about the same to reach as the best candidate (within `ambiguousCost`) and
///   scores within `ambiguousScore` of it, the close readings are every candidate that
///   does. A typed word that is not a
///   dictionary word is a typo, and Apple's keyboard corrects `sats` to `sais` on the
///   device although `sans` is as close, so the close reading most often seen after the previous word
///   wins, then the most frequent one: `zrreve` gives `arrive` over `arrête`. After a word
///   a conjugated verb follows (`verbExpected`, a subject pronoun), two spellings of the
///   same letters are one reading, not two, and the better ranked one is written (#1265):
///   `je trouce` gives `trouve`, although the corpus has `trouvé` 1.1 times as often.
///   Anywhere else the more frequent stays: `chapitre intitume` gives `intitulé`, which
///   nothing before it announces to the accent pass. Where the sentence calls for the
///   accent, `CorrectedWordAccents` puts it on afterwards (`j'ai trouce`). The typed
///   word is kept, and the readings only offered, in two cases:
///   - three readings or more, once accents are dropped: `irning` is `irving`,
///     `inning` or `ironing`, and picking one is a guess against two others;
///   - the pick does not score `plausibleScore`: `decalee` is `déclaré` at -0.01, a
///     long way to reach for a rare word, which says the typed word is no worse a
///     reading than it. A typed word scores 0, as it has no frequency and costs nothing.
///   A runner-up that is much cheaper or much dearer to reach is not a close reading:
///   `bookes` gives `booked` (0.40) over `books` (1.00).
/// - **Total order.** Ties fall to the cheaper candidate, then to the word itself.
///
/// `decide(_:evidence:)` adds another language model's word pairs where the n-grams have
/// no context (English, #1106, `EnglishPairRanking`): a score each candidate gains, with no
/// window, as Hex's decoder weighs a reading's pair cost against its own.
///
/// The keyboard's language model reranks a correction, and only a correction (#996):
/// `rerank` adds `languageModelWeight * languageModel` to every candidate's score when the
/// ranking below already replaces the typed word, and keeps that replacement when the
/// summed scores leave the readings too close to pick. A word the ranking keeps stays
/// kept. Letting the model turn a kept word into a correction fixed `réunion`, `morning`
/// and `montag` on the #954 runs, and wrote `déclaré` for `decalee` and `beide` for
/// `heisa`: the word meant was not among the candidates, and the model picked the likeliest
/// wrong one (docs/research/996-llm-rerank/).
///
/// The constants were fitted on the #954 bench runs (fr, en, en-typos) and checked on
/// the runs they were not fitted on. `plausibleScore` and `maxCloseReadings` were set on
/// the words those runs keep and on the typos of the #997 device test.
/// `docs/keyboard-measurement.md` says how to rerun them.
public enum CorrectionRanking {

    /// What one unit of edit cost is worth in normalized frequency.
    public static let costWeight = 0.35
    /// How much a full-scale bigram score adds to a candidate's score.
    public static let contextWeight = 0.5
    /// How much dearer than the winner without context a candidate may be and still
    /// be lifted by context.
    public static let contextWindow = 0.5
    /// Two candidates closer than this in cost are equally easy to have mistyped.
    public static let ambiguousCost = 0.25
    /// Two such candidates closer than this in score are equally likely.
    public static let ambiguousScore = 0.12
    /// How much a pick among close readings must score to replace the typed word,
    /// which scores 0.
    public static let plausibleScore = 0.15
    /// More close readings than this, accents dropped, and none is picked.
    public static let maxCloseReadings = 2

    public struct Decision: Equatable, Sendable {
        /// The word to write instead of the typed one, or nil to keep what was typed.
        public let replacement: String?
        /// Every candidate, best first.
        public let ranked: [String]

        /// What the bar and the space bar get from this decision: the replacement, or,
        /// when the typed word is kept, the best two candidates as suggestions only.
        /// nil when there is no candidate at all.
        public var proposal: CorrectionProposal? {
            if let replacement {
                return .autocorrect(replacement, alternatives: Array(ranked.filter { $0 != replacement }.prefix(2)))
            }
            return ranked.isEmpty ? nil : .suggest(Array(ranked.prefix(2)))
        }
    }

    public static func decide(_ candidates: [CorrectionCandidate]) -> Decision {
        decide(candidates, evidence: nil)
    }

    /// `decide(_:)` with `evidence`, what each candidate's score gains from the word before
    /// when the n-grams have no context (`EnglishPairRanking.evidence`, #1106), keyed by
    /// word; a candidate it lacks gains 0. Nil or empty decides as `decide(_:)`. Between
    /// close readings, the one the evidence favours comes before the more frequent.
    /// - Parameter languageModelWeight: what one nat of `languageModel` is worth in score
    ///   (#996); 0 leaves the model's verdict out.
    /// - Parameter verbExpected: the word before calls for a conjugated verb
    ///   (`ParticipleContext.expectsConjugatedVerb`), so between spellings of the same letters
    ///   the better ranked is written, not the more frequent (#1265).
    public static func decide(
        _ candidates: [CorrectionCandidate],
        evidence: [String: Double]?,
        languageModelWeight: Double = 0,
        verbExpected: Bool = false
    ) -> Decision {
        let evidence = evidence ?? [:]
        let ordered = sorted(scoredWithContext(candidates, languageModelWeight: languageModelWeight).map { candidate, score in
            (candidate: candidate, score: score + (evidence[candidate.word] ?? 0))
        })
        guard !ordered.isEmpty else { return Decision(replacement: nil, ranked: []) }

        let ranked = ordered.map(\.candidate.word)
        let close = closeReadings(ordered)
        guard close.count > 1 else { return Decision(replacement: ranked[0], ranked: ranked) }

        let readings = Set(close.map { folded($0.candidate.word) })
        let isBetter: (Scored, Scored) -> Bool = { lhs, rhs in
            let l = evidence[lhs.candidate.word] ?? 0, r = evidence[rhs.candidate.word] ?? 0
            if lhs.candidate.context == rhs.candidate.context, l != r { return l > r }
            return isBetterPick(lhs, rhs)
        }
        guard readings.count <= maxCloseReadings, let best = close.min(by: isBetter) else {
            return Decision(replacement: nil, ranked: ranked)
        }
        let pick = verbExpected ? bestSpelling(of: best, among: close, evidence: evidence) : best
        guard pick.score >= plausibleScore else { return Decision(replacement: nil, ranked: ranked) }
        return Decision(replacement: pick.candidate.word, ranked: ranked)
    }

    /// `decide(_:evidence:)`, then the language model's verdict on its replacement (#996).
    /// With the weight at 0, or no replacement to rerank, this is `decide(_:evidence:)`; a
    /// replacement the model's verdict leaves too close to pick stays the plain one.
    /// `verbExpected`: see `decide(_:evidence:languageModelWeight:verbExpected:)` (#1265).
    public static func rerank(
        _ candidates: [CorrectionCandidate],
        evidence: [String: Double]? = nil,
        languageModelWeight: Double,
        verbExpected: Bool = false
    ) -> Decision {
        let plain = decide(candidates, evidence: evidence, verbExpected: verbExpected)
        guard languageModelWeight > 0, plain.replacement != nil else { return plain }
        let modelled = decide(
            candidates, evidence: evidence, languageModelWeight: languageModelWeight, verbExpected: verbExpected
        )
        return modelled.replacement == nil ? plain : modelled
    }

    /// `candidates` best first by frequency and cost alone, before any context: the order
    /// `EnglishPairRanking` spends its lookups in.
    static func byPrior(_ candidates: [CorrectionCandidate]) -> [CorrectionCandidate] {
        sorted(candidates.map { ($0, priorScore($0)) }).map(\.candidate)
    }

    /// The best candidate and every other one as easy to reach and about as likely, when
    /// the runner-up is one of them; empty otherwise. A clear winner stays a clear winner
    /// however many rarer neighbours sit near the runner-up: `rins` gives `runs`, whose
    /// runner-up `find` is a whole key further, although `rims`, `ribs` and `fins` are as
    /// close as `runs` (#997 review).
    private static func closeReadings(_ scored: [Scored]) -> [Scored] {
        guard scored.count > 1, isClose(scored[1], to: scored[0]) else { return [] }
        return scored.filter { isClose($0, to: scored[0]) }
    }

    private static func isClose(_ candidate: Scored, to best: Scored) -> Bool {
        abs(candidate.candidate.cost - best.candidate.cost) <= ambiguousCost
            && best.score - candidate.score < ambiguousScore
    }

    /// Between close readings: the one seen after the previous word, then the more
    /// frequent, then the cheaper, then the word itself.
    private static func isBetterPick(_ lhs: Scored, _ rhs: Scored) -> Bool {
        let l = lhs.candidate, r = rhs.candidate
        if l.context != r.context { return l.context > r.context }
        if l.frequency != r.frequency { return l.frequency > r.frequency }
        if l.cost != r.cost { return l.cost < r.cost }
        return l.word < r.word
    }

    /// The best ranked spelling of `pick`'s letters that the sentence says as much for as
    /// for `pick`: accents aside the same word, with the same context and evidence.
    /// `close` is best first, so `pick` itself when no other spelling ranks above it.
    private static func bestSpelling(of pick: Scored, among close: [Scored], evidence: [String: Double]) -> Scored {
        close.first {
            folded($0.candidate.word) == folded(pick.candidate.word)
                && $0.candidate.context == pick.candidate.context
                && evidence[$0.candidate.word] ?? 0 == evidence[pick.candidate.word] ?? 0
        } ?? pick
    }

    private static func folded(_ word: String) -> String {
        word.folding(options: .diacriticInsensitive, locale: nil)
    }

    private typealias Scored = (candidate: CorrectionCandidate, score: Double)

    /// Every candidate with its score, best first, context added where it may lift and
    /// the language model's verdict added to every one.
    private static func scoredWithContext(_ candidates: [CorrectionCandidate], languageModelWeight: Double) -> [Scored] {
        let withoutContext = sorted(candidates.map { ($0, priorScore($0)) })
        guard let anchor = withoutContext.first?.candidate else { return [] }
        return sorted(withoutContext.map { candidate, score in
            let modelled = score + languageModelWeight * candidate.languageModel
            guard candidate.context > 0, candidate.cost <= anchor.cost + contextWindow else {
                return (candidate, modelled)
            }
            return (candidate, modelled + contextWeight * Double(candidate.context) / 65535)
        })
    }

    private static func priorScore(_ candidate: CorrectionCandidate) -> Double {
        Double(candidate.frequency) / 65535 - costWeight * candidate.cost
    }

    private static func sorted(_ scored: [Scored]) -> [Scored] {
        scored.sorted { lhs, rhs in
            if lhs.score != rhs.score { return lhs.score > rhs.score }
            if lhs.candidate.cost != rhs.candidate.cost { return lhs.candidate.cost < rhs.candidate.cost }
            return lhs.candidate.word < rhs.candidate.word
        }
    }
}

/// What the corrector proposes for the word being typed (#993).
public enum CorrectionProposal: Equatable, Sendable {
    /// Written in place of the typed word on space, and shown in the bar's bold slot.
    case autocorrect(String, alternatives: [String])
    /// Shown in the bar for a tap, never written on space: the corrector keeps the
    /// typed word because no candidate is sure enough, as Apple's keyboard does.
    case suggest([String])

    /// The correction the space bar applies, or nil for a suggestion.
    public var autocorrection: (correction: String, alternatives: [String])? {
        guard case let .autocorrect(correction, alternatives) = self else { return nil }
        return (correction, alternatives)
    }

    /// The same proposal with every word passed through `transform`, the casing and
    /// apostrophe prefix the caller restores.
    public func mapWords(_ transform: (String) -> String) -> CorrectionProposal {
        switch self {
        case let .autocorrect(correction, alternatives):
            return .autocorrect(transform(correction), alternatives: alternatives.map(transform))
        case let .suggest(words):
            return .suggest(words.map(transform))
        }
    }

    /// The bar row for a suggestion: the typed word first, which keeps it on a tap,
    /// then up to two candidates. No slot is the one space applies. nil for an
    /// autocorrection, whose row `LearnedWordCompletions.correctionsRow` builds.
    public func suggestionRow(typedWord: String) -> [String]? {
        guard case let .suggest(words) = self else { return nil }
        let offered = words.filter { $0 != typedWord }.prefix(2)
        return offered.isEmpty ? nil : [typedWord] + offered
    }
}
