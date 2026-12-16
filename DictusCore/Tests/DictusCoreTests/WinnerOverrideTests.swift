// DictusCore/Tests/DictusCoreTests/WinnerOverrideTests.swift
import CoreGraphics
import XCTest
@testable import DictusCore

/// #1265: the word written was not the one the trie ranked first. After `je`, `troice`,
/// `rrouce` and `trouce` gave `trouvé` although `trouve` was the cheaper candidate, and
/// `que lqeche` gave `marché` through the spatial decoder although the trie ranked `marche`
/// first. The candidates, their costs and the taps are the device journal's.
///
/// The space bar's chain is in the keyboard target, which `swift test` does not build. These
/// tests check the pieces DictusCore holds, on the shipped French trie and spatial model. The
/// keyboard bench (`tools/keyboard-bench/run.sh --langs fr-1265`) types the four phrases
/// through the whole chain.
final class WinnerOverrideTests: XCTestCase {
    private typealias Candidates = [CorrectionCandidate]

    private static func candidates(_ list: [(word: String, cost: Double, frequency: UInt16)]) -> Candidates {
        list.map { CorrectionCandidate(word: $0.word, cost: $0.cost, frequency: $0.frequency, context: 0) }
    }

    private static let troice = candidates([
        ("trouve", 0.80, 44_534), ("trouvé", 0.95, 45_035), ("trois", 1.50, 47_293),
        ("froide", 0.95, 35_222), ("troupe", 1.40, 32_708)
    ])
    private static let rrouce = candidates([
        ("trouve", 0.80, 44_534), ("trouvé", 0.95, 45_035), ("froide", 1.26, 35_222),
        ("douce", 1.50, 37_769), ("groupe", 1.64, 40_013)
    ])
    private static let trouce = candidates([
        ("trouve", 0.40, 44_534), ("trouvé", 0.55, 45_035), ("trouver", 1.40, 45_145),
        ("troupe", 1.00, 32_708), ("groupe", 1.41, 40_013)
    ])
    private static let lqeche = candidates([
        ("marche", 1.21, 41_543), ("marché", 1.36, 38_843), ("lèche", 1.15, 26_255),
        ("sèche", 1.55, 32_632), ("pêche", 1.65, 34_030)
    ])

    // MARK: - The trie's branch

    /// What the trie's branch writes: the decision, then the accent pass on it.
    private func written(_ candidates: Candidates, after previous: String) throws -> String? {
        let trie = try XCTUnwrap(ShippedTrie(language: "fr"), "no fr_spellcheck.dict")
        let verbExpected = frenchProfile.participleContext?.expectsConjugatedVerb(after: previous) ?? false
        let decision = CorrectionRanking.decide(candidates, evidence: nil, verbExpected: verbExpected)
        guard let replacement = decision.replacement else { return nil }
        return CorrectedWordAccents.restored(.autocorrect(replacement, alternatives: [])) {
            restoreAccents(profile: frenchProfile, word: $0, previousWord: previous, provider: trie)
        }.autocorrection?.correction
    }

    func testTheFirstRankedSpellingIsWrittenAfterASubjectPronoun() throws {
        for (typed, candidates) in [("troice", Self.troice), ("trouce", Self.trouce), ("rrouce", Self.rrouce)] {
            XCTAssertEqual(CorrectionRanking.decide(candidates).ranked.first, "trouve", typed)
            XCTAssertEqual(try written(candidates, after: "je"), "trouve", "je \(typed)")
            XCTAssertEqual(try written(candidates, after: "il"), "trouve", "il \(typed)")
        }
    }

    func testTheAccentTheSentenceCallsForIsStillWritten() throws {
        for previous in ["ai", "a"] {
            XCTAssertEqual(try written(Self.trouce, after: previous), "trouvé", previous)
        }
    }

    /// The bench's journal (`fr-1265`, sentences 28-32): the first version of #1267 wrote these
    /// without their accent. Nothing before them calls for a verb, and the accent pass does not
    /// fire after them (`été` is also the noun), so the more frequent spelling stays.
    private static let participles: [(previous: String, typed: String, candidates: Candidates, written: String)] = [
        ("Été", "realide", candidates([
            ("réalise", 0.55, 29_428), ("réalisé", 0.70, 32_664), ("réalité", 1.11, 38_232),
            ("rapide", 1.50, 37_096), ("respire", 1.64, 34_567)
        ]), "réalisé"),
        ("Été", "troive", candidates([
            ("trouve", 0.40, 44_534), ("trouvé", 0.55, 45_035), ("trouver", 1.40, 45_145),
            ("trois", 1.50, 47_293), ("froide", 1.22, 35_222)
        ]), "trouvé"),
        ("Chapitre", "intitume", candidates([
            ("intitule", 0.40, 21_651), ("intitulé", 0.55, 23_531), ("intitulée", 1.40, 22_334),
            ("intime", 2.00, 31_726), ("intitula", 1.20, 9669)
        ]), "intitulé"),
        ("Droits", "attacges", candidates([
            ("attaches", 0.40, 22_729), ("attachés", 0.55, 25_612), ("attachez", 0.81, 25_716),
            ("attachée", 1.05, 27_863), ("attacher", 1.21, 30_576)
        ]), "attachés"),
        ("Non", "autoride", candidates([
            ("autorise", 0.40, 27_847), ("autorisé", 0.55, 29_574), ("autorité", 0.96, 35_221),
            ("surprise", 1.84, 39_177), ("autoriser", 1.40, 24_669)
        ]), "autorisé")
    ]

    func testAParticipleNothingAnnouncesKeepsItsAccent() throws {
        for (previous, typed, candidates, expected) in Self.participles {
            let ranked = CorrectionRanking.decide(candidates).ranked.first
            XCTAssertNotEqual(ranked, expected, "the trie ranks the bare spelling first: \(typed)")
            XCTAssertEqual(try written(candidates, after: previous), expected, "\(previous) \(typed)")
        }
    }

    func testOnlyAWordAVerbFollowsCallsForTheVerb() throws {
        let context = try XCTUnwrap(frenchProfile.participleContext)
        for previous in ["je", "Je", "tu", "il", "elle", "on", "nous", "vous", "ils", "elles", "qui", "ne", "se", "lui"] {
            XCTAssertTrue(context.expectsConjugatedVerb(after: previous), previous)
        }
        // Determiners, nouns, auxiliaries, `que`: a participle or a noun may follow.
        for previous in ["été", "Chapitre", "droits", "non", "que", "le", "la", "leur", "ai", "j'ai", nil] {
            XCTAssertFalse(context.expectsConjugatedVerb(after: previous), previous ?? "nil")
        }
    }

    func testAMoreFrequentWordOfOtherLettersStillWins() {
        // The rule is about accents only: `zrreve` still gives `arrive`, the more frequent,
        // over `arrête`, which ranks first.
        let decision = CorrectionRanking.decide(Self.candidates([
            ("arrête", 1.3562, 45_984), ("arrive", 1.40, 46_814), ("arrivé", 1.55, 42_907)
        ]))
        XCTAssertEqual(decision.ranked.first, "arrête")
        XCTAssertEqual(decision.replacement, "arrive")
    }

    func testTheWordPairStillChoosesTheSpelling() {
        // The sentence speaks for the accent: the n-grams know `previous trouvé`.
        XCTAssertEqual(CorrectionRanking.decide([
            CorrectionCandidate(word: "trouve", cost: 0.40, frequency: 44_534, context: 0),
            CorrectionCandidate(word: "trouvé", cost: 0.55, frequency: 45_035, context: 40_000)
        ]).replacement, "trouvé")
    }

    func testAfterAPronounTheSentenceStillChoosesTheSpelling() {
        // With `verbExpected`, a little context (2,000) keeps `trouvé` among the close
        // readings, behind `trouve`: the previous word still chooses it (#1267 review).
        let seen = CorrectionRanking.decide([
            CorrectionCandidate(word: "trouve", cost: 0.40, frequency: 44_534, context: 0),
            CorrectionCandidate(word: "trouvé", cost: 0.55, frequency: 45_035, context: 2000)
        ], evidence: nil, verbExpected: true)
        XCTAssertEqual(seen.ranked.first, "trouve")
        XCTAssertEqual(seen.replacement, "trouvé")
        // The same with the word pairs' evidence and no context.
        let paired = CorrectionRanking.decide(Self.trouce, evidence: ["trouvé": 0.02], verbExpected: true)
        XCTAssertEqual(paired.ranked.first, "trouve")
        XCTAssertEqual(paired.replacement, "trouvé")
    }

    // MARK: - The spatial decoder's branch

    /// The taps of word 160 of the journal, in key units from each key's centre.
    private static let lqecheTaps: [Int: CGVector] = [
        0: CGVector(dx: 0.4559, dy: -0.0238), 1: CGVector(dx: 0.0398, dy: -0.4762),
        2: CGVector(dx: 0.3723, dy: -0.1310), 3: CGVector(dx: -0.3712, dy: 0.1726),
        4: CGVector(dx: 0.2486, dy: 0), 5: CGVector(dx: 0.1596, dy: 0.3512)
    ]

    private func decoded(after previous: String, trieRanking: [String]) throws -> SpatialCorrection.Result? {
        let path = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("DictusKeyboard/Resources/fr.hextm").path
        let decoder = SpatialDecoder(model: try XCTUnwrap(SpatialDecoderModel(path: path), "no fr.hextm"))
        let keys = SpatialDecoderTests.keys(SpatialDecoderTests.azerty)
        return SpatialCorrection.correct(
            "lqeche", previousWord: previous,
            input: SpatialCorrection.Input(
                taps: SpatialDecoderTests.taps("lqeche", on: keys, offsets: Self.lqecheTaps), keys: keys
            ),
            with: decoder,
            facts: SpatialCorrection.Facts(isKnown: false, isLearned: false, trieRanking: trieRanking)
        )
    }

    func testTheDecodersReadingTakesTheTriesSpelling() throws {
        let ranked = CorrectionRanking.decide(Self.lqeche).ranked
        // Alone, the decoder reads `marché`: the model has no pair `que marche` or `que
        // marché`, and the book corpus has the noun more often.
        XCTAssertEqual(try decoded(after: "que", trieRanking: [])?.correction, "marché")
        let read = try XCTUnwrap(decoded(after: "que", trieRanking: ranked))
        XCTAssertEqual(read.correction, "marche")
        XCTAssertTrue(read.isSpelledByTrie)
        XCTAssertEqual(read.alternatives.first, "marché", "the decoder's own spelling stays one tap away")
    }

    func testAWordPairKeepsTheDecodersSpelling() throws {
        // `au marché` is in the model: the decoder knows something the trie's ranking does not.
        let read = try XCTUnwrap(decoded(after: "au", trieRanking: CorrectionRanking.decide(Self.lqeche).ranked))
        XCTAssertEqual(read.correction, "marché")
        XCTAssertFalse(read.isSpelledByTrie)
    }

    // MARK: - The journal's line

    #if DEBUG
    /// Runs `body` with the log in a temporary file, the Developer toggle set to `enabled`,
    /// and returns what it wrote.
    private func log(enabled: Bool, _ body: () -> Void) throws -> String {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("test_winner_override_\(UUID().uuidString).log")
        let previous = AppGroup.defaults.bool(forKey: SharedKeys.autocorrectDebugLogging)
        PersistentLog.fileURLOverrideForTesting = url
        AppGroup.defaults.set(enabled, forKey: SharedKeys.autocorrectDebugLogging)
        defer {
            AppGroup.defaults.set(previous, forKey: SharedKeys.autocorrectDebugLogging)
            PersistentLog.fileURLOverrideForTesting = nil
            try? FileManager.default.removeItem(at: url)
        }
        body()
        return (try? String(contentsOf: url, encoding: .utf8)) ?? ""
    }

    private typealias Log = AutocorrectDebugLog

    func testAWinnerThatIsNotTheFirstRankedIsJournaledOnceApplied() throws {
        let line = "WINNER-OVERRIDE word=\"lqeche\" best=\"marche\" winner=\"marché\" reason=spatial"
        let noted = { Log.noteWinnerOverride(word: "lqeche", best: "marche", winner: "marché", reason: "spatial") }
        XCTAssertFalse(try log(enabled: true, noted).contains("WINNER-OVERRIDE"), "noted, not applied yet")
        XCTAssertTrue(try log(enabled: true) {
            noted()
            Log.winnerOverrideApplied(original: "lqeche", corrected: "marché")
        }.contains(line))
        XCTAssertFalse(try log(enabled: false) {
            noted()
            Log.winnerOverrideApplied(original: "lqeche", corrected: "marché")
        }.contains("WINNER-OVERRIDE"), "the Developer toggle is off")
        XCTAssertFalse(try log(enabled: true) {
            Log.noteWinnerOverride(word: "trouce", best: "trouve", winner: "Trouve", reason: "frequency")
            Log.winnerOverrideApplied(original: "trouce", corrected: "Trouve")
        }.contains("WINNER-OVERRIDE"), "the first ranked was written")
    }

    func testAProposalAnotherBranchReplacedIsNotJournaled() throws {
        // The trie proposed `trouvé`; the spatial decoder or the bilingual check wrote `trouve`.
        XCTAssertFalse(try log(enabled: true) {
            Log.noteWinnerOverride(word: "trouce", best: "trouve", winner: "trouvé", reason: "frequency")
            Log.winnerOverrideApplied(original: "trouce", corrected: "trouve")
        }.contains("WINNER-OVERRIDE"))
        // Two proposals for the same word, one per engine: the one applied is written.
        let both = try log(enabled: true) {
            Log.noteWinnerOverride(word: "trouce", best: "trouve", winner: "trouvé", reason: "frequency")
            Log.noteWinnerOverride(word: "trouce", best: "trouve", winner: "troupe", reason: "word-pairs")
            Log.winnerOverrideApplied(original: "trouce", corrected: "Troupe")
        }
        XCTAssertTrue(both.contains("winner=\"Troupe\" reason=word-pairs"))
        XCTAssertFalse(both.contains("trouvé"))
    }

    func testAProposalTheCommitRefusedIsNotJournaledWithTheNextWord() throws {
        // `trouce` was kept (the rejection memory refused it), then the next word was applied.
        XCTAssertFalse(try log(enabled: true) {
            Log.noteWinnerOverride(word: "trouce", best: "trouve", winner: "trouvé", reason: "frequency")
            Log.winnerOverrideApplied(original: "bjen", corrected: "bien")
            Log.winnerOverrideApplied(original: "trouce", corrected: "trouvé")
        }.contains("WINNER-OVERRIDE"))
    }

    func testARefusedProposalIsNotJournaledForTheSameWordDecidedAgain() throws {
        // `trouce` -> `trouvé` was refused, then the same typo was decided again where
        // `trouvé` ranks first, and applied: that decision overrode nothing (#1267 review).
        XCTAssertFalse(try log(enabled: true) {
            Log.noteWinnerOverride(word: "trouce", best: "trouve", winner: "trouvé", reason: "frequency")
            Log.noteWinnerOverride(word: "trouce", best: "trouvé", winner: "trouvé", reason: "frequency")
            Log.winnerOverrideApplied(original: "trouce", corrected: "trouvé")
        }.contains("WINNER-OVERRIDE"))
    }

    func testTheBarsPreviewIsNotJournaled() throws {
        // The bar checks the word off the main thread; the space bar's own check notes nothing
        // here, so the applied word has no line.
        XCTAssertFalse(try log(enabled: true) {
            Log.noteWinnerOverride(word: "trouce", best: "trouve", winner: "trouvé", reason: "frequency", onMainThread: false)
            Log.winnerOverrideApplied(original: "trouce", corrected: "trouvé")
        }.contains("WINNER-OVERRIDE"))
    }

    func testTheReasonNamesWhatChoseTheWinner() {
        func reason(_ winner: String, _ candidates: Candidates, evidence: [String: Double]? = nil) -> String {
            AutocorrectDebugLog.overrideReason(
                winner: winner, decision: CorrectionRanking.decide(candidates, evidence: evidence),
                candidates: candidates, evidence: evidence
            )
        }
        // `est arribe`: decided `arrive`, and the accent pass wrote `arrivé`.
        XCTAssertEqual(reason("arrivé", Self.candidates([("arrive", 0.40, 46_814), ("arrivé", 0.55, 42_907)])), "accents")
        // `été troive`: `trouve` ranks first, `trouvé` is the more frequent.
        XCTAssertEqual(reason("trouvé", Self.trouce), "frequency")
        XCTAssertEqual(reason("arrive", Self.candidates([("arrête", 1.3562, 45_984), ("arrive", 1.40, 46_814)])), "frequency")
        // `la` is cheaper and ranks first, `le` is seen more often after the previous word.
        XCTAssertEqual(reason("le", [
            CorrectionCandidate(word: "la", cost: 0.80, frequency: 60_000, context: 50_000),
            CorrectionCandidate(word: "le", cost: 0.90, frequency: 60_000, context: 52_000)
        ]), "context")
    }
    #endif
}
