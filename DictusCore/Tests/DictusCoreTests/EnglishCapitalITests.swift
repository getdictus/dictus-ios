// DictusCore/Tests/DictusCoreTests/EnglishCapitalITests.swift
// The English pronoun's capital mid-sentence (#1103): what changes, what never does, and
// its Experiments switch. In a file of its own so the switch adds no line to the shared
// settings tests other open branches edit.
import XCTest
@testable import DictusCore

final class EnglishCapitalITests: XCTestCase {

    private let on = EnglishCapitalI.Conditions(switchOn: true, hostAddsCapitals: true)

    /// What the space bar writes for `typed` in an English sentence, the engine having
    /// proposed `proposal` (nil: it keeps the word).
    private func written(
        _ typed: String, proposal: CorrectionProposal? = nil,
        language: SupportedLanguage = .english, conditions: EnglishCapitalI.Conditions? = nil
    ) -> String {
        let result = EnglishCapitalI.applied(to: proposal, typed: typed, language: language,
                                             conditions: conditions ?? on)
        return result?.autocorrection?.correction ?? typed
    }

    /// The engine's override for `word`, as `spellCheck` proposes it: `im` → `i'm`.
    private func override(_ word: String) -> CorrectionProposal? {
        applyOverride(profile: englishProfile, word: word).map { .autocorrect($0, alternatives: []) }
    }

    // MARK: - What changes

    func testALoneIMidSentenceTakesItsCapital() {
        XCTAssertEqual(written("i"), "I")
    }

    /// The override writes `i'm` (`English.swift`); the rule gives it the pronoun's capital.
    func testImTypedWithoutApostropheBecomesCapitalIm() {
        XCTAssertEqual(override("im")?.autocorrection?.correction, "i'm", "develop's override, unchanged")
        XCTAssertEqual(written("im", proposal: override("im")), "I'm")
        XCTAssertEqual(written("ive", proposal: override("ive")), "I've")
    }

    /// Hex's `pronounCapital`: the four contractions typed with their apostrophe, straight
    /// or curly, keep the apostrophe typed.
    func testContractionsTypedWithTheirApostropheTakeTheCapital() {
        for (typed, expected) in [("i'm", "I'm"), ("i'll", "I'll"), ("i've", "I've"), ("i'd", "I'd"),
                                  ("i\u{2019}m", "I\u{2019}m"), ("i\u{2019}ll", "I\u{2019}ll")] {
            XCTAssertEqual(written(typed), expected, typed)
        }
    }

    /// The engine's alternatives stay as they were: only the written word changes.
    func testTheAlternativesAreKept() {
        let proposal = CorrectionProposal.autocorrect("i'm", alternatives: ["in"])
        XCTAssertEqual(EnglishCapitalI.applied(to: proposal, typed: "im", language: .english, conditions: on),
                       .autocorrect("I'm", alternatives: ["in"]))
    }

    // MARK: - What never changes

    /// `ill` is an English word: whether it is `I'll` is the context rules' call (#1104).
    func testIllIdAndOtherWordsStayAsTheEngineLeftThem() {
        for word in ["ill", "id", "well", "its", "in", "is", "it", "ice", "ii", "a"] {
            XCTAssertEqual(written(word), word, word)
        }
        XCTAssertEqual(written("ilk", proposal: .autocorrect("ill", alternatives: [])), "ill")
    }

    /// At a sentence start the shift typed the capital already; the override's capital is
    /// the typed word's (`applyOverride`). Nothing to add.
    func testASentenceStartIsUnchanged() {
        XCTAssertEqual(written("I"), "I")
        XCTAssertEqual(written("Im", proposal: override("Im")), "I'm")
        XCTAssertEqual(EnglishCapitalI.applied(to: nil, typed: "I", language: .english, conditions: on), nil)
        XCTAssertEqual(EnglishCapitalI.applied(to: override("Im"), typed: "Im", language: .english, conditions: on),
                       override("Im"))
    }

    /// A field that does not capitalise (`UITextAutocapitalizationType.none`) gets no
    /// capital the user did not type, as in Hex: `i` stays `i`, `im` stays develop's `i'm`.
    func testAFieldWithoutAutoCapitalisationGetsNoCapital() {
        let field = EnglishCapitalI.Conditions(switchOn: true, hostAddsCapitals: false)
        XCTAssertEqual(written("i", conditions: field), "i")
        XCTAssertEqual(written("im", proposal: override("im"), conditions: field), "i'm")
        XCTAssertEqual(written("i'm", conditions: field), "i'm")
    }

    /// French `i` is a letter, never a pronoun; so is every language but English. On a
    /// bilingual keyboard the language is the one decided for the word.
    func testOnlyEnglishWritesTheCapital() {
        for language in SupportedLanguage.allCases where language != .english {
            XCTAssertEqual(written("i", language: language), "i", language.rawValue)
            XCTAssertEqual(written("i'm", language: language), "i'm", language.rawValue)
        }
        XCTAssertEqual(EnglishCapitalI.applied(to: nil, typed: "i", language: nil, conditions: on), nil)
    }

    func testTheSwitchOffChangesNothing() {
        for conditions in [EnglishCapitalI.Conditions.off,
                           EnglishCapitalI.Conditions(switchOn: false, hostAddsCapitals: true)] {
            XCTAssertEqual(written("i", conditions: conditions), "i")
            XCTAssertEqual(written("im", proposal: override("im"), conditions: conditions), "i'm")
            XCTAssertEqual(written("i'll", conditions: conditions), "i'll")
            XCTAssertFalse(conditions.allowsCasingChange("I", of: "i"))
        }
    }

    /// A suggestion is never written by the space bar: the rule leaves it to the bar.
    func testASuggestionIsLeftAlone() {
        let suggestion = CorrectionProposal.suggest(["in", "is"])
        XCTAssertEqual(EnglishCapitalI.applied(to: suggestion, typed: "i", language: .english, conditions: on),
                       suggestion)
    }

    /// `AutocorrectRejectionMemory.commit` refuses a casing-only change unless told: the
    /// rule's own capital is let through, nothing else.
    func testOnlyThePronounsCapitalPassesAsACasingChange() {
        XCTAssertTrue(on.allowsCasingChange("I", of: "i"))
        XCTAssertTrue(on.allowsCasingChange("I'm", of: "i'm"))
        XCTAssertFalse(on.allowsCasingChange("Ill", of: "ill"))
        XCTAssertFalse(on.allowsCasingChange("I", of: "I"))
        XCTAssertFalse(on.allowsCasingChange(nil, of: "i"))
    }

    // MARK: - The switch

    private let suiteName = "dictus.tests.englishCapitalI"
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

    private func keyboard() -> KeyboardFeatureSettings { .forKeyboard(store: defaults) }

    /// The string is a contract with every install's stored choice: renaming it resets it.
    func testTheKeyIsTheAgreedString() {
        XCTAssertEqual(SharedKeys.keyboardEnglishCapitalI, "dictus.keyboard.englishCapitalI")
    }

    func testAnUntouchedInstallReadsOffAndWritesNothing() {
        XCTAssertFalse(KeyboardFeatureSettings.Defaults.englishCapitalI)
        AppDistribution.record(.testFlight, in: defaults)
        XCTAssertFalse(keyboard().englishCapitalI)
        XCTAssertFalse(keyboard().isEnglishCapitalIEffective)
        XCTAssertNil(defaults.object(forKey: SharedKeys.keyboardEnglishCapitalI))
    }

    func testATestBuildActsOnTheSwitch() {
        keyboard().englishCapitalI = true
        for distribution in [AppDistribution.debug, .testFlight] {
            AppDistribution.record(distribution, in: defaults)
            XCTAssertTrue(keyboard().isEnglishCapitalIEffective, distribution.rawValue)
        }
    }

    /// Switched on in TestFlight, then the App Store build: the default (off) acts.
    func testTheAppStoreBuildIgnoresTheSwitch() {
        keyboard().englishCapitalI = true
        AppDistribution.record(.appStore, in: defaults)
        XCTAssertTrue(keyboard().englishCapitalI, "the choice is kept")
        XCTAssertFalse(keyboard().isEnglishCapitalIEffective)
    }
}
