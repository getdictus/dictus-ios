// DictusCore/Tests/DictusCoreTests/HesitationSoundsTests.swift
import XCTest
@testable import DictusCore

/// Hesitation sounds taken out of a dictation (#1376). Every sentence here is synthetic.
final class HesitationSoundsTests: XCTestCase {

    private func assertFrench(_ input: String, _ expected: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(HesitationSounds.removed(from: input, languageCode: "fr"), expected, file: file, line: line)
    }

    private func assertEnglish(_ input: String, _ expected: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(HesitationSounds.removed(from: input, languageCode: "en"), expected, file: file, line: line)
    }

    // MARK: - The sounds

    func testEachFrenchSoundAndItsLengthenedForms() {
        for sound in ["euh", "euhhh", "euuuh", "heu", "heuuu", "hum", "hummm", "hm", "hmmm", "mmh", "mmmhhh", "Euh", "EUH"] {
            assertFrench("Je voudrais \(sound) un café.", "Je voudrais un café.")
        }
    }

    func testEachEnglishSoundAndItsLengthenedForms() {
        for sound in ["uh", "uhhh", "um", "ummm", "erm", "ermmm", "uhm", "uhmm", "hm", "hmm", "hmmm", "mm", "mmm", "Mmm", "Um"] {
            assertEnglish("I would like \(sound) a coffee.", "I would like a coffee.")
        }
    }

    func testEnglishSoundsGoInFrenchToo() {
        for sound in ["uh", "um", "uhm", "erm"] { assertFrench("Je voudrais \(sound) un café.", "Je voudrais un café.") }
    }

    func testHmmAndMmmInEnglish() {
        assertEnglish("Hmm, we can go.", "We can go.")
        assertEnglish("It was, mmm, fine.", "It was, fine.")
        assertEnglish("I am done, hmmm.", "I am done.")
        assertEnglish("We can go. Mmm, maybe not.", "We can go. Maybe not.")
        assertEnglish("I have 5, mm, maybe 6.", "I have 5, maybe 6.")
    }

    // MARK: - Punctuation

    func testAroundCommas() {
        assertFrench("un petit, euh, peut-être", "un petit, peut-être")
        assertFrench("un petit, euh peut-être", "un petit, peut-être")
        assertFrench("un petit euh, peut-être", "un petit peut-être")
        assertFrench("un petit euh peut-être", "un petit peut-être")
        assertEnglish("It was, um, fine.", "It was, fine.")
    }

    func testAtTheEnd() {
        assertFrench("bon euh.", "bon.")
        assertFrench("C'est bon, euh.", "C'est bon.")
        assertFrench("C'est bon, euh", "C'est bon")
        assertFrench("C'est bon. Euh.", "C'est bon.")
        assertFrench("C'est bon. Euh", "C'est bon.")
        assertFrench("Tu viens euh ?", "Tu viens ?")
        assertFrench("Je ne sais pas, euh...", "Je ne sais pas...")
        assertEnglish("I am done, um.", "I am done.")
    }

    func testAroundOtherMarks() {
        assertFrench("Je pars. Euh. Tu restes.", "Je pars. Tu restes.")
        assertFrench("Tu viens ? Euh... oui.", "Tu viens ? Oui.")
        assertFrench("Il faut : euh, du pain.", "Il faut : du pain.")
        assertFrench("Il a dit, euh, « oui ».", "Il a dit, « oui ».")
        assertFrench("Un café — euh — un thé.", "Un café — un thé.")
        assertFrench("Bonjour,\neuh, je pars.", "Bonjour,\nje pars.")
    }

    func testSeveralSoundsInARow() {
        assertFrench("Je veux, euh, hum, euh, partir.", "Je veux, partir.")
        assertFrench("Euh, hum. Je pars.", "Je pars.")
        assertEnglish("Um, uh, I think, uh, yes.", "I think, yes.")
    }

    // MARK: - Capitals

    func testTheCapitalPassesToTheNextWord() {
        assertFrench("Euh, je pense.", "Je pense.")
        assertFrench("Je pars. Euh, c'est tard.", "Je pars. C'est tard.")
        assertFrench("Euh, élise arrive.", "Élise arrive.")
        assertEnglish("Um, we can go. Uh, maybe not.", "We can go. Maybe not.")
    }

    func testNoCapitalIsInvented() {
        assertFrench("euh, je pense", "je pense")
        assertEnglish("It is, Um, fine.", "It is, fine.")
        assertFrench("Euh, iPhone ou iPad ?", "iPhone ou iPad ?")
        assertFrench("Euh, 5 euros.", "5 euros.")
    }

    // MARK: - Nothing but sounds

    func testOnlySoundsBecomeEmpty() {
        for text in ["Euh.", "euh", "Euh, hum...", " Hmm. ", "Euh ?"] { assertFrench(text, "") }
        for text in ["Um.", "Uh, um...", "Hmm.", "hmm, mmm", "Mm."] { assertEnglish(text, "") }
        assertFrench("", "")
    }

    // MARK: - What stays

    func testWordsThatCarryMeaningStay() {
        for word in ["ben", "bah", "hein", "bon", "voilà", "tu vois", "en fait"] {
            let text = "Alors, \(word), on y va."
            assertFrench(text, text)
            assertFrench("Euh, \(word), on y va.", "\(word.prefix(1).uppercased())\(word.dropFirst()), on y va.")
        }
        for word in ["like", "you know", "well", "oh", "ah", "eh", "ha", "hum"] {
            let text = "So, \(word), we go."
            assertEnglish(text, text)
        }
    }

    func testOnlyWholeWordsAreSounds() {
        for text in ["Il est heureux, humain et humble.", "Le humus est humide."] { assertFrench(text, text) }
        for text in ["Uh-huh, the umbrella.", "Uh-oh, an error.", "The fridge makes a hum.", "HM Treasury, UM and MM."] {
            assertEnglish(text, text)
        }
    }

    func testAUnitStays() {
        for text in ["A 5 mm screw.", "A 35mm film.", "It is 5 mm."] { assertEnglish(text, text) }
        for text in ["Une vis de 5 mm.", "Environ 3 hm.", "La largeur en mm."] { assertFrench(text, text) }
    }

    func testAQuotedSoundStays() {
        let text = "Il a dit « euh » deux fois."
        assertFrench(text, text)
    }

    /// Nothing to remove: every character comes back, doubled spaces included.
    func testATextWithoutSoundsIsUnchanged() {
        let text = "  Bonjour ,  le le chat ,\n- un  "
        assertFrench(text, text)
    }

    /// "um" is a German and a Portuguese word.
    func testAnotherLanguageIsUnchanged() {
        let german = "Wir treffen uns um neun."
        XCTAssertEqual(HesitationSounds.removed(from: german, languageCode: "de"), german)
        XCTAssertEqual(HesitationSounds.removed(from: "Um café.", languageCode: "pt"), "Um café.")
        XCTAssertEqual(HesitationSounds.removed(from: "euh", languageCode: nil), "euh")
        XCTAssertEqual(HesitationSounds.removed(from: "Euh, oui.", languageCode: "fr-FR"), "Oui.")
    }

    // MARK: - The transcript

    func testTheTranscriptKeepsTheEngineText() {
        let engine = "Euh, vingt-trois euros, euh, chez moi."
        let transcript = DictationTranscript(engine: engine, corrected: engine)
            .withSpokenNumbers(languageCode: "fr").withoutHesitations(languageCode: "fr")
        XCTAssertEqual(transcript.text, "23 euros, chez moi.")
        XCTAssertEqual(transcript.engineRaw, engine)

        let unchanged = DictationTranscript(engine: "Bonjour", corrected: "Bonjour").withoutHesitations(languageCode: "fr")
        XCTAssertNil(unchanged.engineRaw)
    }

    /// The user's own spelling stays, also when the number pass before it moved the text.
    func testAVocabularyWordIsKept() throws {
        let hum = try XCTUnwrap(VocabularyEntry(term: "Hum", variants: ["home app"]))
        for (engine, expected) in [
            ("Euh, le home app coûte euh dix euros.", "Le Hum coûte 10 euros."),
            ("Euh, vingt-trois fois le home app, hum, dix euros.", "23 fois le Hum, 10 euros.")
        ] {
            let vocabulary = VocabularyReplacer.outcome(engine, entries: [hum])
            let transcript = DictationTranscript(engine: engine, vocabulary: vocabulary)
                .withSpokenNumbers(languageCode: "fr").withoutHesitations(languageCode: "fr")
            XCTAssertEqual(transcript.text, expected)
            XCTAssertEqual(transcript.engineRaw, engine)
        }
    }

    /// A lowercase spelling the user saved gets no capital.
    func testAVocabularyWordGetsNoCapital() {
        XCTAssertEqual(HesitationSounds.removed(from: "Euh, dictus marche.", languageCode: "fr", keeping: ["dictus"]),
                       "dictus marche.")
    }

    // MARK: - The call site

    /// DictusApp has no test for this order: after the numbers, before the app and the
    /// keyboard part ways, so one call serves both.
    func testTheCoordinatorRunsItOnceBetweenTheNumbersAndTheSplit() throws {
        let root = (0..<4).reduce(URL(fileURLWithPath: #filePath)) { url, _ in url.deletingLastPathComponent() }
        let source = try String(contentsOf: root.appendingPathComponent("DictusApp/DictationCoordinator.swift"), encoding: .utf8)
        let calls = source.components(separatedBy: "transcript.withoutHesitations(")
        guard calls.count == 2 else { return XCTFail("\(calls.count - 1) calls, expected one") }
        XCTAssertTrue(calls[0].contains("transcript.withSpokenNumbers("))
        XCTAssertTrue(calls[1].contains("switch dictationOrigin"))
    }
}
