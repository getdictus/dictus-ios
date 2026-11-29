import XCTest
@testable import DictusCore

/// #1079: the letter before an apostrophe, a doubled elision, and the missing apostrophe
/// against the typos. The engine side runs in the #954 bench (`fr-elision-typos`).
final class ElisionLetterTests: XCTestCase {

    private let rule = ElisionLetter(onset: frenchProfile.elisionOnset ?? ElisionOnset(prefixes: [], initials: []))
    private let azerty = KeyboardProximity.costTable(for: .azerty)
    private let qwerty = KeyboardProximity.costTable(for: .qwerty)

    private func slip(_ word: String) -> String? {
        frenchProfile.elisionRepair?.prefixSlips[String(word.prefix(1))]
    }

    // MARK: - Double elision

    func testDoubleElisionKeepsTheLast() {
        XCTAssertEqual(rule.withoutDoubleElision("c'c'est"), "c'est")
        XCTAssertEqual(rule.withoutDoubleElision("C'c'était"), "c'était")
        XCTAssertEqual(rule.withoutDoubleElision("l\u{2019}l\u{2019}eau"), "l\u{2019}eau")
        XCTAssertEqual(rule.withoutDoubleElision("qu'qu'il"), "qu'il")
    }

    func testSingleElisionsAreNotDoubles() {
        for word in ["c'est", "l'eau", "qu'il", "aujourd'hui", "presqu'île", "jusqu'à", "c'", "c'c'", "rock'n'roll"] {
            XCTAssertNil(rule.withoutDoubleElision(word), word)
        }
    }

    // MARK: - The letter before the apostrophe

    func testNeighbourElisionsOnAzerty() {
        XCTAssertEqual(rule.misplaced("k'experiéce", slip: slip("k"), cost: azerty.cost)?.letters, ["l", "j"])
        XCTAssertEqual(rule.misplaced("k'experiéce", slip: slip("k"), cost: azerty.cost)?.rest, "experiéce")
        XCTAssertEqual(rule.misplaced("f'accord", slip: slip("f"), cost: azerty.cost)?.letters.first, "d")
        XCTAssertEqual(rule.misplaced("K'ai", slip: slip("k"), cost: azerty.cost)?.rest, "ai")
    }

    func testNeighbourElisionsOnQwerty() {
        XCTAssertEqual(rule.misplaced("k'ai", slip: nil, cost: qwerty.cost)?.letters, ["l", "j", "m"])  // m sits under k
    }

    func testValidPrefixesAndOtherShapesAreLeftAlone() {
        for word in ["l'eau", "qu'il", "d'accord", "aujourd'hui", "presqu'île", "k'", "k'a'b", "1'ai"] {
            XCTAssertNil(rule.misplaced(word, slip: slip(word), cost: azerty.cost), word)
        }
    }

    func testAKeyWithNoElisionNearbyIsLeftAlone() {
        // `a` touches only z and q on AZERTY: neither is an elision.
        XCTAssertNil(rule.misplaced("a'ai", slip: nil, cost: azerty.cost))
    }

    func testRankingReadsThePreviousWordThenThePrefixThenFrequency() {
        let jai = ElisionLetter.Reading(letter: "j", written: "j'ai", afterPrevious: 0, afterPrefix: 4_600)
        let lai = ElisionLetter.Reading(letter: "l", written: "l'ai", afterPrevious: 0, afterPrefix: 0)
        XCTAssertEqual(rule.ranked([lai, jai]).first?.written, "j'ai")

        let afterJe = ElisionLetter.Reading(letter: "l", written: "l'ai", afterPrevious: 9_000, afterPrefix: 0)
        XCTAssertEqual(rule.ranked([jai, afterJe]).first?.written, "l'ai")

        let lexp = ElisionLetter.Reading(letter: "l", written: "l'expérience", afterPrevious: 0, afterPrefix: 0)
        let jexp = ElisionLetter.Reading(letter: "j", written: "j'expérience", afterPrevious: 0, afterPrefix: 0)
        XCTAssertEqual(rule.ranked([jexp, lexp]).first?.written, "l'expérience")
    }

    func testJIsNeverReadAfterJe() {
        XCTAssertFalse(rule.allows("j", after: "Je"))
        XCTAssertTrue(rule.allows("l", after: "je"))
        XCTAssertTrue(rule.allows("j", after: nil))
    }

    // MARK: - The contraction against the typos

    func testATypoWithoutContextNeverBeatsTheContraction() {
        // `Can` at a sentence start on a French keyboard: `ça` is likelier, but unseen here.
        let ca = CorrectionCandidate(word: "\u{00E7}a", cost: 1.15, frequency: 60_000, context: 0)
        XCTAssertNil(ElisionLetter.typoBeatingContraction("c'an", frequency: 20_000, context: 0, typos: [ca]))
    }

    func testATypoSeenAfterThePreviousWordBeatsTheContraction() {
        // `il a dair`: `fait` after `a` (bigram 0.78 of full scale), two slips away.
        let fait = CorrectionCandidate(word: "fait", cost: 0.8, frequency: 52_000, context: 51_000)
        XCTAssertEqual(ElisionLetter.typoBeatingContraction("d'air", frequency: 44_000, context: 0, typos: [fait]), "fait")
    }

    func testTheContractionStaysWhenItIsTheBetterReading() {
        // `besoin dair`: `d'air` after `besoin`.
        let fait = CorrectionCandidate(word: "fait", cost: 0.8, frequency: 52_000, context: 0)
        XCTAssertNil(ElisionLetter.typoBeatingContraction("d'air", frequency: 44_000, context: 21_000, typos: [fait]))
        XCTAssertNil(ElisionLetter.typoBeatingContraction("d'air", frequency: 44_000, context: 0, typos: []))
    }
}
