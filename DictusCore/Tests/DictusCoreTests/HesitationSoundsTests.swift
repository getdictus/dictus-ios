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

    /// The French list is the five sounds Pierre approved, and only them (#1379 review).
    func testEnglishSoundsStayInFrench() {
        for sound in ["uh", "um", "uhm", "erm", "mm"] {
            let text = "Je voudrais \(sound) un café."
            assertFrench(text, text)
        }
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

    /// A quote or a bracket that opens after the first sound stays (#1379 review).
    func testAnOpeningMarkAfterALeadingSoundStays() {
        assertFrench("Euh, « bonjour ».", "« Bonjour ».")
        assertFrench("Euh, «\u{A0}bonjour\u{A0}».", "«\u{A0}Bonjour\u{A0}».")
        assertFrench("Euh, hum, « bonjour ».", "« Bonjour ».")
        assertEnglish("Um, “hello”, she said.", "“Hello”, she said.")
        assertEnglish("Um, \"hello\", she said.", "\"Hello\", she said.")
        assertEnglish("Um (maybe) we go.", "(Maybe) we go.")
    }

    func testAClosingMarkAfterASoundStays() {
        assertFrench("« Oui, euh », dit-il.", "« Oui », dit-il.")
        assertFrench("« Oui. Euh. » Il part.", "« Oui. » Il part.")
        assertEnglish("We go (now! Um) or later.", "We go (now!) or later.")
        assertEnglish("\"We go. Um\" she said.", "\"We go.\" she said.")
    }

    /// The sound's full stop wins over the comma before it, and the closing quote stays (#1379 review).
    func testATerminatorAfterAClosingQuoteStays() {
        for mark in [".", "?", "!", "..."] {
            assertEnglish("Use “red”, um\(mark) Then stop.", "Use “red”\(mark) Then stop.")
            assertEnglish("Use “red” um\(mark) Then stop.", "Use “red”\(mark) Then stop.")
            assertEnglish("Use \"red\", um\(mark) Then stop.", "Use \"red\"\(mark) Then stop.")
            assertEnglish("Use “red,” um\(mark) Then stop.", "Use “red”\(mark) Then stop.")
            assertEnglish("Use (red), um\(mark) Then stop.", "Use (red)\(mark) Then stop.")
            assertEnglish("Use “red”, um\(mark)", "Use “red”\(mark)")
        }
        assertFrench("Dis « rouge », euh. Puis arrête.", "Dis « rouge ». Puis arrête.")
        assertFrench("Tu dis « rouge », euh ? Puis arrête.", "Tu dis « rouge » ? Puis arrête.")
        assertFrench("Dis « rouge », euh ! Puis arrête.", "Dis « rouge » ! Puis arrête.")
        assertEnglish("Use (“red”, um.) Then stop.", "Use (“red”.) Then stop.")
        // The quoted sentence already has its end.
        assertEnglish("She said “stop!”, um. Then she left.", "She said “stop!” Then she left.")
        assertEnglish("“Stop.” Um. Then she left.", "“Stop.” Then she left.")
    }

    func testAClosingQuoteBeforeASoundStays() {
        assertEnglish("Use “red”, um, then stop.", "Use “red”, then stop.")
        assertEnglish("Use “red” um, then stop.", "Use “red” then stop.")
        assertEnglish("Use “red”, um", "Use “red”")
        assertEnglish("Use “red”, um, “blue”.", "Use “red”, “blue”.")
        assertEnglish("Use “red”, Um, then stop.", "Use “red”, then stop.")
        assertEnglish("(“red”, um) or blue.", "(“red”) or blue.")
    }

    func testTheStrongerSeparatorStays() {
        assertEnglish("We go; um. Then we stop.", "We go. Then we stop.")
        assertEnglish("We go, um; then we stop.", "We go; then we stop.")
        assertFrench("Un café euh — un thé.", "Un café — un thé.")
    }

    /// Every mark around one or two sounds, at the start, in the middle and at the end: no word,
    /// quote or bracket is lost, a sentence keeps its end, and no separator is doubled.
    func testEveryCombinationOfMarksAroundASound() {
        let pairs = [("“", "”"), ("« ", " »"), ("(", ")"), ("\"", "\"")]
        let marks = ["", ",", ".", " ?", "!", "...", "…", ";", " :", " —"]
        var count = 0
        func check(_ text: String, _ sound: String, endsSentence: Bool) {
            count += 1
            let output = HesitationSounds.removed(from: text, languageCode: "en")
            let kept = text.replacingOccurrences(of: sound, with: "")
            func quotes(_ text: String) -> String { text.filter { "“”«»()\"".contains($0) } }
            func words(_ text: String) -> [Substring] { text.lowercased().split { !$0.isLetter } }
            XCTAssertEqual(quotes(output), quotes(text), "\(text) → \(output)")
            XCTAssertEqual(words(output), words(kept), "\(text) → \(output)")
            if endsSentence { XCTAssertTrue(output.contains { ".?!…".contains($0) }, "\(text) → \(output)") }
            let broken = #"  |[,;:—]\s*[,;:.?!…—]|[?!…;:]\s*[,;:.?!…—]|\.\s*[,;:?!…—]|^[\s,;:.?!…—]|[\s,—]$|,\s*[”»)]\s*[,;:.?!…—]"#
            XCTAssertNil(output.range(of: broken, options: .regularExpression), "\(text) → \(output)")
            // “red, um” leaves no comma before the closing mark; “red,” um keeps the user's own.
            if text.range(of: #"red,\s*[”»)"]"#, options: .regularExpression) == nil {
                XCTAssertNil(output.range(of: #",\s*[”»)]"#, options: .regularExpression), "\(text) → \(output)")
            }
        }
        for (open, close) in pairs {
            for before in marks {
                for after in marks {
                    for sound in ["um", "um, uh"] {
                        let ends = [before, after].contains { $0.contains { ".?!…".contains($0) } }
                        check("Use red\(before) \(sound)\(after) then stop", sound, endsSentence: ends)
                        check("Use \(open)red\(close)\(before) \(sound)\(after) then stop", sound, endsSentence: ends)
                        check("Use \(open)red\(before)\(close) \(sound)\(after) then stop", sound, endsSentence: ends)
                        check("Use \(open)red\(before) \(sound)\(after)\(close) then stop", sound, endsSentence: ends)
                        check("Use red\(before) \(sound)\(after) \(open)then\(close) stop", sound, endsSentence: ends)
                        check("Use red\(before) \(open)\(sound)\(after) then\(close) stop", sound, endsSentence: false)
                        check("Use \(open)red\(close)\(before) \(sound)\(after)", sound, endsSentence: ends)
                        check("Use \(open)red\(before) \(sound)\(after)\(close)", sound, endsSentence: ends)
                    }
                }
                for sound in ["Um", "Um, uh"] {
                    check("\(sound)\(before) \(open)then\(close) stop", sound, endsSentence: false)
                    check("\(open)\(sound)\(before) then\(close) stop", sound, endsSentence: false)
                    check("\(sound)\(before) then stop", sound, endsSentence: false)
                }
            }
        }
        XCTAssertEqual(count, 6_640)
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

    func testACompoundWithAUnicodeHyphenStays() {
        assertEnglish("Uh\u{2010}huh, I agree.", "Uh\u{2010}huh, I agree.")
    }

    func testACompoundWithANonBreakingHyphenStays() {
        assertEnglish("Uh\u{2011}huh, I agree.", "Uh\u{2011}huh, I agree.")
    }

    func testAUnitStays() {
        for text in ["A 5 mm screw.", "A 35mm film.", "It is 5 mm."] { assertEnglish(text, text) }
        for text in ["Une vis de 5 mm.", "Environ 3 hm.", "La largeur en mm."] { assertFrench(text, text) }
    }

    /// The number pass leaves "five mm" in words, so the unit is read after words too (#1379 review).
    func testAUnitAfterANumberInWordsStays() {
        for (engine, expected) in [
            ("Use a five mm screw.", "Use a five mm screw."),
            ("Five mm is enough, um, for me.", "Five mm is enough, for me."),
            ("Use a twenty five mm screw.", "Use a 25 mm screw."),
            ("Use a hundred mm screw.", "Use a hundred mm screw."),
            ("Use a two point five mm screw.", "Use a two point five mm screw."),
            ("It is five hm long.", "It is five hm long."),
            ("Use a five um mm screw.", "Use a five mm screw."),
            ("I want five, mm, maybe six.", "I want five, maybe six.")
        ] {
            XCTAssertEqual(bothPasses(engine, "en"), expected)
        }
        XCTAssertEqual(bothPasses("Euh, trois hm de route.", "fr"), "Trois hm de route.")
        XCTAssertEqual(bothPasses("Deux virgule cinq mm, euh, de jeu.", "fr"), "2,5 mm, de jeu.")
    }

    private func bothPasses(_ engine: String, _ language: String) -> String {
        DictationTranscript(engine: engine, corrected: engine)
            .withSpokenNumbers(languageCode: language).withoutHesitations(languageCode: language).text
    }

    func testAQuotedSoundStays() {
        for text in ["Il a dit « euh » deux fois.", "Il a dit (euh) deux fois."] { assertFrench(text, text) }
        for text in ["She said “um” twice.", "She said \"um\" twice.", "“Um,” she said."] { assertEnglish(text, text) }
    }

    /// Only its own pair of marks protects a sound (#1379 review).
    func testASoundBeforeAQuoteIsNotQuoted() {
        assertEnglish("She said: um, “hello.”", "She said: “hello.”")
        assertEnglish("She said: um, \"hello.\"", "She said: \"hello.\"")
        assertFrench("Il a dit : euh, « oui ».", "Il a dit : « oui ».")
        assertEnglish("He said “hello” um “bye”.", "He said “hello” “bye”.")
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

    /// The protection covers the words the vocabulary wrote, not every word spelled the same,
    /// also when a number before them moved the text (#1379 review).
    func testOnlyTheMatchedVocabularyOccurrenceIsKept() throws {
        let labs = try XCTUnwrap(VocabularyEntry(term: "um Labs", variants: ["you em labs"]))
        for (engine, expected) in [
            ("I called you em labs, um, yesterday.", "I called um Labs, yesterday."),
            ("Um, twenty three people called you em labs, um, yesterday.", "23 people called um Labs, yesterday.")
        ] {
            let vocabulary = VocabularyReplacer.outcome(engine, entries: [labs])
            let transcript = DictationTranscript(engine: engine, vocabulary: vocabulary)
                .withSpokenNumbers(languageCode: "en").withoutHesitations(languageCode: "en")
            XCTAssertEqual(transcript.text, expected)
        }
    }

    /// A lowercase spelling the user saved gets no capital.
    func testAVocabularyWordGetsNoCapital() throws {
        let dictus = try XCTUnwrap(VocabularyEntry(term: "dictus", variants: ["dictusse"]))
        let engine = "Euh, dictusse marche."
        let vocabulary = VocabularyReplacer.outcome(engine, entries: [dictus])
        XCTAssertEqual(DictationTranscript(engine: engine, vocabulary: vocabulary).withoutHesitations(languageCode: "fr").text,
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
