// DictusCore/Tests/DictusCoreTests/BilingualCheckSentenceStartTests.swift
// #1077: at a sentence's start, a word of one language of the pair is never replaced by the
// other language's commoner word.
import XCTest
@testable import DictusCore

/// The words of #1077's bench run (`tools/keyboard-bench/corpus/mixed-1077.txt`), with the
/// correction each window's engine wrote on develop (a8bf3a9d), traced by
/// `KB_TRACE=1 run.sh --pair fr,en --langs mixed-1077` (and `--pair en,fr`). Frequencies
/// read with `--probe` on 2026-11-28.
final class BilingualCheckSentenceStartTests: XCTestCase {

    private func french() -> StubEvidence {
        var french = ShippedDictionaries.french
        french.words["ils"] = -2.28
        french.words["lettre"] = -5.51
        french.words["monde"] = -3.61
        french.words["autrement"] = -6.44
        french.words["doucement"] = -5.58
        french.words["document"] = -8.14
        french.words["samedi"] = -6.56
        french.words["sales"] = -7.00
        french.words["telephone"] = nil
        french.words["téléphone"] = -6.0
        french.words["il"] = -1.5
        return french
    }

    private func english() -> StubEvidence {
        var english = ShippedDictionaries.english
        english.words["its"] = -3.78
        english.words["ils"] = -9.75
        english.words["letter"] = -5.84
        english.words["monday"] = -5.67
        english.words["monde"] = -9.51
        english.words["agreement"] = -5.34
        english.words["document"] = -5.46
        english.words["sales"] = -4.89
        english.words["same"] = -4.59
        english.words["telephone"] = -8.0
        english.words["ul"] = -11.0
        return english
    }

    private func decide(_ word: String, before: String, fix: String, active: StubEvidence,
                        other: StubEvidence) -> BilingualCheck.Decision {
        BilingualCheck.decide(
            word, before: before, active: active, other: other,
            own: { _ in .autocorrect(fix, alternatives: []) }, theirs: { nil }
        )
    }

    /// The issue's title: a French window wrote `Ils` for `Its` starting a sentence.
    func testEnglishWordsStartingASentenceStayInAFrenchWindow() {
        for (word, fix) in [("Its", "Ils"), ("Letter", "Lettre"), ("Monday", "Monde")] {
            for before in ["", "Bonjour. ", "Ok !\n"] {
                let decision = decide(word, before: before, fix: fix, active: french(), other: english())
                XCTAssertNil(decision.proposal, "\(word) after \"\(before)\"")
                XCTAssertEqual(decision.rule, .keptAtSentenceStart, word)
            }
        }
    }

    func testFrenchWordsStartingASentenceStayInAnEnglishWindow() {
        for (word, fix) in [("Autrement", "Agreement"), ("Doucement", "Document"), ("Samedi", "Sales"),
                            ("Samedi", "Same")] {
            let decision = decide(word, before: "", fix: fix, active: english(), other: french())
            XCTAssertNil(decision.proposal, word)
            XCTAssertEqual(decision.rule, .keptAtSentenceStart, word)
        }
    }

    /// The rule is for a sentence's start only: inside a French sentence, the frequencies
    /// still decide, as before #1077.
    func testInsideASentenceTheFrequenciesStillDecide() {
        let decision = decide("its", before: "je pense que ", fix: "ils", active: french(), other: english())
        XCTAssertEqual(decision.proposal?.autocorrection?.correction, "ils")
        XCTAssertEqual(decision.rule, .active)
    }

    /// Accents put back are no other word: `Telephone` starting a sentence is `Téléphone`.
    func testAccentsAreStillPutBackAtASentenceStart() {
        let decision = decide("Telephone", before: "", fix: "Téléphone", active: french(), other: english())
        XCTAssertEqual(decision.proposal?.autocorrection?.correction, "Téléphone")
    }

    /// A two-letter word of the other dictionary is mostly a slip: `Ul` still becomes `Il`.
    func testTwoLetterSlipsAreStillFixedAtASentenceStart() {
        let decision = decide("Ul", before: "", fix: "Il", active: french(), other: english())
        XCTAssertEqual(decision.proposal?.autocorrection?.correction, "Il")
    }

    func testStartsSentence() {
        XCTAssertTrue(LanguageLean.startsSentence("Its", before: ""))
        XCTAssertTrue(LanguageLean.startsSentence("Its", before: "Its"))
        XCTAssertTrue(LanguageLean.startsSentence("its", before: "Fini. "))
        XCTAssertTrue(LanguageLean.startsSentence("its", before: "Fini.\n- "))
        XCTAssertFalse(LanguageLean.startsSentence("its", before: "je pense its"))
        XCTAssertFalse(LanguageLean.startsSentence("its", before: "a "))
    }
}

extension BilingualCheckSentenceStartTests {
    /// An apostrophe put back keeps the letters: `Cest` starting a sentence is `C'est`, and an
    /// English window's `Dont` is `Don't`, though the other language has the bare spelling.
    func testAnApostrophePutBackIsStillWrittenAtASentenceStart() {
        var english = english()
        english.words["cest"] = -8.52
        XCTAssertEqual(decide("Cest", before: "", fix: "C'est", active: french(), other: english)
            .proposal?.autocorrection?.correction, "C'est")
        var french = french()
        french.words["dont"] = -4.0
        XCTAssertEqual(decide("Dont", before: "", fix: "Don't", active: english, other: french)
            .proposal?.autocorrection?.correction, "Don't")
    }
}
