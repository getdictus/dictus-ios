// DictusCore/Tests/DictusCoreTests/FrenchEverydayWordsTests.swift
// Everyday French words (#1078): the slang kept, the cost threshold, and the switch.
//
// The candidates are the trie's, as the DEBUG journal of the #954 bench printed them on
// develop (`run.sh --journal`, `TJ WHY … TRIE-CANDIDATES`): `kiffe` typed on its key centres
// gave `livre` at cost 1.26, which develop wrote.

import XCTest
@testable import DictusCore

final class FrenchEverydayWordsTests: XCTestCase {

    // MARK: - Slang kept

    /// Every form the issue names, typed as is, capitalised, or after an elision.
    func testKiffAndItsFormsAreKeptInFrench() {
        for word in ["kiffe", "kiffes", "kiffent", "kiffé", "kiffée", "kiffer", "kiffais", "kiffait", "kiffez"] {
            XCTAssertTrue(FrenchEverydayWords.keeps(word, language: .french, switchOn: true), word)
        }
        XCTAssertTrue(FrenchEverydayWords.keeps("Kiffe", language: .french, switchOn: true))
        XCTAssertTrue(FrenchEverydayWords.keeps("j'kiffe", language: .french, switchOn: true))
    }

    func testTheOtherSlangOfTheIssueIsKept() {
        for word in ["chelou", "relou", "wesh", "galérer", "teuf", "fringues"] {
            XCTAssertTrue(FrenchEverydayWords.keeps(word, language: .french, switchOn: true), word)
        }
    }

    /// The list holds only what `fr_frequency.json` lacks: `mec`, `pote`, `bosser`,
    /// `boulot`, `ouf`, `flemme`, `meuf` are already French words for the trie.
    func testWordsTheFrenchListHoldsAreNotRepeated() {
        for word in ["mec", "pote", "bosser", "boulot", "ouf", "flemme", "meuf", "nana", "taf", "galère"] {
            XCTAssertFalse(FrenchEverydayWords.slang.contains(word), word)
        }
    }

    func testNothingIsKeptWithTheSwitchOffOrOutsideFrench() {
        XCTAssertFalse(FrenchEverydayWords.keeps("kiffe", language: .french, switchOn: false))
        for language in [SupportedLanguage.english, .spanish, .german] {
            XCTAssertFalse(FrenchEverydayWords.keeps("kiffe", language: language, switchOn: true), "\(language)")
        }
        XCTAssertFalse(FrenchEverydayWords.keeps("kiffe", language: nil, switchOn: true))
    }

    func testATypoOfASlangWordIsNotKept() {
        XCTAssertFalse(FrenchEverydayWords.keeps("kiffw", language: .french, switchOn: true))
        XCTAssertFalse(FrenchEverydayWords.keeps("kif", language: .french, switchOn: true),
                       "`kif` is in the French list already")
    }

    // MARK: - Bilingual check

    /// Slang + bilingual on: the words the bilingual check rewrote into English on #1122's
    /// bench (`kiffez` → `coffee`, `relou` → `reply`, `Wesh` → `West`) are French and kept, in
    /// both orders of the pair, and vote French as much as one word may.
    func testSlangIsFrenchForTheBilingualCheck() {
        for word in ["kiffez", "relou", "Wesh"] {
            XCTAssertTrue(FrenchEverydayWords.keepsInPair(word, primary: .french, secondary: .english, switchOn: true), word)
            XCTAssertTrue(FrenchEverydayWords.keepsInPair(word, primary: .english, secondary: .french, switchOn: true), word)
            XCTAssertEqual(FrenchEverydayWords.bilingualVote(for: word, primary: .french, secondary: .english,
                                                             switchOn: true), WordLanguageVote.clip, word)
            XCTAssertEqual(FrenchEverydayWords.bilingualVote(for: word, primary: .english, secondary: .french,
                                                             switchOn: true), -WordLanguageVote.clip, word)
        }
    }

    /// Switch off: the bilingual check votes and decides as develop.
    func testTheBilingualCheckIsDevelopsWithTheSwitchOff() {
        for word in ["kiffez", "relou", "Wesh"] {
            XCTAssertFalse(FrenchEverydayWords.keepsInPair(word, primary: .french, secondary: .english, switchOn: false))
            XCTAssertNil(FrenchEverydayWords.bilingualVote(for: word, primary: .french, secondary: .english, switchOn: false))
        }
    }

    /// Only slang, and only in a pair with French: an English word keeps its vote.
    func testOtherWordsAndPairsVoteAsBefore() {
        XCTAssertNil(FrenchEverydayWords.bilingualVote(for: "coffee", primary: .french, secondary: .english, switchOn: true))
        XCTAssertFalse(FrenchEverydayWords.keepsInPair("kiffez", primary: .english, secondary: .spanish, switchOn: true))
    }

    // MARK: - Cost threshold

    /// `kiffe` on develop (cost 1.26): the decision replaces it with `livre`.
    private let kiffeCandidates = [
        CorrectionCandidate(word: "livre", cost: 1.26, frequency: 50_000)
    ]

    func testKiffeIsNoLongerReplacedByLivreButLivreIsOffered() {
        let develop = CorrectionRanking.decide(kiffeCandidates)
        XCTAssertEqual(develop.replacement, "livre", "what develop writes")

        let decision = FrenchEverydayWords.applied(
            to: develop, candidates: kiffeCandidates, word: "kiffe", language: .french, switchOn: true
        )
        XCTAssertNil(decision.replacement)
        XCTAssertEqual(decision.proposal, .suggest(["livre"]))
    }

    func testTheSwitchOffKeepsDevelopsDecision() {
        let develop = CorrectionRanking.decide(kiffeCandidates)
        let decision = FrenchEverydayWords.applied(
            to: develop, candidates: kiffeCandidates, word: "kiffe", language: .french, switchOn: false
        )
        XCTAssertEqual(decision, develop)
    }

    func testOtherLanguagesKeepTheirDecision() {
        let develop = CorrectionRanking.decide(kiffeCandidates)
        for language in [SupportedLanguage.english, .spanish, .german] {
            let decision = FrenchEverydayWords.applied(
                to: develop, candidates: kiffeCandidates, word: "kiffe", language: language, switchOn: true
            )
            XCTAssertEqual(decision, develop, "\(language)")
        }
    }

    /// The fixes of the bench's French runs, at their journal costs: a neighbouring key
    /// (`tzble` → `table`, 0.40), a missing accent and a key (`modeke` → `modèle`, 0.55), a
    /// swap (`feja` → `déjà`, 0.70). A letter too many or too few costs 1.00, still allowed.
    func testCheapCorrectionsOfLongWordsStillApply() {
        for cost in [0.40, 0.55, 0.70, 1.00, 1.19] {
            XCTAssertTrue(FrenchEverydayWords.allowsReplacement(of: "tzble", cost: cost, language: .french, switchOn: true),
                          "\(cost)")
        }
        XCTAssertFalse(FrenchEverydayWords.allowsReplacement(of: "tzble", cost: 1.2, language: .french, switchOn: true))
    }

    /// Below five letters the trie decides as before, however dear: `ul` → `il`, `lidi` → `midi`.
    func testShortWordsAreLeftToTheTrie() {
        XCTAssertTrue(FrenchEverydayWords.allowsReplacement(of: "kiff", cost: 1.6, language: .french, switchOn: true))
        XCTAssertFalse(FrenchEverydayWords.allowsReplacement(of: "kiffe", cost: 1.6, language: .french, switchOn: true))
    }

    // MARK: - The switch

    private let suiteName = "FrenchEverydayWordsTests"
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: suiteName)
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

    /// On by default since 2.1 (Pierre, 2026-11-30), on every build.
    func testTheSwitchIsOnByDefaultAndStoresNothing() {
        XCTAssertEqual(SharedKeys.keyboardFrenchEverydayWords, "dictus.keyboard.frenchEverydayWords")
        XCTAssertTrue(KeyboardFeatureSettings.Defaults.frenchEverydayWords)
        XCTAssertTrue(settings(.testBuild).isFrenchEverydayWordsEffective)
        XCTAssertTrue(settings(.appStore).isFrenchEverydayWordsEffective)
        XCTAssertNil(defaults.object(forKey: SharedKeys.keyboardFrenchEverydayWords))
        XCTAssertFalse(AppleDictionaryWords.Conditions.off.frenchEverydayWords)
    }

    /// In a Debug build the switch acts whatever the channel, the App Store one included.
    func testTheStoredSwitchActsOnEveryBuild() {
        settings(.testBuild).frenchEverydayWords = false
        XCTAssertFalse(settings(.testBuild).isFrenchEverydayWordsEffective)
        XCTAssertFalse(settings(.appStore).isFrenchEverydayWordsEffective)
        settings(.testBuild).frenchEverydayWords = true
        XCTAssertTrue(settings(.appStore).isFrenchEverydayWordsEffective)
    }
}
