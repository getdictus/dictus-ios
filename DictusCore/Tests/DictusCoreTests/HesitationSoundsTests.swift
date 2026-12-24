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
        for sound in ["euh", "euhhh", "euuuh", "heu", "heuuu", "hum", "hummm", "hmm", "hmmm", "mmh", "mmmhhh", "Euh", "EUH"] {
            assertFrench("Je voudrais \(sound) un café.", "Je voudrais un café.")
        }
    }

    func testEachEnglishSoundAndItsLengthenedForms() {
        for sound in ["uh", "uhhh", "um", "ummm", "erm", "ermmm", "uhm", "uhmm", "hmm", "hmmm", "mmm", "Mmm", "Um"] {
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

    // MARK: - What the gap cleanup may not touch (#1379 review)

    func testASymbolBesideASoundStays() {
        for (engine, expected) in [
            ("Um, @alice will reply.", "@alice will reply."), ("Ask, um, @alice.", "Ask, @alice."),
            ("Um, #swift is here.", "#swift is here."), ("Um, /tmp is full.", "/tmp is full."),
            ("Um, $5 is enough.", "$5 is enough."), ("It is, um, -5 degrees.", "It is, -5 degrees."),
            ("Um, -5 degrees.", "-5 degrees."), ("Um, .5 is enough.", ".5 is enough."), ("Um, ~5 people.", "~5 people."),
            ("Um, (maybe) yes.", "(Maybe) yes."), ("Um, 😀 hello.", "😀 Hello."), ("Good 😀 um, bye.", "Good 😀 bye."),
            ("Good, um 😀", "Good, 😀"), ("Um 😀", "😀"), ("Good, um :) bye.", "Good, :) bye."), ("Good. Um ;-)", "Good. ;-)"),
            ("I write C# um, daily.", "I write C# daily."), ("One + um two.", "One + two."), ("One um * two.", "One * two."),
            ("Um, alice@example.com is mine.", "alice@example.com is mine."), ("Um, km/h or mph.", "km/h or mph.")
        ] {
            XCTAssertEqual(bothPasses(engine, "en"), expected)
        }
    }

    /// Attached to something, the word is not a hesitation.
    func testASoundAttachedToASymbolStays() {
        for text in ["Ask @um now.", "See um.com today.", "Tag it #um please.", "Open /um now.", "Write um/uh here.", "Say um-hum now."] {
            XCTAssertEqual(bothPasses(text, "en"), text)
        }
        assertEnglish("I—um—think.", "I—think.")
        assertEnglish("Well...um...yes.", "Well...yes.")
    }

    /// The symbols of the user's own spelling stay, also when a number before them moved the text.
    func testTheSymbolsOfAVocabularyTermStay() throws {
        for (term, engine, expected) in [
            ("@alice", "Um, alice handle will reply.", "@alice will reply."),
            ("@alice", "Um, twenty three times, um, alice handle, um, replied.", "23 times, @alice, replied."),
            (", um -", "So alice handle um, yes.", "So , um - yes."),
            ("alice...", "Um, twenty three alice handle, um. Yes.", "23 alice.... Yes.")
        ] {
            let entry = try XCTUnwrap(VocabularyEntry(term: term, variants: ["alice handle"]))
            let transcript = DictationTranscript(engine: engine, vocabulary: VocabularyReplacer.outcome(engine, entries: [entry]))
                .withSpokenNumbers(languageCode: "en").withoutHesitations(languageCode: "en")
            XCTAssertEqual(transcript.text, expected)
        }
    }

    func testLineBreaksOnEitherSideStay() {
        for (engine, expected) in [
            ("The first item is done. Um,\n\nThe next item is open.", "The first item is done.\n\nThe next item is open."),
            ("The first item is done.\n\nUm, the next item is open.", "The first item is done.\n\nThe next item is open."),
            ("Milk, um\nbread", "Milk\nbread"), ("Milk um.\nBread", "Milk.\nBread"), ("Milk\num, bread", "Milk\nbread"),
            ("Milk\num\nbread", "Milk\n\nbread"), ("- um, milk\n- um, bread", "- milk\n- bread"),
            ("Milk um\n- bread", "Milk\n- bread"), ("“Milk”, um.\n“Bread”", "“Milk”.\n“Bread”"),
            ("(milk, um\n) bread", "(milk\n) bread"), ("Milk, um\n", "Milk\n")
        ] {
            XCTAssertEqual(bothPasses(engine, "en"), expected)
        }
    }

    /// On 20,000 generated texts: apart from the sounds, the spaces, the commas and the marks
    /// that merge, every character comes back in the same order, line breaks included.
    func testNothingElseIsEverLost() {
        var state: UInt64 = 1376
        func pick(_ choices: [String]) -> String {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return choices[Int((state >> 33) % UInt64(choices.count))]
        }
        let gaps = [" ", " ", " ", ", ", ". ", "? ", "! ", "; ", ": ", " — ", " - ", "... ", "… ", "\n", ",\n\n", ".\n- ", "\u{A0}"]
        let symbols = ["", "", "", "", "", "@", "#", "/", "$", "€", "%", "+", "*", "&", "=", "_", "~", "“", "”", "« ", " »", "(", ")", "\"",
                       "[", "]", "😀", "👩‍👩‍👧", "•", "→", "°", "'", "’"]
        var changed = 0
        for (language, sounds) in [("en", ["um", "Um", "uh", "hmm", "mm", "hm"]), ("fr", ["euh", "Euh", "hum", "mmh", "hm"])] {
            let words = sounds + sounds + ["yes", "Alice", "red", "cm", "km", "l'eau", "25"]
            let sound = "(?i)\\b(?:\(sounds.joined(separator: "|")))\\b"
            func kept(_ text: String) -> String {
                text.replacingOccurrences(of: sound, with: "", options: .regularExpression)
                    .filter { $0.isNewline || !($0.isWhitespace || ",.!?…;:-—".contains($0)) }.lowercased()
            }
            for _ in 0..<10_000 {
                let text = (0..<6).map { _ in pick(symbols) + pick(words) + pick(symbols) + pick(gaps) }.joined()
                let output = bothPasses(text, language)
                changed += output == bothPasses(text, "xx") ? 0 : 1
                // Silence: nothing but sounds, quotes and punctuation.
                if output.isEmpty { XCTAssertFalse(kept(text).contains { !"«»“”‘’()[]\"".contains($0) }, text); continue }
                XCTAssertEqual(kept(output), kept(text), "\(text) → \(output)")
            }
        }
        XCTAssertGreaterThan(changed, 5_000)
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
            if text.contains(":)") { return } // Read as a smiley, and kept whole.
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

    /// A mark attached to the word is part of a name, a full stop or an ellipsis is not (#1379 review).
    func testANameWithADotInFrontGetsNoCapital() {
        assertEnglish("Um, .gitignore is missing.", ".gitignore is missing.")
        assertEnglish("Um, “.gitignore” is missing.", "“.gitignore” is missing.")
        assertEnglish("Um, --help is missing.", "--help is missing.")
        assertEnglish("We stop. Um, we go.", "We stop. We go.")
        assertEnglish("We stop... Um, we go.", "We stop... We go.")
        assertEnglish("Um, ...we go.", "...We go.")
    }

    /// Only the end of a sentence, a new line or an opening passes the capital (#1379 review).
    func testNoCapitalAfterASemicolonOrAColon() {
        assertEnglish("We can go; Um, we should hurry.", "We can go; we should hurry.")
        assertFrench("Il faut : Euh, du pain.", "Il faut : du pain.")
        assertEnglish("We can go (Um, we should hurry).", "We can go (we should hurry).")
        for mark in [".", "!", "?", "…"] {
            assertEnglish("We can go\(mark) Um, we should hurry.", "We can go\(mark) We should hurry.")
        }
        assertEnglish("We can go\nUm, we should hurry.", "We can go\nWe should hurry.")
        assertEnglish("She said “Um, we should hurry.”", "She said “We should hurry.”")
        assertEnglish("We can go. (Um, we should hurry.)", "We can go. (We should hurry.)")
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

    /// "mm" and "hm" are units too: they go only where a comma or a sentence sets them apart
    /// (#1379 review).
    func testAUnitStays() {
        for text in [
            "A 5 mm screw.", "A 35mm film.", "It is 5 mm.", "Use a five mm screw.", "Five mm is enough.",
            "Use a hundred mm screw.", "Use a two point five mm screw.", "Use a two and a half mm spacer.",
            "A half mm spacer.", "The drawing is dimensioned in mm.", "Length (mm)", "Length (mm, cm)", "Units: mm.",
            "It moves at 3 mm/s.", "Speed in mm/s.", "It is five hm long.", "In cm, mm, km.", "In cm, mm or km.",
            "Use metric, mm preferably.", "Pick one. mm is the unit.", "mm is the unit.", "cm\nmm\nkm"
        ] {
            XCTAssertEqual(bothPasses(text, "en"), text)
        }
        for text in ["Une vis de 5 mm.", "Environ 3 hm.", "La largeur en mm.", "Trois hm de route.", "C'est à un hm.", "En hm."] {
            XCTAssertEqual(bothPasses(text, "fr"), text)
        }
        XCTAssertEqual(bothPasses("Um, use a twenty five mm screw.", "en"), "Use a 25 mm screw.")
        XCTAssertEqual(bothPasses("Um, mm is the unit.", "en"), "mm is the unit.")
        XCTAssertEqual(bothPasses("Deux virgule cinq mm, euh, de jeu.", "fr"), "2,5 mm, de jeu.")
    }

    func testAShortSoundSetApartGoes() {
        for (engine, expected) in [
            ("I want five, mm, maybe six.", "I want five, maybe six."), ("Hm, we can go.", "We can go."),
            ("We can go; hm, maybe not.", "We can go; maybe not."), ("We can go. Mm. Maybe not.", "We can go. Maybe not."),
            ("I'm, hm, tired.", "I'm, tired."), ("We can go, hm.", "We can go."), ("“Hm, yes”, she said.", "“Yes”, she said.")
        ] {
            XCTAssertEqual(bothPasses(engine, "en"), expected)
        }
        XCTAssertEqual(bothPasses("Oui, hm, demain.", "fr"), "Oui, demain.")
        // Left in on purpose: nothing tells it from the unit.
        XCTAssertEqual(bothPasses("I would like mm a coffee.", "en"), "I would like mm a coffee.")
    }

    private func bothPasses(_ engine: String, _ language: String) -> String {
        DictationTranscript(engine: engine, corrected: engine)
            .withSpokenNumbers(languageCode: language).withoutHesitations(languageCode: language).text
    }

    func testAQuotedSoundStays() {
        for text in ["Il a dit « euh » deux fois.", "Il a dit (euh) deux fois."] { assertFrench(text, text) }
        for text in ["She said “um” twice.", "She said \"um\" twice.", "“Um,” she said."] { assertEnglish(text, text) }
    }

    /// A colon or a semicolon may close the quoted sound, with the French spaces (#1379 review).
    func testAQuotedSoundWithAColonStays() {
        for text in [
            "Il a tapé « euh : » dans le champ.", "Il a tapé «\u{A0}euh\u{A0}:\u{A0}» dans le champ.",
            "Il a tapé «\u{202F}euh\u{202F};\u{202F}» dans le champ.", "Il a tapé \"euh:\" dans le champ.",
            "Il a tapé \"euh\u{A0}:\" dans le champ.", "Il a tapé \"euh\u{202F};\" dans le champ."
        ] {
            assertFrench(text, text)
        }
        assertEnglish("He typed “um:” in the field.", "He typed “um:” in the field.")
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
