// DictusCore/Tests/DictusCoreTests/DebugOnlySwitchesTests.swift
// Seven keyboard features with a switch in Debug only, always on in Release (Pierre, 2026-11-30).
import XCTest
@testable import DictusCore

/// The seven features whose switch left the Keyboard page after build 52. In Release they
/// act whatever is stored, and the stored value is left as it was; in Debug the switch acts.
/// The general Autocorrect switch still turns every correction off, in both.
final class DebugOnlySwitchesTests: XCTestCase {
    private let suiteName = "dictus.tests.debugOnlySwitches"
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

    /// The key of each of the seven and the value the keyboard acts on.
    private let debugOnly: [(key: String, effective: (KeyboardFeatureSettings) -> Bool)] = [
        (SharedKeys.keyboardSpatialAutocorrect, { $0.isSpatialAutocorrectEffective }),
        (SharedKeys.keyboardElisionLetter, { $0.isElisionLetterEffective }),
        (SharedKeys.keyboardFrenchEverydayWords, { $0.isFrenchEverydayWordsEffective }),
        (SharedKeys.keyboardAppleDictionary, { $0.isAppleDictionaryEffective }),
        (SharedKeys.keyboardEnglishCapitalI, { $0.isEnglishCapitalIEffective }),
        (SharedKeys.keyboardEnglishContractions, { $0.isEnglishContractionsEffective }),
        (SharedKeys.keyboardSuggestionCapsules, { $0.isSuggestionCapsulesEffective })
    ]

    /// The switches that stay on the Keyboard page of every build.
    private let kept: [(key: String, effective: (KeyboardFeatureSettings) -> Bool)] = [
        (SharedKeys.keyboardBilingualAutocorrect, { $0.isBilingualAutocorrectEffective }),
        (SharedKeys.keyboardSwipeTyping, { $0.isSwipeTypingEffective }),
        (SharedKeys.keyboardSwipeTrail, { $0.isSwipeTrailEffective }),
        (SharedKeys.keyboardPasteTranscription, { $0.isPasteTranscriptionEffective })
    ]

    private let channels: [BuildChannel] = [.testBuild, .appStore]

    private func settings(_ configuration: BuildConfiguration, _ channel: BuildChannel = .testBuild) -> KeyboardFeatureSettings {
        KeyboardFeatureSettings(store: defaults, channel: channel, configuration: configuration)
    }

    // MARK: - Release: always on, stored value untouched

    func testReleaseIsOnWithTheKeyAbsentAndStoresNothing() {
        for feature in debugOnly {
            for channel in channels {
                XCTAssertTrue(feature.effective(settings(.release, channel)), "\(feature.key), \(channel)")
                XCTAssertTrue(feature.effective(.forKeyboard(store: defaults, configuration: .release)), feature.key)
            }
            XCTAssertNil(defaults.object(forKey: feature.key), "reading must not store \(feature.key)")
        }
    }

    func testReleaseIsOnWithStoredTrue() {
        for feature in debugOnly {
            defaults.set(true, forKey: feature.key)
            for channel in channels {
                XCTAssertTrue(feature.effective(settings(.release, channel)), "\(feature.key), \(channel)")
            }
            XCTAssertEqual(defaults.object(forKey: feature.key) as? Bool, true, feature.key)
        }
    }

    /// A user who had turned one off has no switch left: the feature acts, and the stored
    /// false is still there afterwards, so Debug (or a switch that comes back) reads it.
    func testReleaseIsOnWithStoredFalseAndKeepsTheStoredFalse() {
        for feature in debugOnly {
            defaults.set(false, forKey: feature.key)
            for channel in channels {
                XCTAssertTrue(feature.effective(settings(.release, channel)), "\(feature.key), \(channel)")
                XCTAssertTrue(feature.effective(.forKeyboard(store: defaults, configuration: .release)), feature.key)
            }
            XCTAssertEqual(defaults.object(forKey: feature.key) as? Bool, false, "\(feature.key) rewritten")
            XCTAssertFalse(feature.effective(settings(.debug)), "\(feature.key): the stored false is lost")
        }
    }

    /// The rule does not even read the store in Release: `stored` is an autoclosure.
    func testReleaseDoesNotEvaluateTheStoredValue() {
        var evaluated = false
        let stored: () -> Bool = { evaluated = true; return false }
        XCTAssertTrue(KeyboardFeatureSettings.alwaysOnInRelease(stored(), in: .release))
        XCTAssertFalse(evaluated)
        XCTAssertFalse(KeyboardFeatureSettings.alwaysOnInRelease(stored(), in: .debug))
        XCTAssertTrue(evaluated)
    }

    // MARK: - Debug: the stored value acts and is editable

    func testDebugFollowsTheStoredValue() {
        for feature in debugOnly {
            for channel in channels {
                XCTAssertTrue(feature.effective(settings(.debug, channel)), "absent, \(feature.key), \(channel)")
            }
            defaults.set(false, forKey: feature.key)
            for channel in channels {
                XCTAssertFalse(feature.effective(settings(.debug, channel)), "false, \(feature.key), \(channel)")
            }
            defaults.set(true, forKey: feature.key)
            for channel in channels {
                XCTAssertTrue(feature.effective(settings(.debug, channel)), "true, \(feature.key), \(channel)")
            }
        }
    }

    /// The property a Debug switch writes is the one the rule reads.
    func testDebugSwitchesWriteWhatTheKeyboardReads() {
        let debug = settings(.debug)
        debug.spatialAutocorrect = false
        debug.elisionLetter = false
        debug.frenchEverydayWords = false
        debug.appleDictionary = false
        debug.englishCapitalI = false
        debug.englishContractions = false
        debug.suggestionCapsules = false
        let keyboard = KeyboardFeatureSettings.forKeyboard(store: defaults, configuration: .debug)
        for feature in debugOnly {
            XCTAssertFalse(feature.effective(keyboard), feature.key)
            XCTAssertTrue(feature.effective(.forKeyboard(store: defaults, configuration: .release)), feature.key)
        }
    }

    func testTheSwitchesAreVisibleInDebugOnly() {
        XCTAssertTrue(settings(.debug).areDebugOnlySwitchesVisible)
        XCTAssertFalse(settings(.release).areDebugOnlySwitchesVisible)
        XCTAssertFalse(settings(.release, .appStore).areDebugOnlySwitchesVisible)
        XCTAssertEqual(BuildConfiguration.current == .debug, BuildChannel.isDebugBuild)
    }

    // MARK: - The switches that stay

    /// Bilingual correction, swipe typing (and its trail) and the paste pill keep their
    /// switch on every build, so a stored false stays off in Release too.
    func testTheKeptSwitchesActAsStoredInRelease() {
        for feature in kept {
            defaults.set(false, forKey: feature.key)
            for channel in channels {
                XCTAssertFalse(feature.effective(settings(.release, channel)), "\(feature.key), \(channel)")
            }
            defaults.removeObject(forKey: feature.key)
            XCTAssertTrue(feature.effective(settings(.release)), "absent, \(feature.key)")
        }
    }

    /// Adaptive touch is unchanged: an experiment, off.
    func testAdaptiveTouchIsUnchanged() throws {
        try XCTSkipIf(KeyboardFeatureSettings.Defaults.adaptiveTouch, "test/2.1-adaptive turns the default on")
        XCTAssertFalse(settings(.release).isAdaptiveTouchEffective)
        XCTAssertFalse(settings(.debug).isAdaptiveTouchEffective)
    }

    /// Adaptive touch depends on the decoder as it acts: in Release a stored spatial off
    /// does not idle it, since the decoder runs anyway (the keyboard's bilingual engine reads
    /// this, and the Experiments page uses the same rule).
    func testAdaptiveTouchFollowsTheEffectiveSpatialDecoder() {
        let release = settings(.release)
        release.adaptiveTouch = true
        release.spatialAutocorrect = false
        XCTAssertTrue(release.isAdaptiveTouchEffective)
        XCTAssertTrue(KeyboardFeatureSettings.isSpatialAutocorrectEffective(stored: false, in: .release))
        XCTAssertFalse(settings(.debug).isAdaptiveTouchEffective, "Debug: spatial stored off idles it")
        XCTAssertFalse(KeyboardFeatureSettings.isSpatialAutocorrectEffective(stored: false, in: .debug))
        XCTAssertEqual(defaults.object(forKey: SharedKeys.keyboardSpatialAutocorrect) as? Bool, false)
    }

    // MARK: - The general Autocorrect switch

    /// Off, a space corrects nothing, the seven included, in Release where they are "always
    /// on" as in Debug, whatever each of them stores.
    func testTheGeneralSwitchOffTurnsEveryCorrectionOff() {
        for stored in [nil, false, true] as [Bool?] {
            for feature in debugOnly {
                if let stored { defaults.set(stored, forKey: feature.key) } else { defaults.removeObject(forKey: feature.key) }
            }
            for configuration in [BuildConfiguration.debug, .release] {
                let keyboard = KeyboardFeatureSettings.forKeyboard(store: defaults, configuration: configuration)
                keyboard.autocorrect = false
                XCTAssertFalse(keyboard.autocorrectRuns(hostAllowsAutocorrect: true), "\(configuration), \(String(describing: stored))")
                XCTAssertFalse(keyboard.autocorrectRuns(hostAllowsAutocorrect: false))
                keyboard.autocorrect = true
                XCTAssertTrue(keyboard.autocorrectRuns(hostAllowsAutocorrect: true))
                XCTAssertFalse(keyboard.autocorrectRuns(hostAllowsAutocorrect: false), "a field that refuses it")
            }
        }
    }

    /// The general switch reads the key the Keyboard page has always written, on when absent.
    func testTheGeneralSwitchIsTheExistingKeyOnByDefault() {
        XCTAssertEqual(SharedKeys.autocorrectEnabled, "dictus.autocorrectEnabled")
        XCTAssertTrue(settings(.release).autocorrect)
        XCTAssertNil(defaults.object(forKey: SharedKeys.autocorrectEnabled))
        defaults.set(false, forKey: SharedKeys.autocorrectEnabled)
        XCTAssertFalse(settings(.release).autocorrect)
        XCTAssertFalse(settings(.release).autocorrectRuns(hostAllowsAutocorrect: true))
    }
}
