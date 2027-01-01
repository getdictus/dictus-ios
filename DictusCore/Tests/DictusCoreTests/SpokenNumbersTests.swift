// DictusCore/Tests/DictusCoreTests/SpokenNumbersTests.swift
// The #1068 case table: every row of the diagnosis, Nemotron's word outputs as inputs, and
// the false positives the diagnosis measured on NeMo's full grammar.

import XCTest
@testable import DictusCore

final class SpokenNumbersTests: XCTestCase {

    private func assertFrench(_ input: String, _ expected: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(SpokenNumbers.converted(input, language: .french), expected, file: file, line: line)
    }

    private func assertEnglish(_ input: String, _ expected: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(SpokenNumbers.converted(input, language: .english), expected, file: file, line: line)
    }

    // MARK: - French, the diagnosis rows (Nemotron's outputs)

    func testFrenchDiagnosisRows() {
        assertFrench("J'ai compté mille soixante cinq personnes", "J'ai compté 1065 personnes")               // f01
        assertFrench("Ça coûte vingt-trois euros", "Ça coûte 23 euros")                                       // f02
        assertFrench("Rendez vous le sept décembre deux mille vingt-six", "Rendez vous le 7 décembre 2026")   // f03
        assertFrench("Le taux est de trois virgule cinq pour cent", "Le taux est de 3,5 %")                   // f04
        assertFrench("J'ai deux ou trois choses à faire", "J'ai deux ou trois choses à faire")                // f05
        assertFrench("Je vais voir un ami", "Je vais voir un ami")                                            // f06
        assertFrench(
            "Mon numéro est le zéro six douze trente-quatre cinquante-six soixante-dix-huit",
            "Mon numéro est le 06 12 34 56 78")                                                               // f07
        assertFrench("On se retrouve à quatorze heures trente", "On se retrouve à 14 h 30")                    // f08
        assertFrench("J'ai ouvert trois P R ce matin", "J'ai ouvert 3 P R ce matin")                           // f09
        assertFrench("Mille excuses pour le retard", "Mille excuses pour le retard")                          // f10
        assertFrench(
            "Il est arrivé premier, elle est arrivée deuxième",
            "Il est arrivé premier, elle est arrivée deuxième")                                               // f11
        assertFrench(
            "La réunion est le vingt-cinq novembre à neuf heures",
            "La réunion est le 25 novembre à 9 heures")                                                       // f12
        assertFrench("Mille soixante-cinq.", "1065.")                                                         // v01
        assertFrench(
            "Alors le total c'est mille soixante cinq. Voilà",
            "Alors le total c'est 1065. Voilà")                                                               // v03
        assertFrench(
            "Il me faut vingt-trois peut être vingt quatre exemplaires",
            "Il me faut 23 peut être 24 exemplaires")                                                         // v04
        assertFrench(
            "On a fait trois cent quarante deux ventes et quinze retours",
            "On a fait 342 ventes et 15 retours")                                                             // v06
    }

    func testFrenchParakeetOutputsAreLeftAlone() {
        for text in [
            "J'ai compté 1065 personnes.", "Ça coûte 23 euros.", "Rendez-vous le 7 décembre 2026.",
            "Le taux est de 3,5%.", "Mon numéro est le 06 12 34 56 78.", "On se retrouve à 14h30.",
            "J'ai ouvert 3 PR ce matin.", "La réunion est le 25 novembre à 9h."
        ] {
            assertFrench(text, text)
        }
    }

    // MARK: - French, false positives

    func testFrenchWordsThatStayWords() {
        assertFrench("J'ai deux ou trois choses à faire.", "J'ai deux ou trois choses à faire.")
        assertFrench("Mille excuses.", "Mille excuses.")
        assertFrench("Le premier ministre a parlé.", "Le premier ministre a parlé.")
        assertFrench("Je te l'ai dit cent fois.", "Je te l'ai dit cent fois.")
        assertFrench("Les quatre cents coups.", "Les quatre cents coups.")
        assertFrench("J'ai vu trente-six chandelles.", "J'ai vu trente-six chandelles.")
        assertFrench("En deux temps trois mouvements.", "En deux temps trois mouvements.")
        assertFrench("Il fait les cent pas.", "Il fait les cent pas.")
        assertFrench("Un quatre-quarts.", "Un quatre-quarts.")
        assertFrench("Il était sur son trente et un.", "Il était sur son trente et un.")
        assertFrench("Elle s'est mise sur son trente-et-un.", "Elle s'est mise sur son trente-et-un.")
        assertFrench("Ils sont sur leur trente et un ce soir.", "Ils sont sur leur trente et un ce soir.")
        assertFrench("Il y a plus de monde.", "Il y a plus de monde.")
        assertFrench("C'est le point important.", "C'est le point important.")
        assertFrench("Un deuxième essai, une quatrième fois.", "Un deuxième essai, une quatrième fois.")
        assertFrench("Pendant une heure, d'une minute à l'autre.", "Pendant une heure, d'une minute à l'autre.")
        assertFrench("Deux baguettes et trois comme ça.", "Deux baguettes et trois comme ça.")
        assertFrench("Dans deux minutes.", "Dans deux minutes.")
        assertFrench("Il a un an.", "Il a un an.")
        assertFrench("Un million de fois merci.", "Un million de fois merci.")
    }

    // MARK: - French, numbers

    func testFrenchCardinals() {
        assertFrench("Elle a vingt et un ans", "Elle a 21 ans")
        assertFrench("vingt-quatre", "24")
        assertFrench("dix-sept, dix huit et dix-neuf", "17, 18 et 19")
        assertFrench("soixante et onze", "71")
        assertFrench("quatre-vingts", "80")
        assertFrench("quatre-vingt-dix-neuf", "99")
        assertFrench("quatre vingt onze", "91")
        assertFrench("deux cents", "200")
        assertFrench("deux mille cinq cents euros", "2500 euros")
        assertFrench("douze mille cinq cents", "12 500")
        assertFrench("trois millions", "3 millions")
        assertFrench("deux millions trois cent mille", "2 300 000")
        assertFrench("trois euros", "3 euros")
        assertFrench("cinq kilos", "5 kilos")
        assertFrench("quinze", "15")
        assertFrench("douze", "douze")
        assertFrench("cent pour cent", "100 %")
        assertFrench("trois pour cent", "3 %")
        assertFrench("Vingt-trois euros.", "23 euros.")
    }

    // MARK: - After a numbering word (#1215)

    func testFrenchNumberAfterANumberingWord() {
        assertFrench("numéro cinq", "numéro 5")
        assertFrench("le numéro cinq cent dix", "le numéro 510")
        assertFrench("cinq cent dix euros", "510 euros")
        assertFrench("l'issue numéro cinq ?", "l'issue numéro 5 ?")
        assertFrench("Numéro cinq.", "Numéro 5.")
        assertFrench("le n° trois", "le n° 3")
        assertFrench("la PR douze", "la PR 12")
        assertFrench("l'issue sept", "l'issue 7")
        assertFrench("à la page trois", "à la page 3")
        assertFrench("le chapitre deux", "le chapitre 2")
        // Only the first number of the span: "page trois" is numbered, "quatre" is not.
        assertFrench("page trois quatre fois", "page 3 quatre fois")
    }

    func testFrenchNumberingWordKeepsTheGuards() {
        assertFrench("un numéro de téléphone", "un numéro de téléphone")
        assertFrench("Donne-moi ton numéro, deux minutes.", "Donne-moi ton numéro, deux minutes.")
        // The article and a scale word alone stay words, after a numbering word too.
        assertFrench("l'ennemi public numéro un", "l'ennemi public numéro un")
        assertFrench("page mille", "page mille")
        // An idiom stays an idiom.
        assertFrench("la page cent fois relue", "la page cent fois relue")
        // A comma or a full stop in between: the number is not the numbering word's.
        assertFrench("C'est la page. Trois amis", "C'est la page. Trois amis")
        assertFrench("le numéro, cinq", "le numéro, cinq")
        // A phone number keeps its own rule.
        assertFrench(
            "mon numéro zéro six douze trente-quatre cinquante-six soixante-dix-huit",
            "mon numéro 06 12 34 56 78")
    }

    func testFrenchDatesAndTimes() {
        assertFrench("le premier décembre", "le 1er décembre")
        assertFrench("le premier ministre", "le premier ministre")
        assertFrench("le trois mars", "le 3 mars")
        assertFrench("le trente et un décembre deux mille vingt-cinq", "le 31 décembre 2025")
        assertFrench("à neuf heures trente", "à 9 h 30")
        assertFrench("à quatorze heures cinq", "à 14 h 05")
        assertFrench("à une heure trente", "à 1 h 30")
        assertFrench("deux heures trente minutes", "2 heures 30 minutes")
        assertFrench("à quatorze heures", "à 14 heures")
        assertFrench("vers vingt heures", "vers 20 heures")
    }

    func testFrenchDecimals() {
        assertFrench("deux virgule cinq kilos", "2,5 kilos")
        assertFrench("zéro virgule zéro cinq pour cent", "0,05 %")
        // A lone "virgule" is the user's spoken comma, left for the polish.
        assertFrench("j'en ai deux virgule trois aussi", "j'en ai deux virgule trois aussi")
    }

    /// A scale word closes a decimal amount, it is never a fractional digit (#1328 review:
    /// "two point five million dollars" was written "2.5000000 dollars").
    func testDecimalsBeforeAScaleKeepTheScaleWord() {
        assertEnglish("It costs two point five million dollars.", "It costs 2.5 million dollars.")
        assertEnglish("two point five million people", "2.5 million people")
        assertEnglish("one point two five billion", "1.25 billion")
        assertEnglish("It costs two point five dollars.", "It costs 2.5 dollars.")
        assertFrench("Ça coûte deux virgule cinq millions d'euros.", "Ça coûte 2,5 millions d'euros.")
        assertFrench("deux virgule cinq milliards", "2,5 milliards")
        assertFrench("deux virgule cinq kilos", "2,5 kilos")
    }

    /// « virgule » before digits and a scale word is a decimal, whatever follows. The second
    /// sentence can be meant as « Ils étaient deux, cinq millions de personnes… », and loses
    /// its spoken comma. Accepted on purpose (PR #1328, 2026-12-21): « deux virgule cinq
    /// millions » means 2,5 millions in the vast majority of dictations, the sentence is a
    /// run-on that needs a full stop anyway, and « de personnes » follows a real amount just as
    /// well, so nothing here tells the two apart.
    func testAScaledVirguleIsAlwaysADecimal() {
        assertFrench("deux virgule cinq millions d'euros", "2,5 millions d'euros")
        assertFrench("Ils étaient deux virgule cinq millions de personnes les regardaient.",
                     "Ils étaient 2,5 millions de personnes les regardaient.")
    }

    /// A scale anywhere but at the very end, or a hundred in the decimal part: the whole
    /// expression stays in words. "two point five million five hundred dollars" was written
    /// "2.5000500 dollars" (#1328 review).
    func testAnUnclearScaledDecimalStaysInWords() {
        for text in [
            "It costs two point five million five hundred dollars.",
            "two point five million five hundred percent",
            "two point five million two thousand",
            "two thousand point five million dollars",
            "two point five hundred dollars"
        ] {
            assertEnglish(text, text)
        }
        for text in [
            "Ça coûte deux virgule cinq millions cinq cents euros.",
            "deux virgule cinq millions deux cent mille euros",
            "deux virgule cinq millions cinq cents pour cent",
            "deux mille virgule cinq millions d'euros",
            "deux virgule cinq cents euros"
        ] {
            assertFrench(text, text)
        }
        // "and" opens a second number, as it does after a whole one: both are as spoken.
        assertEnglish("two point five million and five hundred dollars", "2.5 million and 500 dollars")
        // The whole part may hold hundreds, and thousands when no scale closes the number.
        assertEnglish("two hundred point five million dollars", "200.5 million dollars")
        assertFrench("deux mille virgule cinq kilos", "2000,5 kilos")
        assertEnglish("two point five hundred thousand dollars", "two point five hundred thousand dollars")
        assertEnglish("two point million dollars", "two point million dollars")
        assertFrench("deux virgule cinq millions pour cent", "deux virgule cinq millions pour cent")
    }

    func testFrenchPhoneNumbers() {
        assertFrench("zéro six douze trente-quatre cinquante-six soixante-dix-huit", "06 12 34 56 78")
        assertFrench("zéro un quarante-deux zéro cinq dix", "01 42 05 10")
        assertFrench("zéro six, douze", "zéro six, douze")
    }

    // MARK: - English, the diagnosis rows (Nemotron's outputs, and Parakeet's gaps)

    func testEnglishDiagnosisRows() {
        assertEnglish("We counted one thousand sixty five people", "We counted 1065 people")                 // e01
        assertEnglish("It costs twenty three dollars", "It costs 23 dollars")                                 // e02
        assertEnglish("See you on December seven twenty twenty six", "See you on December 7, 2026")          // e03
        assertEnglish("The rate is three point five percent", "The rate is 3.5%")                             // e04
        assertEnglish("I have two or three things to do", "I have two or three things to do")                // e05
        assertEnglish("Meeting one friend", "Meeting one friend")                                             // e06
        assertEnglish(
            "My number is five five five one two three four five six seven.",
            "My number is 555 123 4567.")                                                                     // e07
        assertEnglish("Let's meet a two thirty PM", "Let's meet a 2:30 PM")                                   // e08
        assertEnglish("She finished first and he came second", "She finished first and he came second")       // e09
        assertEnglish("I opened three PRs this morning", "I opened 3 PRs this morning")                       // e10
    }

    func testEnglishWordsThatStayWords() {
        assertEnglish("I'm meeting one friend.", "I'm meeting one friend.")
        assertEnglish("A hundred people came.", "A hundred people came.")
        assertEnglish("First of all, thanks.", "First of all, thanks.")
        assertEnglish("Meet me at the station.", "Meet me at the station.")
        assertEnglish("It's open twenty four seven.", "It's open twenty four seven.")
        assertEnglish("I need forty winks.", "I need forty winks.")
        assertEnglish("Three thirty-page reports.", "Three 30-page reports.")
        assertEnglish("You may two-step.", "You may two-step.")
        assertEnglish("one, two, three, go", "one, two, three, go")
    }

    func testEnglishNumbersDatesAndTimes() {
        assertEnglish("one hundred and five", "105")
        assertEnglish("twelve thousand five hundred", "12,500")
        assertEnglish("twenty-one years old", "21 years old")
        assertEnglish("five percent", "5%")
        assertEnglish("move it to three thirty in the afternoon", "move it to 3:30 in the afternoon")
        assertEnglish("three thirty", "three 30")
        assertEnglish("move it at three thirty", "move it at 3:30")
        assertEnglish("by ten fifteen a.m.", "by 10:15 a.m.")
        assertEnglish("March seventh", "March 7")
        assertEnglish("on May twenty-first", "on May 21")
        assertEnglish("December seven two thousand twenty six", "December 7, 2026")
        assertEnglish("back in nineteen eighty four", "back in 1984")
        assertEnglish("two dollars", "2 dollars")
    }

    func testEnglishNumberAfterANumberingWord() {
        assertEnglish("number five", "number 5")
        assertEnglish("see issue five?", "see issue 5?")
        assertEnglish("on page three", "on page 3")
        assertEnglish("chapter two", "chapter 2")
        assertEnglish("number five hundred ten", "number 510")
        assertEnglish("my phone number is private", "my phone number is private")
        assertEnglish("public enemy number one", "public enemy number one")
        assertEnglish("a number of things", "a number of things")
    }

    // MARK: - Number words next to digits (#1221)

    func testFrenchNumberWordsTouchingDigitsStayAsWritten() {
        assertFrench("5 cent 6 euros", "5 cent 6 euros")
        assertFrench("numéro 5 cent six", "numéro 5 cent six")
        assertFrench("cinq cent 10 euros", "cinq cent 10 euros")
        assertFrench("5cent", "5cent")
        assertFrench("2 millions", "2 millions")
        assertFrench("2 millions cinq cent mille", "2 millions cinq cent mille")
        assertFrench("3 mille", "3 mille")
        assertFrench("3 mille cinq cents", "3 mille cinq cents")
        assertFrench("à quatorze heures vingt 5", "à 14 heures vingt 5")
    }

    func testEnglishNumberWordsTouchingDigitsStayAsWritten() {
        assertEnglish("5 hundred", "5 hundred")
        assertEnglish("5 hundred twenty dollars", "5 hundred twenty dollars")
        assertEnglish("3 thousand five hundred", "3 thousand five hundred")
        assertEnglish("two hundred 50", "two hundred 50")
        assertEnglish("2 million", "2 million")
        assertEnglish("December twenty 5", "December twenty 5")
        assertEnglish("December seven twenty twenty 6", "December 7 twenty twenty 6")
    }

    func testDigitsAfterANumberJoinerStayWithTheNumber() {
        assertEnglish("one hundred and 5 euros", "one hundred and 5 euros")
        assertFrench("vingt et 1 euros", "vingt et 1 euros")
        assertFrench("soixante-et-11 euros", "soixante-et-11 euros")
        assertEnglish("twenty and 5 euros", "20 and 5 euros")
        assertEnglish("one hundred and 200 euros", "100 and 200 euros")
        assertFrench("vingt et 30 euros", "20 et 30 euros")
        assertFrench("quatre-vingt et 1 euros", "80 et 1 euros")
        assertFrench("vingt, et 1 euros", "20, et 1 euros")
        assertEnglish("one hundred and, 5 euros", "100 and, 5 euros")
    }

    /// Digits nearby that are not part of the same number change nothing.
    func testFrenchDigitsThatDoNotTouchTheSpan() {
        assertFrench("le quinze mars 2026", "le 15 mars 2026")
        assertFrench("le 15 mars deux mille vingt-six", "le 15 mars 2026")
        assertFrench("à quatorze heures 30", "à 14 heures 30")
        assertFrench("à 14 heures trente", "à 14 heures 30")
        assertFrench("3 virgule cinq pour cent", "3 virgule 5 %")
        assertFrench("le 4 à vingt pour cent", "le 4 à 20 %")
        assertFrench("J'en ai 5. Vingt-trois euros", "J'en ai 5. 23 euros")
        assertFrench("j'en ai 5, vingt-trois euros", "j'en ai 5, 23 euros")
        assertFrench("j'en ai 5\nvingt-trois euros", "j'en ai 5\n23 euros")
        assertFrench("vingt-trois, 5 euros", "23, 5 euros")
        assertFrench("5 euros vingt", "5 euros 20")
        assertFrench(
            "le 7, zéro six douze trente-quatre cinquante-six soixante-dix-huit",
            "le 7, 06 12 34 56 78")
    }

    func testEnglishDigitsThatDoNotTouchTheSpan() {
        // The one exception: an English day touches its digit year.
        assertEnglish("December seven 2026", "December 7 2026")
        assertEnglish("March seventh 2026", "March 7 2026")
        assertEnglish("the 15 March two thousand twenty six", "the 15 March 2026")
        assertEnglish("3 point five percent", "3 point 5%")
        assertEnglish("on the 4 at two thirty", "on the 4 at 2:30")
        assertEnglish("It was 5. Twenty three dollars", "It was 5. 23 dollars")
        assertEnglish("I have 5, twenty three dollars", "I have 5, 23 dollars")
        assertEnglish(
            "in 2026, five five five one two three four five six seven",
            "in 2026, 555 123 4567")
    }

    /// The price of the rule: a whole number in words right after or before another one in
    /// digits used to convert, and now stays in words.
    func testCompleteNumberNextToDigitsStaysInWords() {
        assertFrench("en 2026 vingt personnes", "en 2026 vingt personnes")
        assertFrench(
            "06 quinze trente-quatre cinquante-six soixante-dix-huit",
            "06 quinze trente-quatre cinquante-six soixante-dix-huit")
        assertEnglish("December 7 twenty twenty six", "December 7 twenty twenty six")
    }

    /// Accepted on #1221: these two converted before the rule ("06 15 34 56", "en 2026 20
    /// personnes"). Leaving a whole number in words is chosen over inventing one, since the
    /// pass cannot tell it from the rest of a number the engine wrote half in digits.
    func testAcceptedTradeOffWholeNumberBesideDigitsIsNotConverted() {
        assertFrench("06 quinze trente-quatre cinquante-six", "06 quinze trente-quatre cinquante-six")
        assertFrench("en 2026 vingt personnes", "en 2026 vingt personnes")
    }

    func testPercentAfterDigitsStaysAsWritten() {
        assertFrench("5 pour cent", "5 pour cent")
        assertFrench("3,5 pour cent", "3,5 pour cent")
        assertFrench("5 pour cent de plus", "5 pour cent de plus")
        assertFrench("100 pour cent", "100 pour cent")
        assertFrench("5 pour cent vingt", "5 pour 120")
        assertEnglish("5 percent", "5 percent")
        assertEnglish("3.5 per cent", "3.5 per cent")
    }

    /// What follows a kept span stays with it: its decimal, its percent (#1307 review).
    func testKeptSpanKeepsItsDecimalAndPercent() {
        assertFrench("12 trois virgule cinq pour cent", "12 trois virgule cinq pour cent")
        assertFrench("12 trois pour cent", "12 trois pour cent")
        assertFrench("12 trois virgule cinq kilos", "12 trois virgule cinq kilos")
        assertEnglish("12 three point five percent", "12 three point five percent")
        assertFrench("5 cent six virgule 5 pour cent", "5 cent six virgule 5 pour cent")
        assertFrench("5 cent 6 pour cent", "5 cent 6 pour cent")
        assertFrench("vingt et 1 pour cent", "vingt et 1 pour cent")
    }

    /// A "virgule" with no unit or percent after it is the spoken comma: what follows it is a
    /// number of its own (#1307 review).
    func testKeptSpanStopsAtASpokenComma() {
        assertFrench("5 cent six virgule vingt et trente euros", "5 cent six virgule 20 et 30 euros")
        assertFrench(
            "le dernier numéro est 5 cent six virgule vingt personnes ont répondu",
            "le dernier numéro est 5 cent six virgule 20 personnes ont répondu")
    }

    /// An English day of any shape keeps the rule: digits after it are its year or nothing.
    func testEnglishOrdinalDayTouchingDigitsStaysAsWritten() {
        assertEnglish("December seventh 5", "December seventh 5")
        assertEnglish("December twenty first 5", "December twenty first 5")
        assertEnglish("December seventh 2026", "December 7 2026")
    }

    // MARK: - Shape of the call

    func testOtherLanguagesAreUntouched() {
        XCTAssertEqual(SpokenNumbers.converted("vingt-trois euros", languageCode: "de"), "vingt-trois euros")
        XCTAssertEqual(SpokenNumbers.converted("vingt-trois euros", languageCode: nil), "vingt-trois euros")
        XCTAssertEqual(SpokenNumbers.converted("vingt-trois euros", languageCode: "fr-FR"), "23 euros")
    }

    func testEverySeparatorIsKept() {
        assertFrench("  Bonjour,\nvingt-trois euros !  ", "  Bonjour,\n23 euros !  ")
        assertFrench("", "")
    }

    // MARK: - The transcript

    func testTranscriptKeepsTheEngineWords() {
        let transcript = DictationTranscript(engine: "vingt-trois euros", corrected: "vingt-trois euros")
            .withSpokenNumbers(languageCode: "fr")
        XCTAssertEqual(transcript.text, "23 euros")
        XCTAssertEqual(transcript.engineRaw, "vingt-trois euros")

        let vocabulary = DictationTranscript(engine: "vingt-trois euros chez dictus", corrected: "vingt-trois euros chez Dictus")
            .withSpokenNumbers(languageCode: "fr")
        XCTAssertEqual(vocabulary.text, "23 euros chez Dictus")
        XCTAssertEqual(vocabulary.engineRaw, "vingt-trois euros chez dictus")

        let unchanged = DictationTranscript(engine: "Bonjour", corrected: "Bonjour").withSpokenNumbers(languageCode: "fr")
        XCTAssertNil(unchanged.engineRaw)
    }

    /// Outside the idiom, « trente et un » is a number like any other.
    func testThirtyOneOutsideTheIdiomIsConverted() {
        assertFrench("Il a trente et un ans.", "Il a 31 ans.")
        assertFrench("J'ai compté trente et un sons différents.", "J'ai compté 31 sons différents.")
        // The idiom is one phrase, opened by « sur » (#1328 review).
        assertFrench("Ils montent le son. Trente et un euros suffiront.", "Ils montent le son. 31 euros suffiront.")
        assertFrench("Il compte sur son. Trente et un euros.", "Il compte sur son. 31 euros.")
        assertFrench("Ils ont eu leur trente et un euros.", "Ils ont eu leur 31 euros.")
        // The idiom covers its own words only: a larger number starting there converts.
        assertFrench("Il compte sur son trente et un mille euros.", "Il compte sur son 31 000 euros.")
        assertFrench("Il a gagné son trente et un mille euros.", "Il a gagné son 31 000 euros.")
        assertFrench("Ils ont touché leur trente et un millions.", "Ils ont touché leur 31 millions.")
    }

    // MARK: - What the vocabulary wrote

    private func afterVocabulary(_ engine: String, _ entries: [VocabularyEntry?]) -> DictationTranscript {
        XCTAssertFalse(entries.contains { $0 == nil }, "an entry of this test is not valid")
        return DictationTranscript(engine: engine, vocabulary: VocabularyReplacer.outcome(engine, entries: entries.compactMap { $0 }))
            .withSpokenNumbers(languageCode: "fr")
    }

    /// The review's case on PR #1328: the spelling the user saved stays, the amount beside it
    /// converts.
    func testAVocabularySpellingIsNotConverted() {
        let studio = VocabularyEntry(term: "Studio Vingt-Trois", variants: ["studio vin trois", "studio vingt-trois"])
        let transcript = afterVocabulary("Le studio vin trois coûte vingt-trois euros.", [studio])
        XCTAssertEqual(transcript.text, "Le Studio Vingt-Trois coûte 23 euros.")
        XCTAssertEqual(transcript.engineRaw, "Le studio vin trois coûte vingt-trois euros.")
        // Accents before the term: offsets are bytes, on both sides.
        XCTAssertEqual(afterVocabulary("Été à trente-deux degrés au studio vin trois, à côté.", [studio]).text,
                       "Été à 32 degrés au Studio Vingt-Trois, à côté.")
        // The engine already wrote it as saved: nothing changes, and it still stays.
        XCTAssertEqual(afterVocabulary("Studio Vingt-Trois, vingt-trois euros.", [studio]).text,
                       "Studio Vingt-Trois, 23 euros.")
        // A number touching the spelling is its own number.
        XCTAssertEqual(afterVocabulary("studio vin trois cinq cents euros", [studio]).text,
                       "Studio Vingt-Trois 500 euros")
        // Without the entry, the same words are a number.
        XCTAssertEqual(afterVocabulary("Studio vingt-trois.", []).text, "Studio 23.")
    }

    /// The engine's é and the saved e + accent are equal strings of different lengths: the
    /// protected ranges must measure the text they come with (#1328 review).
    func testAVocabularySpellingWithDecomposedAccentsProtectsOnlyItself() {
        let cafe = VocabularyEntry(term: "Cafe\u{301} Re\u{301}tro", variants: ["caf\u{E9} r\u{E9}tro"])
        XCTAssertEqual(afterVocabulary("Caf\u{E9} R\u{E9}tro quinze euros", [cafe]).text, "Caf\u{E9} R\u{E9}tro 15 euros")
        XCTAssertEqual(afterVocabulary("caf\u{E9} r\u{E9}tro quinze euros", [cafe]).text, "Caf\u{E9} R\u{E9}tro 15 euros")
    }

    /// A spelling written by one scan is carried through the later scans chained rules need.
    func testAVocabularySpellingSurvivesALaterScan() {
        let entries = [VocabularyEntry(term: "Vingt-Trois", variants: ["vin trois"]),
                       VocabularyEntry(term: "Foo", variants: ["fuu"]),
                       VocabularyEntry(term: "Baz", variants: ["foo bar"])]
        XCTAssertEqual(afterVocabulary("fuu bar au vin trois pour vingt-trois euros", entries).text,
                       "Baz au Vingt-Trois pour 23 euros")
    }

    /// A unit the vocabulary wrote still tells the pass that the number before it counts.
    func testAVocabularyUnitStillTriggersTheNumberBeforeIt() {
        let kilos = VocabularyEntry(term: "Kilos", variants: ["kilo s"])
        XCTAssertEqual(afterVocabulary("cinq kilo s", [kilos]).text, "5 Kilos")
    }

    // MARK: - Which language the pass reads

    private func policy(_ mode: TranscriptionLanguageMode, keyboard: SupportedLanguage,
                        engine: SpeechEngine) -> TranscriptionLanguagePolicy {
        TranscriptionLanguagePolicy(mode: mode, keyboardLanguage: keyboard, engine: engine, modelIdentifier: "")
    }

    /// The review's case on PR #1328: Parakeet chooses the language from the audio, so an
    /// English keyboard says nothing about French speech. Before the fix the pass read
    /// `sttLanguageCode`, the keyboard's "en", and left the issue's example in words.
    func testParakeetFrenchSpeechOnAnEnglishKeyboardIsReadInFrench() {
        let text = "J'ai compté mille soixante-cinq personnes dans la salle ce matin."
        let parakeet = policy(.followKeyboard, keyboard: .english, engine: .parakeet)
        XCTAssertEqual(parakeet.sttLanguageCode, "en", "the code the old call read")
        XCTAssertEqual(DictationTranscript(engine: text, corrected: text)
            .withSpokenNumbers(languageCode: parakeet.sttLanguageCode).text, text, "the old result")

        let language = parakeet.spokenNumbersLanguageCode(languageMix: PolishLanguageMix.measure(text))
        XCTAssertEqual(language, "fr")
        XCTAssertEqual(DictationTranscript(engine: text, corrected: text).withSpokenNumbers(languageCode: language).text,
                       "J'ai compté 1065 personnes dans la salle ce matin.")
    }

    /// Whisper (or Nemotron) in Auto-detect is given no code: the transcript decides too.
    func testAutoDetectReadsTheTranscriptLanguage() {
        let text = "Nous avons reçu vingt-trois commandes depuis lundi dernier."
        let whisper = policy(.autoDetect, keyboard: .english, engine: .whisperKit)
        XCTAssertEqual(whisper.spokenNumbersLanguageCode(languageMix: PolishLanguageMix.measure(text)), "fr")
        let nemotron = policy(.autoDetect, keyboard: .english, engine: .nemotron)
        XCTAssertEqual(nemotron.spokenNumbersLanguageCode(languageMix: PolishLanguageMix.measure(text)), "fr")
    }

    /// A detected language other than French or English is passed on, so the pass leaves
    /// the text alone instead of reading it with the keyboard's lexicon.
    func testAnotherDetectedLanguageLeavesTheTextUnchanged() {
        let text = "Hemos contado mil sesenta y cinco personas en la sala esta mañana."
        let parakeet = policy(.followKeyboard, keyboard: .english, engine: .parakeet)
        let language = parakeet.spokenNumbersLanguageCode(languageMix: PolishLanguageMix.measure(text))
        XCTAssertEqual(language, "es")
        XCTAssertEqual(SpokenNumbers.converted(text, languageCode: language), text)
    }

    /// An engine forced to a language wrote in it: the code is used and the transcript is
    /// not even measured.
    func testAForcedCodeWinsWithoutMeasuring() {
        var measured = false
        let mix: () -> PolishLanguageMix = { measured = true; return .undetermined }
        XCTAssertEqual(policy(.followKeyboard, keyboard: .french, engine: .whisperKit)
            .spokenNumbersLanguageCode(languageMix: mix()), "fr")
        XCTAssertEqual(policy(.explicit(.english), keyboard: .french, engine: .nemotron)
            .spokenNumbersLanguageCode(languageMix: mix()), "en")
        XCTAssertFalse(measured)
    }

    /// Nothing readable, or no language holding enough of it: the keyboard is the guess.
    func testAnUnreadableTranscriptFallsBackToTheKeyboard() {
        let parakeet = policy(.followKeyboard, keyboard: .french, engine: .parakeet)
        XCTAssertEqual(parakeet.spokenNumbersLanguageCode(languageMix: .undetermined), "fr")
        let split = PolishLanguageMix(shares: ["fr": 0.5, "en": 0.5], dominantCode: "en",
                                      dominantShare: 0.5, countedCharacters: 40)
        XCTAssertEqual(parakeet.spokenNumbersLanguageCode(languageMix: split), "fr")
    }

    /// The issue's own example (#1068), through the call DictusApp makes on every dictation
    /// since the switch was removed (Pierre, 2026-12-21): no setting is read on the way.
    func testTheIssueExampleIsWrittenInDigitsWithNoSwitch() {
        let transcript = DictationTranscript(engine: "mille soixante-cinq", corrected: "mille soixante-cinq")
            .withSpokenNumbers(languageCode: "fr")
        XCTAssertEqual(transcript.text, "1065")
        XCTAssertEqual(transcript.engineRaw, "mille soixante-cinq")
    }

    // MARK: - #1465: plural scale words, regional tens, hyphens after a number

    func testTheRowsOfIssue1465() {
        assertFrench("des millions de personnes", "des millions de personnes")
        assertFrench("des milliards d'euros", "des milliards d'euros")
        assertFrench("nonante et un euros", "91 euros")
        assertEnglish("I have twenty twenty-dollar bills.", "I have 20 20-dollar bills.")
        assertEnglish("Extract data from three thirty-page reports.", "Extract data from three 30-page reports.")
    }

    func testAPluralScaleWordAloneStaysInWords() {
        for text in ["il y a des millions d'étoiles", "quelques milliards"] { assertFrench(text, text) }
    }

    func testTheRegionalTensTakeEtUn() {
        assertFrench("septante et un euros", "71 euros")
        assertFrench("huitante et un euros", "81 euros")
        assertFrench("octante et un euros", "81 euros")
        assertFrench("nonante et une personnes", "91 personnes")
        assertFrench("nonante-et-un euros", "91 euros")
        assertFrench("cent nonante et un euros", "191 euros")
        // The engine wrote the end in digits: kept as written, as « vingt et 1 ».
        for tens in ["septante", "huitante", "octante", "nonante"] {
            assertFrench("\(tens) et 1 euros", "\(tens) et 1 euros")
        }
    }

    func testANumberTiedByAHyphenIsNotTheEndOfAYearOrATime() {
        assertEnglish("nineteen fifteen-minute calls", "19 15-minute calls")
        assertEnglish("at two fifteen-minute calls", "at two 15-minute calls")
        // Accepted side effects of the rule, the same on Android.
        assertEnglish("nineteen eighty-four-style", "19 84-style")
        assertEnglish("at two thirty-ish", "at two 30-ish")
    }

    /// The engine's text of the capture in PR #1467, as Nemotron wrote it.
    func testTheTextOfTheScreenCapture() {
        assertFrench(
            "Il y a des millions de personnes dans la rue, trois millions de personnes sont venues. C'est la vingt deuxième fois que je le dis.",
            "Il y a des millions de personnes dans la rue, 3 millions de personnes sont venues. C'est la vingt deuxième fois que je le dis.")
    }

    /// What the #1465 rules leave alone.
    func testScalesYearsTimesAndTensAroundThoseRulesAreAsBefore() {
        assertFrench("trois millions", "3 millions")
        assertFrench("trois millions de personnes", "3 millions de personnes")
        assertFrench("deux milliards d'euros", "2 milliards d'euros")
        assertFrench("2,5 millions", "2,5 millions")
        assertFrench("deux virgule cinq millions de personnes", "2,5 millions de personnes")
        assertFrench("quatre-vingt et un euros", "80 et un euros")
        assertEnglish("back in nineteen eighty-four", "back in 1984")
        assertEnglish("in twenty twenty-six, then", "in 2026, then")
        assertEnglish("from three thirty", "from 3:30")
        assertEnglish("at two thirty-five", "at 2:35")
        assertEnglish("Three thirty-page reports", "Three 30-page reports")
    }

    // MARK: - #1466: compound ordinals, "May one"

    func testTheRowsOfIssue1466() {
        for text in [
            "la vingt-deuxième fois", "vingt et unième", "trente-sixième", "cent-cinquantième", "deux cent cinquantième"
        ] {
            assertFrench(text, text)
        }
        for text in ["She finished twenty-first.", "her twenty-second birthday", "May one ask a question?"] {
            assertEnglish(text, text)
        }
    }

    func testACompoundOrdinalStaysInWords() {
        for text in [
            "She finished twenty first.", "the thirty-fifth floor", "the one hundred twenty-first day",
            "the one hundred and first time", "the two hundred fiftieth", "the fifteen hundredth",
            "the twenty thousandth visitor", "the twenty-first of May",
            // Accepted side effect, the same on Android.
            "the first twenty third graders"
        ] {
            assertEnglish(text, text)
        }
        for text in [
            "la vingt deuxième fois", "la vingt-et-unième fois", "la vingt et unième fois", "la soixante et onzième",
            "la soixante-dix-septième", "la quatre-vingt-dixième", "la cent vingt-cinquième", "la nonante et unième fois",
            "le deux millième client", "le vingt millième client", "les vingt-cinquièmes rencontres",
            "la vingt-deuxie\u{300}me fois"
        ] {
            assertFrench(text, text)
        }
        // The numbers around it convert.
        assertEnglish("twenty-three people, the twenty-first of fifteen", "23 people, the twenty-first of 15")
        assertEnglish("twenty twenty-first", "20 twenty-first")
        assertFrench("vingt-trois euros la vingt-deuxième fois", "23 euros la vingt-deuxième fois")
    }

    /// An ordinal tied by a hyphen to the word after it belongs to that word (PR #1467 review).
    func testANumberBeforeAHyphenatedOrdinalStillConverts() {
        assertEnglish("We bought twenty first-class tickets.", "We bought 20 first-class tickets.")
        assertEnglish("twenty third-party apps", "20 third-party apps")
        assertEnglish("one hundred first-class tickets", "100 first-class tickets")
        assertEnglish("the first twenty third-graders", "the first 20 third-graders")
        // The ordinal is the number's own when a hyphen ties it to the number.
        assertEnglish("twenty-first-century art", "twenty-first-century art")
        // Without the hyphen, nothing tells "first class" from "twenty first".
        assertEnglish("twenty first class tickets", "twenty first class tickets")
    }

    /// Beside a number, these words are not the end of an ordinal.
    func testANumberBeforeAnotherOrdinalStillConverts() {
        assertFrench("les vingt premiers clients", "les 20 premiers clients")
        assertFrench("vingt centièmes de seconde", "20 centièmes de seconde")
        assertEnglish("twenty seconds", "20 seconds")
        assertEnglish("a twenty second break", "a 20 second break")
        assertEnglish("fifteen first prizes", "15 first prizes")
        assertEnglish("on May twenty-first", "on May 21")
        assertEnglish("May twenty second", "May 22")
        assertEnglish("May twenty-first twenty twenty-six", "May 21, 2026")
    }

    /// Inside a sentence the verb is written "may": only a "May" that opens one can be a question.
    func testMayOneIsAQuestionOnlyAtTheStartOfASentence() {
        for text in [
            "May one ask a question?", "May one ask why?", "May one of us leave?", "Thanks. May one ask why?",
            "Thanks! May one ask why?", "Really? May one ask why?", "Well… May one ask why?", "Thanks.\nMay one ask why?",
            "Thanks\nMay one ask why?", "\"May one ask why?\"", "“May one ask why?”", "Thanks. \"May one ask why?\"",
            "Thanks. “May one ask why?”", "\"Thanks.\" May one ask why?", "Thanks. (May one ask why?)", "why may one ask?"
        ] {
            assertEnglish(text, text)
        }
    }

    func testMayOneIsADateEverywhereElse() {
        assertEnglish("on May one", "on May 1")
        assertEnglish("It starts on May one at noon.", "It starts on May 1 at noon.")
        assertEnglish("from April two to May one", "from April 2 to May 1")
        assertEnglish("The meeting is scheduled for May one.", "The meeting is scheduled for May 1.")
        assertEnglish("Through May one", "Through May 1")
        assertEnglish("throughout May one", "throughout May 1")
        assertEnglish("as of May one", "as of May 1")
        assertEnglish("the week of May one", "the week of May 1")
        assertEnglish("between May one and May five", "between May 1 and May 5")
        assertEnglish("starting May one", "starting May 1")
        assertEnglish("during May one", "during May 1")
        assertEnglish("Monday, May one", "Monday, May 1")
        assertEnglish("The deadline is May one.", "The deadline is May 1.")
        assertEnglish("at nine a.m., May one at the office", "at nine a.m., May 1 at the office")
        // Accepted: after a colon or a comma, the same as before these rules.
        assertEnglish("He said: May one ask why?", "He said: May 1 ask why?")
        // At the start, what follows says it: a year, a range, a verb, or nothing tied to it.
        assertEnglish("May one twenty twenty-six", "May 1, 2026")
        assertEnglish("May one two thousand twenty-six", "May 1, 2026")
        assertEnglish("May one 2026", "May 1 2026")
        assertEnglish("May one, 2026", "May 1, 2026")
        assertEnglish("May one to May five", "May 1 to May 5")
        assertEnglish("May one through May five", "May 1 through May 5")
        assertEnglish("May one until May five", "May 1 until May 5")
        assertEnglish("May one till May five", "May 1 till May 5")
        assertEnglish("May one and May five", "May 1 and May 5")
        assertEnglish("May one is a holiday.", "May 1 is a holiday.")
        assertEnglish("May one was a holiday.", "May 1 was a holiday.")
        assertEnglish("May one will be a holiday.", "May 1 will be a holiday.")
        assertEnglish("May one.", "May 1.")
        // The other days and the other months are as before.
        assertEnglish("May two", "May 2")
        assertEnglish("May first", "May 1")
        assertEnglish("June one", "June 1")
        assertEnglish("June one is a holiday", "June 1 is a holiday")
    }

    // MARK: - Positions around the rules of #1465 and #1466

    private func slice(_ text: String, _ range: Range<Int>?) -> String? {
        range.map { String(decoding: Array(text.utf8)[$0], as: UTF8.self) }
    }

    /// A kept ordinal moves nothing; the numbers before it still move what the vocabulary wrote.
    func testTheVocabularyRangeFollowsTheTextAroundAnOrdinal() {
        let before = "nonante et un euros, la vingt-deuxième fois, des millions au "
        let start = before.utf8.count
        let outcome = SpokenNumbers.outcome(
            before + "Studio Vingt à quinze euros", languageCode: "fr", protecting: [start..<(start + "Studio Vingt".utf8.count)])
        XCTAssertEqual(outcome.text, "91 euros, la vingt-deuxième fois, des millions au Studio Vingt à 15 euros")
        XCTAssertEqual(slice(outcome.text, outcome.protected.first), "Studio Vingt")
    }

    /// On generated texts, every word that is not part of a number comes back in the same order,
    /// and the protected word is where the outcome says.
    func testNothingButNumbersEverChanges() throws {
        var state: UInt64 = 574
        func pick(_ choices: [String]) -> String {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return choices[Int((state >> 33) % UInt64(choices.count))]
        }
        let gaps = [" ", " ", " ", " ", " ", "-", ", ", ". ", "\n", "", "\u{A0}", " 😀 "]
        let others = ["Alice", "PR", "décembre", "December", "euros", "Kilos"]
        let pattern = try NSRegularExpression(pattern: others.joined(separator: "|"))
        func kept(_ text: String) -> [String] {
            let string = text as NSString
            return pattern.matches(in: text, range: NSRange(location: 0, length: string.length))
                .map { string.substring(with: $0.range) }
        }
        let numbers = [
            "fr": [
                "zéro", "un", "deux", "quatre", "dix", "onze", "vingt", "soixante", "nonante", "quatre-vingts", "cent",
                "mille", "million", "milliards", "et", "virgule", "heures", "pour", "5", "2026", "premier", "unième", "deuxième"
            ],
            "en": [
                "zero", "one", "two", "seven", "ten", "nineteen", "twenty", "thirty", "hundred", "thousand", "million",
                "and", "point", "percent", "first", "second", "fiftieth", "at", "pm", "May", "5", "2026"
            ]
        ]
        var changed = 0
        for (language, words) in numbers.sorted(by: { $0.key < $1.key }) {
            let choices = words + words + others
            for _ in 0..<2_000 {
                let before = (0..<5).map { _ in pick(choices) + pick(gaps) }.joined()
                let text = before + "Vingt" + (0..<5).map { _ in pick(gaps) + pick(choices) }.joined()
                let start = before.utf8.count
                let outcome = SpokenNumbers.outcome(text, languageCode: language, protecting: [start..<(start + 5)])
                if outcome.text != text { changed += 1 }
                XCTAssertEqual(slice(outcome.text, outcome.protected.first), "Vingt", text)
                XCTAssertEqual(kept(outcome.text), kept(text), text)
            }
        }
        XCTAssertGreaterThan(changed, 1_000)
    }
}
