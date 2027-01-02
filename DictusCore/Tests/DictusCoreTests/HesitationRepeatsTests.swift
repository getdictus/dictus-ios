// DictusCore/Tests/DictusCoreTests/HesitationRepeatsTests.swift
import XCTest
@testable import DictusCore

/// Hesitation repeats taken out of a dictation (#1378). Every sentence here is synthetic.
final class HesitationRepeatsTests: XCTestCase {

    /// The passes in the app's order: numbers, sounds, repeats.
    private func cleaned(_ engine: String, _ language: String) -> String {
        DictationTranscript(engine: engine, corrected: engine)
            .withSpokenNumbers(languageCode: language).withoutHesitations(languageCode: language).text
    }

    private func assertFrench(_ input: String, _ expected: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(cleaned(input, "fr"), expected, file: file, line: line)
    }

    private func assertEnglish(_ input: String, _ expected: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(cleaned(input, "en"), expected, file: file, line: line)
    }

    private func assertStays(_ texts: [String], _ language: String, file: StaticString = #filePath, line: UInt = #line) {
        for text in texts { XCTAssertEqual(cleaned(text, language), text, file: file, line: line) }
    }

    // MARK: - What goes

    func testTheExamplesOfTheIssue() {
        assertFrench("le le chat", "le chat")
        assertFrench("de la de la maison", "de la maison")
        assertFrench("un petit un petit truc", "un petit truc")
        assertFrench("un petit euh un petit truc", "un petit truc")
        assertFrench("le le le chat", "le chat")
    }

    func testOneWord() {
        assertFrench("Je je pense que que c'est c'est bien.", "Je pense que c'est bien.")
        assertFrench("C’est c'est bon.", "C’est bon.")
        assertFrench("Une para- para- parachutiste.", "Une para- parachutiste.")
        assertEnglish("I I think the the cat is here.", "I think the cat is here.")
        assertEnglish("And and I'm I'm sure it's it's a a dog.", "And I'm sure it's a dog.")
    }

    func testTwoAndThreeWords() {
        assertFrench("Il y a il y a un café.", "Il y a un café.")
        assertFrench("Demain on va on va peindre la porte.", "Demain on va peindre la porte.")
        assertFrench("Je pose le vase sur la sur la table.", "Je pose le vase sur la table.")
        assertFrench("Un gros un gros nuage arrive.", "Un gros nuage arrive.")
        assertFrench("Elle vient de elle vient de repeindre la grange.", "Elle vient de repeindre la grange.")
        assertEnglish("We walked to the to the lake.", "We walked to the lake.")
    }

    /// A repeat inside a repeat: one pass is enough, and a second one changes nothing.
    func testRepeatsInARow() {
        assertFrench("De la de la de la maison.", "De la maison.")
        assertFrench("On va on va on va peindre.", "On va peindre.")
        assertFrench("Dans dans le dans le jardin.", "Dans le jardin.")
        assertEnglish("And and the and the garden.", "And the garden.")
    }

    /// A repeat goes only when its last word leaves the phrase unfinished. These may be
    /// hesitated too, but nothing in the text tells it.
    func testARepeatThatMayBeAWholePhraseStays() {
        assertStays([
            "Elle va peindre peindre la porte.", "Nous partons nous partons demain.", "Tu veux le chat le chat ?",
            "Mon oncle Paul mon oncle Paul jardine.", "Il a dit que il a dit que oui.", "Il est avec avec Paul."
        ], "fr")
        assertStays(["I think I think we can.", "The cat is is here.", "In the end in the end we left."], "en")
    }

    func testASoundBetweenTheTwo() {
        assertFrench("Un petit euh un petit café.", "Un petit café.")
        assertFrench("Le vase est sur euh sur la table.", "Le vase est sur la table.")
        assertFrench("Euh, le le chat.", "Le chat.")
        assertEnglish("It is on the um on the table.", "It is on the table.")
    }

    func testTheFirstCopyKeepsItsCapital() {
        assertFrench("Le le chat dort. Et et le chien ?", "Le chat dort. Et le chien ?")
        assertEnglish("The the cat.", "The cat.")
        // The sentence before ends with a number, a quote or a line break.
        assertFrench("Prends le bus B7. Tu tu descends ici.", "Prends le bus B7. Tu descends ici.")
        assertFrench("Il a dit « oui. » Le le chat.", "Il a dit « oui. » Le chat.")
        assertFrench("Bonjour,\nLe le chat.", "Bonjour,\nLe chat.")
        assertFrench("Il a dit « Le le chat dort ».", "Il a dit « Le chat dort ».")
    }

    func testAMarkFurtherOnStays() {
        assertFrench("Il dort sur sur le lit, je crois.", "Il dort sur le lit, je crois.")
        assertFrench("(Il dort sur sur le lit) ?", "(Il dort sur le lit) ?")
        assertEnglish("He said “go to the the lake”.", "He said “go to the lake”.")
        assertFrench("Il plie sa sa (vieille) chemise.", "Il plie sa (vieille) chemise.")
    }

    // MARK: - What stays

    func testTheExceptionsOfTheIssueStay() {
        assertStays([
            "Nous nous levons.", "Vous vous trompez.", "Très très bien.", "C'est très très très bien.", "Non non, reste.",
            "Oui oui.", "Mais si si.", "Bye bye.", "Ha ha ha.", "Le code 20 20.", "Le format 2020 2020.", "Non. Non, je pars.",
            "Très très très très bien."
        ], "fr")
        assertStays(["Bye bye.", "Ha ha.", "No no no.", "Yes yes.", "Very very good.", "Code 20 20."], "en")
    }

    func testNumbersInWordsStay() {
        for text in ["Vision vingt vingt.", "Deux deux.", "Cent vingt cent vingt.", "Deux fois deux fois.", "Un un deux."] {
            let numbers = SpokenNumbers.converted(text, languageCode: "fr")
            XCTAssertEqual(cleaned(text, "fr"), numbers)
        }
        for text in ["Vision twenty twenty.", "One one.", "Two coffees two coffees."] {
            XCTAssertEqual(cleaned(text, "en"), SpokenNumbers.converted(text, languageCode: "en"))
        }
        // The article is not a number.
        assertFrench("Il achète un un vélo et une une lampe.", "Il achète un vélo et une lampe.")
        assertStays(["Le score est de un un.", "Il a eu un un en dictée.", "La photo est à la une une fois de plus."], "fr")
    }

    /// Words doubled on purpose.
    func testInsistenceStays() {
        assertStays([
            "Fais ça vite vite.", "Un gros gros nuage arrive.", "La soupe est vraiment vraiment salée.", "Il mange beaucoup beaucoup de pommes.",
            "Un petit petit café.", "Doucement doucement.", "Exactement exactement.", "Viens maintenant maintenant.", "Merci merci.", "Merci beaucoup merci beaucoup.", "Je sais je sais.", "Ça va ça va.",
            "Voilà voilà.", "Le train train quotidien."
        ], "fr")
        assertStays([
            "Go go go.", "A big big house.", "It is really really good.", "Absolutely absolutely.", "Thank you thank you.", "Come on come on.", "It was so so.",
            "Knock knock.", "Let's go let's go."
        ], "en")
    }

    /// Two copies that the grammar asks for.
    func testGrammarStays() {
        assertStays([
            "Tout ça ça marche.", "Avec elle elle rit.", "Ceux qui sont sont là.", "Nos voisins veulent faire faire un puits.",
            "Il est venu en en parlant.", "C'est qui qui vient ?", "Il faut que ce soit soit toi soit moi.", "J'aime son son.",
            "Les mémoires de de Gaulle.", "Oh la la.", "Oh la la la.", "Il joue un la la prochaine fois.", "Encore une encore une."
        ], "fr")
        assertStays([
            "He had had enough.", "I know that that is true.", "What it is is a cat.", "I told you you were right.",
            "When I saw it it was gone.", "Give her her book.", "The light was on on Monday.", "Someone to talk to to feel better.",
            "The school I am at at the moment."
        ], "en")
        // The same words hesitated.
        assertFrench("Il part en en Italie.", "Il part en Italie.")
        assertFrench("Un voisin qui qui qui chante.", "Un voisin qui chante.")
        assertFrench("Le toit de de la grange.", "Le toit de la grange.")
        assertFrench("Il ouvre la la la fenêtre.", "Il ouvre la fenêtre.")
    }

    func testNamesStay() {
        assertStays(["J'écoute Duran Duran.", "Je vais à Bora Bora.", "Il chante New York New York.", "Je parle de De Gaulle.",
                     "Je vis à la La Rochelle.", "Il joue dans Dans la maison."], "fr")
        assertStays(["I love Duran Duran.", "Ask when Will will come.", "I like the The Beatles.", "We sing New York New York."], "en")
    }

    func testSpelledLettersStay() {
        assertStays(["Avec deux lettres, t t.", "Tape w w w."], "fr")
        assertStays(["Type b b then c c."], "en")
    }

    /// "more and more and more" insists, « de plus en plus en » is right; "and the and the" hesitates.
    func testAChainStays() {
        assertStays(["Encore et encore et encore.", "Jour après jour après jour.", "Il est de plus en plus en retard.", "Petit à petit à petit."], "fr")
        assertStays(["More and more and more people.", "Step by step by step.", "On and on and on.", "I know I know I should go."], "en")
        assertFrench("Le pain et le et le vin.", "Le pain et le vin.")
        assertEnglish("Bread and the and the wine.", "Bread and the wine.")
    }

    /// « ce que c'est | c'est facile »: the question ends with the first « c'est ».
    func testAQuestionThatEndsWithCestStays() {
        assertStays(["Je sais ce que c'est c'est facile.", "Qu'est-ce que c'est c'est quoi.", "Est-ce que c'est c'est bien cela."], "fr")
        assertFrench("Il reste parce que c'est c'est dimanche.", "Il reste parce que c'est dimanche.")
        assertFrench("Léo jure que c'est c'est salé.", "Léo jure que c'est salé.")
    }

    /// Nothing follows the last copy, so it was not left unfinished.
    func testASoundBeforeAMarkStays() {
        assertStays(["Ta ta ta, pas si vite.", "Le téléphone fait tu tu tu.", "La la la, quelle belle journée.", "Il dort sur sur, je crois."], "fr")
        assertStays(["My my, how tall.", "Oh my my.", "My my how tall you are.", "Well oh my my what a hat."], "en")
        assertFrench("Ta ta ta soupe refroidit.", "Ta soupe refroidit.")
        assertEnglish("I lost my my hat.", "I lost my hat.")
    }

    /// The numbers pass can be off: « vingt et un un ami » must not lose its second « un ».
    func testANumberInWordsKeepsTheArticleAfterIt() {
        for text in ["Le vingt et un un ami arrive.", "Page trente et un un schéma.", "À quarante et une une pause.", "Vingt et un et un font vingt-deux.",
                     "Un et un et un font trois."] {
            XCTAssertEqual(HesitationRepeats.collapsed(text, languageCode: "fr"), text)
        }
        assertFrench("Un vélo et un un casque.", "Un vélo et un casque.")
    }

    /// A pair said whole: "you and I | you and I know".
    func testAPairStays() {
        assertStays(["Just you and I you and I know.", "It is he or she he or she decides."], "en")
        assertStays(["Choisis il ou elle il ou elle convient."], "fr")
    }

    /// A noun or a full verb inside the group: two phrases meet, « main dans la main | dans la rue ».
    func testAGroupAroundANounStays() {
        assertStays([
            "Ils marchent main dans la main dans la rue.", "Ils marchent la main dans la main dans la rue.",
            "Ils se parlent les yeux dans les yeux dans le noir.", "Un café et un café et un thé.",
            "Il y a du sable et du sable et de la mer.", "Elle va de ville en ville en train."
        ], "fr")
        assertStays(["They stood back to the back to the wall.", "I came and I came and I won."], "en")
    }

    /// A condition and its answer in the same words.
    func testAConditionStays() {
        assertStays(["Si ça marche ça marche.", "Quand c'est fini c'est fini."], "fr")
        assertStays(["If you know you know.", "When it is over it is over.", "If I can I can help."], "en")
        assertStays(["Là où il est il est bien.", "Tout ce que j'ai j'ai dû le payer.", "Tu peux tu peux pas."], "fr")
    }

    // MARK: - Three copies and more

    /// Four or five copies follow the same rule as two: what stays, stays whole.
    func testALongRunOfOneWord() {
        for count in 2...5 {
            func run(_ word: String) -> String { Array(repeating: word, count: count).joined(separator: " ") }
            assertStays([
                "On chante \(run("la")) pour rire.", "On chante \(run("la")).", "On chante \(run("la"))", "Oh \(run("la")) quelle chaleur.",
                "Ce gâteau est \(run("très")) sucré.", "Il est tard, \(run("très")).", "Il cherche \(run("le"))."
            ], "fr")
            assertStays([
                "\(run("My")).", "Oh \(run("my")).", "Oh \(run("my")) what a hat.", "My \(run("my")) how tall you are.",
                "This cake is \(run("very")) sweet.", "He wants \(run("the"))."
            ], "en")
            assertFrench("\(run("le")) chat", "le chat")
            assertFrench("Il ouvre \(run("la")) fenêtre.", "Il ouvre la fenêtre.")
            assertEnglish("I lost \(run("my")) hat.", "I lost my hat.")
        }
    }

    /// Groups said three times or more, before a word and at the end.
    func testALongRunOfAGroup() {
        for count in 3...5 {
            func run(_ group: String) -> String { Array(repeating: group, count: count).joined(separator: " ") }
            assertStays([
                "\(run("de la")).", "\(run("de la"))", "Il répète \(run("de la")), puis il part.", "Il répète \(run("de la"))\nPuis il part.",
                "Il répète \(run("je viens de")).", "Il répète \(run("je viens de"))",
                "Franchement \(run("tu peux")) pas.", "Là où \(run("il est")) bien.", "Il compte \(run("et un")) gâteau."
            ], "fr")
            assertStays([
                "He repeats \(run("of the")).", "He repeats \(run("of the"))", "He repeats \(run("is in the")).", "He repeats \(run("is in the"))"
            ], "en")
            assertFrench("Le toit \(run("de la")) maison.", "Le toit de la maison.")
            assertFrench("Là \(run("je viens de")) peindre.", "Là je viens de peindre.")
            assertEnglish("The roof \(run("of the")) barn.", "The roof of the barn.")
            assertEnglish("The key \(run("is in the")) drawer.", "The key is in the drawer.")
        }
    }

    /// A word cut short needs a word after it too.
    func testAWordCutShortAtTheEndStays() {
        assertStays(["para- para-", "Une para- para-.", "Une para- para- para-", "Une para- para-, je crois."], "fr")
        assertStays(["An um- um-"], "en")
        assertFrench("Une para- para- para- parachutiste.", "Une para- parachutiste.")
        assertEnglish("An umb- umb- umbrella.", "An umb- umbrella.")
    }

    // MARK: - What it never crosses

    func testNoMarkIsCrossed() {
        assertStays([
            "Je veux le. Le chat dort.", "Tu veux le ? Le chat dort.", "Prends le ! Le chat dort.", "Il faut le : le chat.",
            "Prends le ; le chat dort.", "Il faut le… le chat.", "Il faut le... le chat.", "Prends le\nle chat.", "Prends le\n\nle chat.",
            "- le\n- le", "Il dit « le » le soir.", "Il dit le « le ».", "Il dort (sur) sur le lit.", "Il dort sur (sur le lit).",
            "Le mot « le le » est doublé.", "Le mot \"le le\" est doublé.", "Le — le chat.", "Le / le chat.", "Le @le chat."
        ], "fr")
        assertStays(["He said “the” the first time.", "He typed “the the” twice.", "Use the (the cat)."], "en")
    }

    /// On the bench a comma between the two meant insistence six times out of seven.
    func testACommaStays() {
        assertStays(["Vite, vite, on part.", "Ça, ça marche.", "Beaucoup, beaucoup de pommes.", "Le, le chat."], "fr")
        assertStays(["Well, the, the cat."], "en")
    }

    func testATextWithoutRepeatsIsUnchanged() {
        assertStays(["  Bonjour ,  le chat ,\n- un  ", "", " ", "😀 😀", "Le lé.", "Le les."], "fr")
    }

    /// "die die" is right in German: « Frauen, die die Arbeit machen ».
    func testAnotherLanguageIsUnchanged() {
        for (text, language) in [("Frauen die die Arbeit machen.", "de"), ("El el gato.", "es"), ("O o gato.", "pt"), ("De de kat.", "nl")] {
            XCTAssertEqual(cleaned(text, language), text)
        }
        XCTAssertEqual(HesitationRepeats.collapsed("le le chat", languageCode: nil), "le le chat")
        XCTAssertEqual(HesitationRepeats.collapsed("le le chat", languageCode: "fr-FR"), "le chat")
    }

    // MARK: - The transcript

    func testTheTranscriptKeepsTheEngineText() {
        let engine = "Le le café coûte euh vingt-trois euros."
        let transcript = DictationTranscript(engine: engine, corrected: engine)
            .withSpokenNumbers(languageCode: "fr").withoutHesitations(languageCode: "fr")
        XCTAssertEqual(transcript.text, "Le café coûte 23 euros.")
        XCTAssertEqual(transcript.engineRaw, engine)
        XCTAssertNil(DictationTranscript(engine: "Oui oui", corrected: "Oui oui").withoutHesitations(languageCode: "fr").engineRaw)
    }

    /// The user's own spelling stays, wherever the sounds and the numbers before it moved the text.
    func testAVocabularyWordIsKept() throws {
        for (term, variant, engine, expected) in [
            ("Called last", "cold last", "Euh, le le cold last last est euh là.", "Le Called last last est là."),
            ("tac tac", "tactac", "Euh, vingt-trois fois le le tactac, euh, dans dans le noir.", "23 fois le tac tac, dans le noir."),
            ("le le", "lele", "Hum, le lele et le le chat.", "Le le le et le chat."),
            ("dictus", "dictusse", "Euh dictusse dictusse euh dictusse.", "dictus dictus dictus."),
            ("été", "ete", "Euh, elle elle vient en en ete été.", "Elle elle vient en été été.")
        ] {
            let entry = try XCTUnwrap(VocabularyEntry(term: term, variants: [variant]))
            let transcript = DictationTranscript(engine: engine, vocabulary: VocabularyReplacer.outcome(engine, entries: [entry]))
                .withSpokenNumbers(languageCode: "fr").withoutHesitations(languageCode: "fr")
            XCTAssertEqual(transcript.text, expected)
            XCTAssertEqual(transcript.engineRaw, engine)
        }
    }

    // MARK: - Generated texts

    /// On 20,000 generated texts: no word is added, what goes is a copy of the one to three words
    /// just before it with only spaces between them, every symbol and line break stays, and a
    /// second pass changes nothing.
    func testOnlyImmediateRepeatsDisappear() {
        var state: UInt64 = 1378
        func pick(_ choices: [String]) -> String {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return choices[Int((state >> 33) % UInt64(choices.count))]
        }
        let gaps = Array(repeating: " ", count: 24) + [", ", ". ", "? ", " : ", "… ", "\n", " « ", " » ", " (", ") ", "-", " 😀 "]
        var changed = 0
        for (language, words) in [
            ("fr", ["le", "Le", "la", "de", "un", "chat", "et", "très", "nous", "Paris", "deux", "20", "c'est", "en", "qui"]),
            ("en", ["the", "The", "a", "I", "of", "cat", "and", "very", "that", "Paris", "two", "20", "it's", "in", "we"])
        ] {
            for _ in 0..<10_000 {
                let text = (0..<10).map { _ in pick(words) + pick(gaps) }.joined()
                let output = HesitationRepeats.collapsed(text, languageCode: language)
                changed += output == text ? 0 : 1
                XCTAssertTrue(isReached(tokens(output), from: tokens(text)), "\(text) → \(output)")
                XCTAssertEqual(HesitationRepeats.collapsed(output, languageCode: language), output, text)
            }
        }
        XCTAssertGreaterThan(changed, 1_500)
    }

    /// Words, and every other character that is not a space as a token of its own.
    private func tokens(_ text: String) -> [String] {
        var tokens: [String] = []
        var continuesWord = false
        for character in text {
            let isWord = character.isLetter || character.isNumber || character == "'" || (character == "-" && continuesWord)
            if isWord, continuesWord {
                tokens[tokens.count - 1].append(character.lowercased())
            } else if isWord || character.isNewline || !character.isWhitespace {
                tokens.append(character.lowercased())
            }
            continuesWord = isWord
        }
        return tokens
    }

    /// Whether `input` becomes `output` by only dropping, one at a time, a copy of the one to
    /// three words just before it.
    private func isReached(_ output: [String], from input: [String]) -> Bool {
        var seen: Set<[String]> = [input]
        var waiting = [input]
        while let text = waiting.popLast() {
            if text == output { return true }
            for size in 1...3 where text.count >= 2 * size {
                for start in 0...(text.count - 2 * size) {
                    let copy = text[start..<start + size]
                    guard copy.elementsEqual(text[start + size..<start + 2 * size]), copy.allSatisfy({ $0.first?.isLetter == true })
                    else { continue }
                    let shorter = Array(text[..<start] + text[(start + size)...])
                    if seen.insert(shorter).inserted { waiting.append(shorter) }
                }
            }
        }
        return false
    }
}
