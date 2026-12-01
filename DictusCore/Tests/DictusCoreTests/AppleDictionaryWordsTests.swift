// DictusCore/Tests/DictusCoreTests/AppleDictionaryWordsTests.swift
// Apple's dictionary in English (#1102): the rule and its Experiments switch.
//
// The checker is a fixed table, not `UITextChecker`: its answers can differ between a
// simulator runtime, a device and an iOS version, and DictusCore's tests run on the Mac,
// where UIKit is absent. The table holds what `UITextChecker` (en_US, iOS 26.5 simulator)
// answered on the #1101 run (`docs/research/1101-english-autocorrect/out/textchecker.md`,
// and the capitalised forms the bench's replay wrote), so each test reads as what the
// keyboard does with those answers. What the real checker
// answers in the keyboard is measured by the #954 bench (`run.sh --apple-dictionary`).

import XCTest
@testable import DictusCore

/// `UITextChecker`'s answers on the #1101 run, and every word it was asked.
private final class TableChecker: SystemSpellChecking {
    let words: Set<String>
    private(set) var asked: [String] = []

    init(words: Set<String>) {
        self.words = words
    }

    func isWord(_ word: String) -> Bool {
        asked.append(word)
        return words.contains(word)
    }
}

final class AppleDictionaryWordsTests: XCTestCase {

    /// `out/textchecker.md`, the words these tests use.
    /// Lowercase `venmo`, `hulu`, `jaxon`, `iphone`, `teh`, `ngl` are misspelled for it;
    /// `iPhone` is a word, `Iphone` is not.
    private let checker = TableChecker(
        words: ["coworker", "texted", "idk", "tbh", "instagram", "chipotle", "hime",
                "Venmo", "Hulu", "Jaxon", "Coworker", "iPhone"]
    )

    private let on = AppleDictionaryWords.Conditions(switchOn: true, hostAddsCapitals: true)

    private func verdict(
        _ word: String,
        language: SupportedLanguage? = .english,
        conditions: AppleDictionaryWords.Conditions? = nil
    ) -> AppleDictionaryWords.Verdict? {
        AppleDictionaryWords.verdict(for: word, language: language, conditions: conditions ?? on, checker: checker)
    }

    // MARK: - Kept as typed

    /// Three of the #1101 run's broken words: develop wrote `coworkers`, `tested`, `idl`.
    func testWordsAppleKnowsAreKeptAsTyped() {
        XCTAssertEqual(verdict("coworker"), .keep)
        XCTAssertEqual(verdict("texted"), .keep)
        XCTAssertEqual(verdict("idk"), .keep)
    }

    /// `ngl` is "misspelled" for `UITextChecker`; Hex's shorthand keeps it, without asking.
    func testHexShorthandIsKeptWithoutAskingTheChecker() {
        XCTAssertEqual(verdict("ngl"), .keep)
        XCTAssertEqual(verdict("brb"), .keep)
        XCTAssertEqual(verdict("NGL"), .keep, "the shorthand is matched lowercased")
        XCTAssertFalse(checker.asked.contains("ngl"))
    }

    func testTheShorthandIsHexsList() {
        XCTAssertEqual(AppleDictionaryWords.shorthand.count, 65)
        for word in ["tbh", "idk", "ngl", "brb", "lol", "omg", "gonna", "wanna"] {
            XCTAssertTrue(AppleDictionaryWords.shorthand.contains(word), word)
        }
    }

    /// A sentence-start capital the user typed is kept: `Coworker` is a word as typed.
    func testATypedCapitalIsKept() {
        XCTAssertEqual(verdict("Coworker"), .keep)
        XCTAssertEqual(verdict("Venmo"), .keep)
    }

    // MARK: - Apple's capital

    /// Three more of the #1101 run's broken words: develop wrote `venom`, `july`, `jax on`.
    func testANameAppleKnowsOnlyCapitalisedTakesItsCapital() {
        XCTAssertEqual(verdict("venmo"), .spelling("Venmo"))
        XCTAssertEqual(verdict("hulu"), .spelling("Hulu"))
        XCTAssertEqual(verdict("jaxon"), .spelling("Jaxon"))
    }

    /// Only the first letter is tried, as Hex's `properNoun`: `iPhone`'s inner capital is
    /// the curated names' (`CuratedNames`), which already write `iphone` as `iPhone`. The
    /// guesses that would find it cost 1.2 ms a call (`SystemSpellChecking`).
    func testAnInnerCapitalIsLeftToTheCuratedNames() {
        XCTAssertNil(verdict("iphone"))
        XCTAssertEqual(checker.asked, ["iphone", "Iphone"])
    }

    func testTheVerdictWritesTheTypedWordOrTheSpelling() {
        XCTAssertEqual(AppleDictionaryWords.Verdict.keep.written(for: "texted"), "texted")
        XCTAssertEqual(AppleDictionaryWords.Verdict.spelling("Venmo").written(for: "venmo"), "Venmo")
    }

    // MARK: - Left to the trie

    /// A real typo: Apple's guesses hold no case change of it, so the trie still fixes it.
    func testARealTypoIsLeftToTheTrie() {
        XCTAssertNil(verdict("teh"))
    }

    /// A word Apple knows in no case. (The bench's simulator does know `Priya`; the table
    /// here does not, which is what a dictionary without the name would answer.)
    func testAWordAppleDoesNotKnowIsLeftToTheTrie() {
        XCTAssertNil(verdict("priya"))
    }

    /// The issue's known risk, measured on the #1101 run: `hime` (meant `home`) is a word
    /// for `UITextChecker`, so it is kept where develop fixed it. The bench counts it.
    func testHimeIsKeptTheKnownRisk() {
        XCTAssertEqual(verdict("hime"), .keep)
    }

    // MARK: - Where the rule does not act

    func testFrenchSpanishAndGermanAreUntouched() {
        for language in [SupportedLanguage.french, .spanish, .german] {
            XCTAssertNil(verdict("coworker", language: language), language.rawValue)
            XCTAssertNil(verdict("venmo", language: language), language.rawValue)
            XCTAssertNil(verdict("idk", language: language), language.rawValue)
        }
        XCTAssertNil(verdict("venmo", language: nil))
        XCTAssertTrue(checker.asked.isEmpty, "another language never asks the checker")
    }

    func testSwitchOffChangesNothing() {
        let off = AppleDictionaryWords.Conditions(switchOn: false, hostAddsCapitals: true)
        for word in ["coworker", "texted", "idk", "ngl", "venmo", "iphone", "hime", "teh"] {
            XCTAssertNil(verdict(word, conditions: off), word)
        }
        XCTAssertNil(verdict("venmo", conditions: .off))
        XCTAssertTrue(checker.asked.isEmpty, "the switch off never asks the checker")
    }

    /// A field whose `autocapitalizationType` is `.none` gets no capital the user did not
    /// type; the word is still Apple's, so it is kept rather than left to the trie.
    func testAutoCapitalisationOffAddsNoCapital() {
        let noCapitals = AppleDictionaryWords.Conditions(switchOn: true, hostAddsCapitals: false)
        XCTAssertEqual(verdict("venmo", conditions: noCapitals), .keep)
        XCTAssertEqual(verdict("hulu", conditions: noCapitals), .keep)
        XCTAssertEqual(verdict("texted", conditions: noCapitals), .keep)
        XCTAssertNil(verdict("teh", conditions: noCapitals))
    }

    /// Only a word typed all lowercase takes a capital: one typed with a capital is the
    /// user's spelling, kept when Apple knows it and otherwise left to the trie.
    func testAWordTypedWithACapitalIsNeverRecased() {
        XCTAssertNil(verdict("Iphone"))
        XCTAssertNil(verdict("vENMO"))
    }

    func testOnlyWordsOfTwoLettersOrMoreAreAsked() {
        for word in ["", "u", "i'm", "co-worker", "b2b", "café"] {
            XCTAssertNil(verdict(word), word)
        }
        XCTAssertTrue(checker.asked.isEmpty)
    }

}

/// The Experiments switch "Apple's dictionary in English".
final class AppleDictionarySettingTests: XCTestCase {
    private let suiteName = "dictus.tests.appleDictionary"
    private var defaults = UserDefaults.standard

    override func setUpWithError() throws {
        try super.setUpWithError()
        defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    /// Debug configuration: the only one where this switch acts since 2026-11-30
    /// (`alwaysOnInRelease`); Release is covered by `DebugOnlySwitchesTests`.
    private func settings(_ channel: BuildChannel) -> KeyboardFeatureSettings {
        KeyboardFeatureSettings(store: defaults, channel: channel, configuration: .debug)
    }

    func testTheSwitchIsOnByDefaultAndStoresNothing() {
        XCTAssertEqual(SharedKeys.keyboardAppleDictionary, "dictus.keyboard.appleDictionary")
        XCTAssertTrue(KeyboardFeatureSettings.Defaults.appleDictionary)
        XCTAssertTrue(settings(.testBuild).isAppleDictionaryEffective)
        XCTAssertTrue(settings(.appStore).isAppleDictionaryEffective)
        XCTAssertNil(defaults.object(forKey: SharedKeys.keyboardAppleDictionary))
        XCTAssertFalse(AppleDictionaryWords.Conditions.off.switchOn)
    }

    func testOnATestBuildTheSwitchActs() {
        settings(.testBuild).appleDictionary = true
        XCTAssertTrue(settings(.testBuild).isAppleDictionaryEffective)
    }

    /// Since 2.1 a Keyboard page setting: the stored value acts on every build.
    func testTheAppStoreBuildActsOnTheStoredSwitch() {
        settings(.testBuild).appleDictionary = false
        XCTAssertFalse(settings(.appStore).isAppleDictionaryEffective)
        settings(.testBuild).appleDictionary = true
        XCTAssertTrue(settings(.appStore).isAppleDictionaryEffective)
    }
}
