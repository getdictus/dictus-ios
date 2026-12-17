// DictusCore/Tests/DictusCoreTests/LearnedWordReviewTests.swift
// The order and the doubts of the « Mots appris » screen (#820).
import XCTest
@testable import DictusCore

/// WHY these tests drive a small lexicon written here, plus one test on the shipped
/// French list: the rule is about shapes (one change away, a capital, a short word),
/// which a few words show exactly, while the shipped list is what says the rule's
/// thresholds hold on real data (the measurements in the PR for #820).
final class LearnedWordReviewTests: XCTestCase {

    /// A keyboard language's common words, most common first, and what the other
    /// shipped dictionaries know.
    private let lexicon = LearnedWordReview.Lexicon(
        commonWords: [
            ("marche", 12_581), ("manche", 1_770), ("mèche", 1_148), ("bonjour", 41_413),
            ("pourquoi", 30_000), ("maintenant", 28_000), ("aujourd'hui", 9_000),
            ("code", 3_476), ("ira", 11_233), ("trace", 3_223), ("trône", 1_323)
        ],
        knownWords: ["marche", "manche", "mèche", "bonjour", "pourquoi", "maintenant", "aujourd'hui",
                     "code", "ira", "trace", "trône", "mdr", "notion", "théo"]
    )

    private func review(_ learned: [String: Int], casings: [String: String] = [:]) -> [LearnedWordReview.Entry] {
        LearnedWordReview.entries(learned: learned, casing: { casings[$0] }, lexicon: lexicon)
    }

    // MARK: - Doubtful

    func testAWordOneChangeFromACommonWordIsDoubtfulAndShowsThatWord() {
        let entries = review(["maeche": 1])

        XCTAssertEqual(entries.map(\.word), ["maeche"])
        // marche and manche are both one change away: the more common one is shown.
        XCTAssertEqual(entries.first?.nearWord, "marche")
        XCTAssertEqual(entries.first?.isDoubtful, true)
    }

    func testSwappedNeighbouringLettersCountAsOneChange() {
        XCTAssertEqual(review(["pourquio": 2]).first?.nearWord, "pourquoi")
    }

    func testALongWordMayBeTwoChangesAway() {
        XCTAssertEqual(review(["mainetant": 1]).first?.nearWord, "maintenant")
    }

    func testAnApostropheInTheCommonWordIsNotAChange() {
        XCTAssertEqual(review(["aujourdui": 1]).first?.nearWord, "aujourd'hui")
    }

    func testTheNearestCommonWordIsShownEvenWhenAFartherOneWasMeant() {
        // troce is one change from trace and trône, two from trouve: the nearest wins,
        // then the more common.
        XCTAssertEqual(review(["troce": 1]).first?.nearWord, "trace")
    }

    // MARK: - Not doubtful

    func testAWordFarFromEveryCommonWordIsNotDoubtful() {
        let entries = review(["grokbot": 3, "kubernetes": 2])

        XCTAssertEqual(entries.map(\.nearWord), [nil, nil])
        XCTAssertEqual(entries.map(\.isDoubtful), [false, false])
    }

    func testAWordADictionaryKnowsIsNotDoubtful() {
        // mdr is in a shipped dictionary: the user meant it, whatever it is close to.
        XCTAssertNil(review(["mdr": 4, "notion": 1]).first { $0.nearWord != nil })
    }

    func testAShortWordIsNotDoubtful() {
        // jira is one change from « ira »; four letters have too many neighbours.
        XCTAssertNil(review(["jira": 1]).first?.nearWord)
    }

    func testACapitalPastTheFirstLetterMarksANameThatIsNotDoubtful() {
        // « xcode » is one change from « code », and the user writes it « XCode ».
        let entries = review(["xcode": 2, "ira": 1], casings: ["xcode": "XCode"])

        XCTAssertNil(entries.first { $0.word == "xcode" }?.nearWord)
        XCTAssertEqual(entries.first { $0.word == "xcode" }?.written, "XCode")
    }

    func testAWordInCapitalsIsNotDoubtful() {
        XCTAssertEqual(review(["trace": 1, "troce": 1], casings: ["troce": "TROCE"]).first { $0.word == "troce" }?.nearWord, nil)
    }

    func testACapitalOnTheFirstLetterAloneIsStillChecked() {
        // What a field's first word gets: « Maeche » typed at the start of a reminder is
        // stored with its capital (`LearnedWordCasing`), and it is still a typo.
        let entries = review(["maeche": 1], casings: ["maeche": "Maeche"])

        XCTAssertEqual(entries, [LearnedWordReview.Entry(word: "maeche", written: "Maeche", uses: 1, nearWord: "marche")])
    }

    func testWithoutALexiconNothingIsDoubtful() {
        let entries = LearnedWordReview.entries(learned: ["maeche": 1], casing: { _ in nil }, lexicon: nil)

        XCTAssertEqual(entries.map(\.nearWord), [nil])
    }

    // MARK: - Order

    func testDoubtfulWordsComeFirstThenEveryWordInAlphabeticalOrder() {
        let entries = review(
            ["zorglub": 2, "élodie": 1, "boujour": 1, "maeche": 3, "abricotier": 1, "elodie": 1, "dictus": 5],
            casings: ["élodie": "Élodie"]
        )

        XCTAssertEqual(entries.map(\.word), ["boujour", "maeche", "abricotier", "dictus", "elodie", "élodie", "zorglub"])
    }

    func testTheOrderDoesNotDependOnTheDictionarysHashOrder() {
        let learned = Dictionary(uniqueKeysWithValues: (0..<200).map { ("mot\($0)", $0) })
            .merging(["maeche": 1, "boujour": 1]) { $1 }
        let first = review(learned).map(\.word)

        for _ in 0..<5 {
            XCTAssertEqual(review(Dictionary(uniqueKeysWithValues: learned.shuffled())).map(\.word), first)
        }
    }

    func testAnEmptyDictionaryGivesAnEmptyList() {
        XCTAssertEqual(review([:]), [])
    }

    func testEachEntryKeepsItsUsesAndItsWrittenForm() {
        let entries = review(["wisprflow": 7], casings: ["wisprflow": "WisprFlow"])

        XCTAssertEqual(entries, [LearnedWordReview.Entry(word: "wisprflow", written: "WisprFlow", uses: 7, nearWord: nil)])
    }

    func testFromTheFilesTheSlangTheKeyboardKeepsIsKnown() throws {
        // « chelou » is one change from « chelon » here, and no file lists it.
        let files = LearnedWordReview.Lexicon(
            frequencyFiles: [Data(#"{"chelon": 900, "marche": 800}"#.utf8)],
            activeLanguageFile: Data(#"{"chelon": 900, "marche": 800}"#.utf8)
        )
        let lexicon = try XCTUnwrap(files)

        let entries = LearnedWordReview.entries(learned: ["chelou": 1, "maeche": 1], casing: { _ in nil }, lexicon: lexicon)

        XCTAssertEqual(entries.map(\.nearWord), ["marche", nil])
    }

    func testAFileThatIsNotAWordListGivesNoLexicon() {
        XCTAssertNil(LearnedWordReview.Lexicon(frequencyFiles: [], activeLanguageFile: Data("[]".utf8)))
    }

    // MARK: - The shipped French list

    /// The rule on the real data, with the examples measured for #820. Typos are
    /// flagged with the word they are near, also when stored with a first capital;
    /// ordinary jargon, slang, and names with a capital past the first letter are not.
    /// A name with only its first capital is checked like any word: « Rayan » is flagged
    /// as near « rayon », the cost of catching « Maeche » (4 of 70 common first names).
    func testOnTheShippedFrenchListTyposAreFlaggedAndLegitimateWordsAreNot() throws {
        let lexicon = try Self.shippedLexicon(language: "fr")
        let typos = ["maeche": "marche", "vraimant": "vraiment", "pourquio": "pourquoi",
                     "boujour": "bonjour", "mainetant": "maintenant", "aujourdui": "aujourd'hui", "troce": "trace"]
        let legitimate = ["grokbot", "dictus", "wisprflow", "kubernetes", "chatgpt", "swiftui", "testflight",
                          "parakeet", "whisperkit", "openbot", "pivii", "figma", "cringe", "boloss", "chelou",
                          "daronne", "maëlle", "kylian", "mdr", "stp", "tkt", "askip", "pivi"]
        let names = ["pivi": "Pivi", "xcode": "XCode", "wisprflow": "WisprFlow", "sncf": "SNCF"]
        let casings = names.merging(["maeche": "Maeche", "rayan": "Rayan"]) { name, _ in name }

        var learned: [String: Int] = [:]
        for word in Array(typos.keys) + legitimate + Array(names.keys) + ["rayan"] { learned[word] = 1 }
        let entries = LearnedWordReview.entries(learned: learned, casing: { casings[$0] }, lexicon: lexicon)
        let near = Dictionary(uniqueKeysWithValues: entries.compactMap { entry in entry.nearWord.map { (entry.word, $0) } })

        for (typo, expected) in typos {
            XCTAssertEqual(near[typo], expected, typo)
        }
        for word in legitimate + Array(names.keys) {
            XCTAssertNil(near[word], word)
        }
        XCTAssertEqual(near["rayan"], "rayon")
        XCTAssertEqual(entries.first { $0.word == "maeche" }?.written, "Maeche")
    }

    /// A full dictionary of a thousand words, the store's cap, against the shipped
    /// list. Prints the time; asserts only that it finishes and flags what it should.
    func testAThousandLearnedWordsAgainstTheShippedListIsMeasured() throws {
        let lexicon = try Self.shippedLexicon(language: "fr")
        var learned: [String: Int] = [:]
        for index in 0..<998 { learned["grokword\(index)"] = 1 }
        learned["maeche"] = 1
        learned["boujour"] = 1

        let start = CFAbsoluteTimeGetCurrent()
        let entries = LearnedWordReview.entries(learned: learned, casing: { _ in nil }, lexicon: lexicon)
        print("MEASURE learned-word review: 1000 words in \(CFAbsoluteTimeGetCurrent() - start) s")

        XCTAssertEqual(entries.count, 1000)
        XCTAssertEqual(entries.prefix(2).map(\.word), ["boujour", "maeche"])
    }

    // MARK: - Helpers

    /// The lexicon the app builds: the French list for common words, all four shipped
    /// lists for what is known.
    private static func shippedLexicon(language: String) throws -> LearnedWordReview.Lexicon {
        let resources = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()   // DictusCoreTests/
            .deletingLastPathComponent()   // Tests/
            .deletingLastPathComponent()   // DictusCore/
            .deletingLastPathComponent()   // repo root
            .appendingPathComponent("DictusKeyboard/Resources")
        let files = try ["fr", "en", "es", "de"].map {
            ($0, try Data(contentsOf: resources.appendingPathComponent("\($0)_frequency.json")))
        }
        return try XCTUnwrap(LearnedWordReview.Lexicon(
            frequencyFiles: files.map(\.1),
            activeLanguageFile: try XCTUnwrap(files.first { $0.0 == language }?.1)
        ))
    }
}
