// DictusCore/Tests/DictusCoreTests/KeyboardDefaults21Tests.swift
// The 2.1 defaults (Pierre, 2026-11-29, slang 2026-11-30): ten keyboard features on for everyone, and a
// switch the user turned off stays off.
import XCTest
@testable import DictusCore

/// Each feature reads "absent means default": a key nobody wrote follows the new default
/// (on), a stored value — false or true — always wins. That is what keeps a user's explicit
/// choice across the default change. Every case runs on both channels: since 2.1 none of
/// these features depends on the channel. Seven of them depend on the configuration since
/// 2026-11-30 (always on in Release): `DebugOnlySwitchesTests`.
final class KeyboardDefaults21Tests: XCTestCase {
    private let suiteName = "dictus.tests.keyboardDefaults21"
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

    /// The key of each 2.1 feature and the value the keyboard acts on.
    private let features: [(key: String, effective: (KeyboardFeatureSettings) -> Bool)] = [
        (SharedKeys.keyboardSuggestionCapsules, { $0.isSuggestionCapsulesEffective }),
        (SharedKeys.keyboardSpatialAutocorrect, { $0.isSpatialAutocorrectEffective }),
        (SharedKeys.keyboardElisionLetter, { $0.isElisionLetterEffective }),
        (SharedKeys.keyboardPasteTranscription, { $0.isPasteTranscriptionEffective }),
        (SharedKeys.keyboardSwipeTyping, { $0.isSwipeTypingEffective }),
        (SharedKeys.keyboardAppleDictionary, { $0.isAppleDictionaryEffective }),
        (SharedKeys.keyboardEnglishCapitalI, { $0.isEnglishCapitalIEffective }),
        (SharedKeys.keyboardEnglishContractions, { $0.isEnglishContractionsEffective }),
        (SharedKeys.keyboardBilingualAutocorrect, { $0.isBilingualAutocorrectEffective }),
        (SharedKeys.keyboardFrenchEverydayWords, { $0.isFrenchEverydayWordsEffective })
    ]

    private let channels: [BuildChannel] = [.testBuild, .appStore]

    func testAnAbsentKeyReadsOnAndWritesNothing() {
        for feature in features {
            for channel in channels {
                let settings = KeyboardFeatureSettings(store: defaults, channel: channel)
                XCTAssertTrue(feature.effective(settings), "\(feature.key), \(channel)")
            }
            XCTAssertNil(defaults.object(forKey: feature.key), "reading must not store \(feature.key)")
        }
    }

    /// In a Debug build. In Release seven of these are on whatever is stored
    /// (`DebugOnlySwitchesTests`).
    func testAStoredFalseStaysOff() {
        for feature in features {
            defaults.set(false, forKey: feature.key)
            for channel in channels {
                let settings = KeyboardFeatureSettings(store: defaults, channel: channel, configuration: .debug)
                XCTAssertFalse(feature.effective(settings), "\(feature.key), \(channel)")
            }
        }
    }

    func testAStoredTrueIsOn() {
        for feature in features {
            defaults.set(true, forKey: feature.key)
            for channel in channels {
                let settings = KeyboardFeatureSettings(store: defaults, channel: channel)
                XCTAssertTrue(feature.effective(settings), "\(feature.key), \(channel)")
            }
        }
    }

    /// The keyboard reads the channel the app recorded; with nothing recorded (the app never
    /// opened) the features are on too.
    func testTheKeyboardsViewActsOnTheDefaultsWithNothingRecorded() {
        let keyboard = KeyboardFeatureSettings.forKeyboard(store: defaults)
        for feature in features {
            XCTAssertTrue(feature.effective(keyboard), feature.key)
        }
    }

    /// Bilingual correction types two languages on a French or English keyboard only: a
    /// Spanish or German keyboard stays monolingual, untouched, switched on, or with any
    /// partner stored.
    func testASpanishOrGermanKeyboardIsNeverBilingual() {
        let settings = KeyboardFeatureSettings(store: defaults, channel: .appStore)
        for keyboard in [SupportedLanguage.spanish, .german] {
            XCTAssertNil(settings.bilingualPair(for: keyboard), "untouched, \(keyboard)")
            settings.bilingualAutocorrect = true
            for partner in SupportedLanguage.allCases {
                settings.setPartnerLanguage(partner)
                XCTAssertNil(settings.bilingualPair(for: keyboard), "\(keyboard) with \(partner)")
            }
            defaults.removePersistentDomain(forName: suiteName)
        }
        XCTAssertNotNil(settings.bilingualPair(for: .french))
        XCTAssertNil(settings.bilingualPair(for: .english), "#1144: no sign of French")
    }

    /// The Keyboard page has no partner picker: a Spanish or German partner a tester stored
    /// on the old Experiments page reads as no choice (#1123), so the switch on means French
    /// with English, and English with French once the user types French (#1144).
    func testAStaleSpanishOrGermanPartnerReadsAsNoChoice() {
        let settings = KeyboardFeatureSettings(store: defaults, channel: .appStore)
        for stale in [SupportedLanguage.spanish, .german] {
            settings.setPartnerLanguage(stale)
            XCTAssertEqual(settings.bilingualPair(for: .french), KeyboardLanguagePair(primary: .french, secondary: .english))
            XCTAssertNil(settings.bilingualPair(for: .english))
            defaults.set("fr", forKey: SharedKeys.spokenLanguage)
            XCTAssertEqual(settings.bilingualPair(for: .english), KeyboardLanguagePair(primary: .english, secondary: .french))
            defaults.removeObject(forKey: SharedKeys.spokenLanguage)
        }
    }

    /// Adaptive touch shipped in 2.1 as an opt-in experiment (Pierre, 2026-12-02), and left
    /// the Experiments menu on for everyone on 2026-12-18: on by default on every build.
    /// Since #1203 the Experiments page is in test builds only.
    func testAdaptiveTouchIsOnByDefaultOnEveryBuild() {
        for channel in [BuildChannel.testBuild, .appStore] {
            for configuration in [BuildConfiguration.debug, .release] {
                let untouched = KeyboardFeatureSettings(store: defaults, channel: channel, configuration: configuration)
                XCTAssertTrue(untouched.isAdaptiveTouchEffective, "\(channel) \(configuration)")
            }
            XCTAssertEqual(KeyboardFeatureSettings.isExperimentsPageVisible(on: channel), channel == .testBuild, "\(channel)")
        }
    }
}
