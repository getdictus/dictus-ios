// DictusCore/Tests/DictusCoreTests/SettingsFrenchCopyTests.swift
// The Settings strings that reached a French iPhone in English (#792), pinned in
// the app's catalogue and at their call site.

import XCTest

/// #792 found two defects behind the same symptom, English on a French Settings
/// screen. The polish footer was built as a `String`, which `Text` shows verbatim
/// whatever the catalogue says; and a handful of keys sat in the catalogue with no
/// French value at all. DictusApp has no test bundle and a catalogue is data, so this
/// reads the repo, the way `SmartModeLanguageCopyTests` does for #490.
final class SettingsFrenchCopyTests: XCTestCase {

    private static let catalogue = "DictusApp/Localizable.xcstrings"
    private static let settingsSource = "DictusApp/Views/SettingsView.swift"

    /// Every Settings string #792 found without a French value. The polish footer's
    /// sentences, one per `PolishAvailabilityState` that has a message plus the iPad
    /// variant of `deviceNotEligible` (#1058), are all here: the simulator shows only
    /// one of them, so the catalogue is the only place the others can be checked.
    private static let keys = [
        // #984: the device noun (iPhone or iPad) is a placeholder.
        "Apple Intelligence is required for polish. Enable it in %@ Settings → Apple Intelligence & Siri. Apple requires Siri and your %@ to use the same language — if Siri is in English and your %@ is in French (or vice versa), Apple Intelligence stays off.",
        "The Apple Intelligence model is downloading on your device. Try again in a few minutes.",
        "Apple Intelligence isn't supported on this device. Polish requires an iPhone 15 Pro / 15 Pro Max or newer.",
        // #1058: an iPad names its own chips.
        "Apple Intelligence isn't supported on this device. Polish requires an iPad with an M1 chip or later, or an iPad mini with an A17 Pro chip or later.",
        "Polish requires iOS 26 or later.",
        "Polish isn't available in this build of Dictus.",
        "Apple Intelligence is unavailable (%@).",
        "Open %@ Settings",
        "Reset learned words",
        "Reset learned words?",
        "Forget %lld learned words",
        "Words the keyboard learned from your typing will be forgotten and autocorrect will apply to them again.",
        // #933, #1448: « Effacer l'historique » deletes audio and voice notes too, and its
        // confirmation says so.
        "Every transcription, voice note and recording of a failed dictation saved on this device will be deleted. This cannot be undone.",
        "Some of your dictations or voice notes are still on this device. Clear the history again. If this message comes back, free up some space, then try once more.",
        "Live Activity",
        "Dynamic Island and Lock Screen notification are disabled."
    ]

    /// The languages Dictus ships besides the English source. #792 was reported on
    /// French; German and Spanish carry the same keys and are pinned with it.
    private static let languages = ["fr", "de", "es"]

    func testEverySettingsKeyIsTranslatedInEveryShippedLanguage() throws {
        let strings = try catalogueStrings()
        for key in Self.keys {
            let entry = try XCTUnwrap(strings[key], "the catalogue has no entry for \(key)")
            for language in Self.languages {
                let values = self.values(of: entry, in: language)
                XCTAssertFalse(values.isEmpty, "no \(language) value for \(key)")
                for value in values {
                    XCTAssertNotEqual(value, key, "the \(language) value is the English source: \(key)")
                    XCTAssertFalse(value.contains("—"), "no em dashes in user-facing copy: \(value)")
                }
            }
        }
    }

    /// The format arguments survive translation, so the translated sentence still
    /// shows Apple's reason and the word count.
    func testTranslatedValuesKeepTheirPlaceholders() throws {
        let strings = try catalogueStrings()
        // #984: "Open %@ Settings" carries only the device noun, and French names the
        // screen as iOS does, « Ouvrir les Réglages », without it. No information lost.
        let deviceNounOnly: Set<String> = ["Open %@ Settings"]
        for key in Self.keys where !deviceNounOnly.contains(key) {
            let entry = try XCTUnwrap(strings[key])
            for placeholder in ["%@", "%lld"] where key.contains(placeholder) {
                for language in Self.languages {
                    for value in values(of: entry, in: language) {
                        XCTAssertTrue(value.contains(placeholder), "\(value) drops \(placeholder)")
                    }
                }
            }
        }
    }

    /// The footer has to reach `Text` as a key. Returned as a `String`, it is shown
    /// verbatim and the catalogue entries above are never read, which is how #792
    /// shipped with the sentences sitting in the code.
    func testThePolishFooterIsLookedUpAsAKey() throws {
        let source = try String(
            contentsOf: repoRoot().appendingPathComponent(Self.settingsSource), encoding: .utf8
        )
        XCTAssertTrue(
            source.contains("func polishStateMessage(for state: PolishAvailabilityState) -> LocalizedStringKey"),
            "the polish footer is no longer a LocalizedStringKey, so Text will show it untranslated"
        )
    }

    // MARK: - Reading the repo

    /// The `stringUnit` values of an entry in one language, or every plural form's
    /// when the entry varies by count.
    private func values(of entry: [String: Any], in language: String) -> [String] {
        guard let localizations = entry["localizations"] as? [String: Any],
              let localization = localizations[language] as? [String: Any] else { return [] }
        if let unit = localization["stringUnit"] as? [String: Any], let value = unit["value"] as? String {
            return [value]
        }
        let plural = (localization["variations"] as? [String: Any])?["plural"] as? [String: Any] ?? [:]
        return plural.values.compactMap {
            (($0 as? [String: Any])?["stringUnit"] as? [String: Any])?["value"] as? String
        }
    }

    private func catalogueStrings() throws -> [String: [String: Any]] {
        let data = try Data(contentsOf: repoRoot().appendingPathComponent(Self.catalogue))
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        return (json?["strings"] as? [String: [String: Any]]) ?? [:]
    }

    private func repoRoot() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()  // DictusCoreTests
            .deletingLastPathComponent()  // Tests
            .deletingLastPathComponent()  // DictusCore
            .deletingLastPathComponent()  // repo root
    }
}
