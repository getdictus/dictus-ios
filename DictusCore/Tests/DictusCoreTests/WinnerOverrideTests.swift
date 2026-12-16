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
        let decision = CorrectionRanking.decide(candidates)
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
        // `j'ai trouce`: decided `trouve`, and the accent pass wrote `trouvé`.
        XCTAssertEqual(reason("trouvé", Self.trouce), "accents")
        XCTAssertEqual(reason("arrive", Self.candidates([("arrête", 1.3562, 45_984), ("arrive", 1.40, 46_814)])), "frequency")
        // `la` is cheaper and ranks first, `le` is seen more often after the previous word.
        XCTAssertEqual(reason("le", [
            CorrectionCandidate(word: "la", cost: 0.80, frequency: 60_000, context: 50_000),
            CorrectionCandidate(word: "le", cost: 0.90, frequency: 60_000, context: 52_000)
        ]), "context")
    }
    #endif
}
