// DictusCore/Tests/DictusCoreTests/EnglishPairRankingTests.swift
import XCTest
@testable import DictusCore

/// English trie corrections ranked with `en.hextm`'s word pairs when the n-grams have no
/// context (#1106). The candidate lists are the trie's ten for the #1101 run's words
/// (`docs/research/1101-english-autocorrect/`), costs unrounded: the decision log prints
/// `whats` at 0.45 where the trie has 0.447, which is what puts `wants` (0.70) outside
/// `CorrectionRanking.ambiguousCost` and lets `whats` win today.
final class EnglishPairRankingTests: XCTestCase {
    private static let model: SpatialDecoderModel? = SpatialDecoderModel(
        path: URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("DictusKeyboard/Resources/en.hextm").path
    )

    private func model() throws -> SpatialDecoderModel {
        try XCTUnwrap(Self.model, "no en.hextm")
    }

    private func candidate(_ word: String, _ cost: Double, _ frequency: UInt16, context: UInt16 = 0) -> CorrectionCandidate {
        CorrectionCandidate(word: word, cost: cost, frequency: frequency, context: context)
    }

    /// What the trie pass writes for `candidates` after `previous`: the keyboard's call.
    private func decided(_ candidates: [CorrectionCandidate], after previous: String?,
                         language: SupportedLanguage = .english) throws -> CorrectionRanking.Decision {
        let evidence = EnglishPairRanking.evidence(
            for: candidates, previous: previous, language: language, model: try model()
        )
        return CorrectionRanking.decide(candidates, evidence: evidence)
    }

    // `than expectd`: `expects` costs 0.40 (one key), `expected` 1.00 (a letter missing).
    // Today: `expects`.
    private var expectd: [CorrectionCandidate] {
        [candidate("expects", 0.4000000059604645, 42_442), candidate("expected", 1.0, 48_910),
         candidate("expect", 1.0, 47_676), candidate("experts", 1.2062257528305054, 47_449),
         candidate("aspects", 1.6534394025802612, 47_126), candidate("expert", 1.8062257766723633, 47_894),
         candidate("respects", 1.847213625907898, 41_641), candidate("expedite", 1.8595242500305176, 38_119),
         candidate("elects", 1.899999976158142, 37_501), candidate("expend", 2.0, 36_905)]
    }

    // `he wnats`: `whats` costs 0.447, `wants` 0.70. Today: `whats`.
    private var wnats: [CorrectionCandidate] {
        [candidate("whats", 0.4472135901451111, 43_063), candidate("wants", 0.699999988079071, 47_502),
         candidate("nats", 1.0, 36_405), candidate("gnats", 1.0, 36_180),
         candidate("what", 1.4472136497497559, 56_337), candidate("ways", 1.399999976158142, 49_094),
         candidate("ebags", 1.212310552597046, 36_677), candidate("wars", 1.399999976158142, 47_079),
         candidate("stats", 1.4123106002807617, 47_548), candidate("seats", 1.4123106002807617, 45_730)]
    }

    // MARK: - The #1101 miscorrections

    func testExpectdAfterThanIsExpected() throws {
        XCTAssertEqual(CorrectionRanking.decide(expectd).replacement, "expects")
        XCTAssertEqual(try decided(expectd, after: "than").replacement, "expected")
    }

    func testWnatsAfterHeIsWants() throws {
        XCTAssertEqual(CorrectionRanking.decide(wnats).replacement, "whats")
        XCTAssertEqual(try decided(wnats, after: "he").replacement, "wants")
    }

    // MARK: - Where the rule does not act, today's choice stands

    func testNGramContextKeepsTodaysChoice() throws {
        // The n-grams know a pair: their bigram score decides, as before #1106.
        let candidates = [candidate("expects", 0.40, 42_442, context: 20_000), candidate("expected", 1.00, 48_910)]
        XCTAssertNil(EnglishPairRanking.evidence(for: candidates, previous: "than", language: .english, model: try model()))
        XCTAssertEqual(try decided(candidates, after: "than"), CorrectionRanking.decide(candidates))
        XCTAssertEqual(try decided(candidates, after: "than").replacement, "expects")
    }

    func testNoPreviousWordKeepsTodaysChoice() throws {
        XCTAssertEqual(try decided(expectd, after: nil), CorrectionRanking.decide(expectd))
    }

    func testFrenchKeepsTodaysChoice() throws {
        XCTAssertNil(EnglishPairRanking.evidence(for: expectd, previous: "than", language: .french, model: try model()))
        XCTAssertEqual(try decided(expectd, after: "than", language: .french), CorrectionRanking.decide(expectd))
    }

    func testAnotherLanguagesModelIsNotRead() throws {
        let french = SpatialDecoderModel(
            path: URL(fileURLWithPath: #filePath)
                .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
                .deletingLastPathComponent()
                .appendingPathComponent("DictusKeyboard/Resources/fr.hextm").path
        )
        XCTAssertNil(EnglishPairRanking.evidence(for: expectd, previous: "than", language: .english, model: french))
    }

    // MARK: - Cost

    func testAtMostFiveLookups() {
        var looked: [String] = []
        let ten = (0..<10).map { candidate("word\($0)", 1.0, UInt16(50_000 - $0 * 100)) }
        let evidence = EnglishPairRanking.evidence(for: ten) { word in
            looked.append(word)
            return (10, true)
        }
        XCTAssertEqual(looked, ["word0", "word1", "word2", "word3", "word4"])
        XCTAssertEqual(evidence?.count, 10)
    }

    // MARK: - No pair after the previous word, no rerank

    func testUnigramBackoffAloneKeepsTodaysChoice() throws {
        // `we bookes` (#954 `en` run): neither `booked` nor `books` follows `we` in the model,
        // whose unigram backoff would pick the commoner `books`.
        let bookes = [candidate("booked", 0.40, 47_000), candidate("books", 1.00, 50_000)]
        XCTAssertNil(EnglishPairRanking.evidence(for: bookes, previous: "we", language: .english, model: try model()))
        XCTAssertEqual(try decided(bookes, after: "we").replacement, "booked")
    }

    func testAPairOfAFarCandidateDoesNotSwitchTheRuleOn() throws {
        // `We bookes` on AZERTY (#1009 pair replay): `we looked` is a pair, but `looked` costs
        // 1.40; `booked` and `books` would be compared on unigram backoff alone.
        let bookes = [candidate("booked", 0.40, 41_727), candidate("books", 1.00, 54_007), candidate("hooked", 0.85, 41_185),
                      candidate("booker", 0.81, 39_098), candidate("brookes", 1.00, 36_557), candidate("cooked", 1.20, 42_553),
                      candidate("looked", 1.40, 47_455)]
        XCTAssertNil(EnglishPairRanking.evidence(for: bookes, previous: "We", language: .english, model: try model()))
        XCTAssertEqual(try decided(bookes, after: "We").replacement, "booked")
    }

    func testSoGooodIsGood() throws {
        // `so goood`: kept today, `good`, `blood` and `flood` too close; `so good` is a pair.
        let goood = [candidate("blood", 0.859524130821228, 49_243), candidate("good", 1.0, 54_146),
                     candidate("flood", 0.8123105764389038, 45_182), candidate("tools", 1.2246211767196655, 52_282),
                     candidate("books", 1.347213625907898, 54_007), candidate("floor", 1.3123105764389038, 48_880),
                     candidate("fools", 1.212310552597046, 41_105), candidate("hoops", 1.2000000476837158, 40_386),
                     candidate("gould", 1.212310552597046, 40_218), candidate("food", 1.399999976158142, 52_201)]
        XCTAssertNil(CorrectionRanking.decide(goood).replacement)
        XCTAssertEqual(try decided(goood, after: "so").replacement, "good")
    }

    func testTheLikeliestAfterThePreviousWordGainsNothing() throws {
        let evidence = try XCTUnwrap(EnglishPairRanking.evidence(for: expectd, previous: "than", language: .english, model: try model()))
        XCTAssertEqual(evidence["expected"], 0)
        XCTAssertLessThan(try XCTUnwrap(evidence["expects"]), 0)
    }
}
