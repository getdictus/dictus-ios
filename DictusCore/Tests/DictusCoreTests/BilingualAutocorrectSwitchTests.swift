// DictusCore/Tests/DictusCoreTests/BilingualAutocorrectSwitchTests.swift
// The bilingual check's Experiments switch and partner language, as the keyboard reads them (#1015).
import XCTest
@testable import DictusCore

/// The keyboard builds its bilingual keyboard from `KeyboardFeatureSettings.bilingualPair(for:)`
/// at each appearance (`BilingualAutocorrect.refresh`): a nil pair is the monolingual keyboard,
/// with no second engine and no other language to consult.
final class BilingualAutocorrectSwitchTests: XCTestCase {
    private let suiteName = "dictus.tests.bilingualAutocorrectSwitch"
    private var defaults: UserDefaults!  // swiftlint:disable:this implicitly_unwrapped_optional

    override func setUpWithError() throws {
        try super.setUpWithError()
        defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    private func settings(_ channel: BuildChannel = .testBuild) -> KeyboardFeatureSettings {
        KeyboardFeatureSettings(store: defaults, channel: channel)
    }

    private func neverLearned(_ word: String) -> Bool { false }

    /// On by default since 2.1, on a French keyboard, and on an English one only once the
    /// user types French (#1144): a fresh English keyboard is monolingual.
    func testOnByDefaultFrenchIsBilingualFreshEnglishSpanishAndGermanAreNot() {
        XCTAssertTrue(settings().isBilingualAutocorrectEffective)
        XCTAssertEqual(settings().bilingualPair(for: .french), KeyboardLanguagePair(primary: .french, secondary: .english))
        XCTAssertNil(settings().bilingualPair(for: .english), "#1144: nothing says the user types French")
        defaults.set(["fr": "azerty"], forKey: SharedKeys.keyboardLayoutsByLanguage)
        XCTAssertEqual(settings().bilingualPair(for: .english), KeyboardLanguagePair(primary: .english, secondary: .french))
        XCTAssertNil(settings().bilingualPair(for: .spanish), "no partner engine, no other language")
        XCTAssertNil(settings().bilingualPair(for: .german), "no partner engine, no other language")
    }

    func testSwitchedOffTheOtherLanguageIsNeverConsulted() {
        settings().bilingualAutocorrect = false
        settings().setPartnerLanguage(.english)
        XCTAssertFalse(settings().isBilingualAutocorrectEffective)
        // No pair, so nothing asks English: `its raining` stays as typed, as on the
        // monolingual French keyboard, which has no across-space contraction.
        var consulted = false
        let written = settings().bilingualPair(for: .french).flatMap { pair -> String? in
            consulted = true
            return pair.contractionAcrossSpace(previousWord: "its", word: "raining", isLearned: neverLearned)
        }
        XCTAssertNil(written)
        XCTAssertFalse(consulted)
    }

    /// Since 2.1 a Keyboard page setting: the stored value acts on every build.
    func testTheAppStoreBuildActsOnTheStoredSwitch() {
        settings().bilingualAutocorrect = false
        XCTAssertNil(settings(.appStore).bilingualPair(for: .french))
        settings().bilingualAutocorrect = true
        XCTAssertTrue(settings(.appStore).isBilingualAutocorrectEffective)
        XCTAssertNotNil(settings(.appStore).bilingualPair(for: .french))
        XCTAssertNil(settings(.appStore).bilingualPair(for: .english), "#1144: no sign of French")
        settings().setPartnerLanguage(.french)
        XCTAssertNotNil(settings(.appStore).bilingualPair(for: .english))
        XCTAssertNil(settings(.appStore).bilingualPair(for: .spanish))
    }

    /// Whatever channel the app recorded (or none), the keyboard acts on the switch.
    func testTheKeyboardActsOnTheSwitchWhateverTheRecordedChannel() {
        settings().bilingualAutocorrect = true
        XCTAssertTrue(KeyboardFeatureSettings.forKeyboard(store: defaults).isBilingualAutocorrectEffective,
                      "nothing recorded")
        for distribution in AppDistribution.allCases {
            AppDistribution.record(distribution, in: defaults)
            XCTAssertTrue(KeyboardFeatureSettings.forKeyboard(store: defaults).isBilingualAutocorrectEffective)
        }
    }

    func testOnWithEnglishPartnerItsRainingBecomesItsContraction() throws {
        settings().bilingualAutocorrect = true
        settings().setPartnerLanguage(.english)
        let pair = try XCTUnwrap(settings().bilingualPair(for: .french))
        XCTAssertEqual(pair, KeyboardLanguagePair(primary: .french, secondary: .english))
        // From the PR body: on the bilingual keyboard the space after `raining` writes both.
        XCTAssertEqual(pair.contractionAcrossSpace(previousWord: "its", word: "raining", isLearned: neverLearned),
                       "it's raining")
        XCTAssertEqual(pair.contractionAcrossSpace(previousWord: "Its", word: "a", isLearned: neverLearned), "It's a")
        // The possessive stays, and a learned word is never rewritten (ADR 0004).
        XCTAssertNil(pair.contractionAcrossSpace(previousWord: "its", word: "tail", isLearned: neverLearned))
        XCTAssertNil(pair.contractionAcrossSpace(previousWord: "its", word: "raining", isLearned: { $0 == "its" }))
    }

    func testThePartnerLanguageIsReadFromTheSettings() throws {
        settings().bilingualAutocorrect = true
        // Untouched: French gets English; English gets nothing until French shows (#1144).
        XCTAssertEqual(settings().bilingualPair(for: .french)?.secondary, .english)
        XCTAssertNil(settings().bilingualPair(for: .english))
        // Spanish and German keyboards have no pair at all: bilingual stays off there.
        settings().setPartnerLanguage(.english)
        XCTAssertNil(settings().bilingualPair(for: .spanish))
        XCTAssertNil(settings().bilingualPair(for: .german))
        // A stored partner equal to the keyboard reads as no choice.
        XCTAssertNil(settings().bilingualPair(for: .english))
        settings().setPartnerLanguage(.french)
        XCTAssertEqual(settings().bilingualPair(for: .english)?.secondary, .french)
    }

    /// A Spanish or German partner stored before French and English were the only pair
    /// never reaches the check: it reads as no choice, so French gets English and English
    /// gets French only on a sign of French (#1144).
    func testAStaleSpanishOrGermanPartnerReadsAsNoChoice() {
        settings().bilingualAutocorrect = true
        for stale in [SupportedLanguage.spanish, .german] {
            settings().setPartnerLanguage(stale)
            XCTAssertEqual(settings().bilingualPair(for: .french),
                           KeyboardLanguagePair(primary: .french, secondary: .english), "\(stale)")
            XCTAssertNil(settings().bilingualPair(for: .english), "\(stale)")
            XCTAssertNil(settings().bilingualPair(for: stale), "\(stale): no pair on its own keyboard")
        }
    }
}
