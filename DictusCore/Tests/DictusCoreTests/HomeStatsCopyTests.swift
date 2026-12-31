// DictusCore/Tests/DictusCoreTests/HomeStatsCopyTests.swift
// Home's stats card, its share image and the detailed stats screen speak the app's four languages
// (#1440, #1461).

import XCTest

/// The card shipped with English and French only, so a German Home read « Last 7 days ».
/// The detailed screen had the same gap (#1461). The keys are read from the three views, not
/// listed here: a text added to one of them without its translations fails too.
final class HomeStatsCopyTests: XCTestCase {

    private static let views = [
        "DictusApp/Views/HomeStatsCard.swift", "DictusApp/Views/DictationStatsShareImage.swift",
        "DictusApp/Views/DictationStatsView.swift"
    ]
    private static let languages = ["fr", "de", "es"]

    func testEveryTextOfTheStatsIsTranslated() throws {
        let keys = try localizedKeys()
        // The reader itself: one plain text, one with a number, one with a String, then the
        // same three from the detailed screen.
        for known in ["Last 7 days", "about %lld min saved", "%@ words dictated", "Your stats",
                      "%lld words per minute", "Computed on this %@ from your dictations. Nothing leaves it."] {
            XCTAssertTrue(keys.contains(known), "no longer read from the source: \(known)")
        }
        let strings = try catalogue()
        for key in keys {
            let localizations = try XCTUnwrap(strings[key]?["localizations"] as? [String: Any], "no entry: \(key)")
            for language in Self.languages {
                let values = Self.values(localizations[language])
                XCTAssertFalse(values.isEmpty, "no \(language) value: \(key)")
                for value in values {
                    XCTAssertNotEqual(value, key, "the \(language) value is the English source")
                    XCTAssertEqual(Self.placeholders(value), Self.placeholders(key), "\(language): \(value)")
                }
            }
        }
    }

    /// French and Spanish agree « gagnée », « ahorrado » with the number.
    func testOneMinuteAndOneHourAreSingular() throws {
        let strings = try catalogue()
        for key in ["about %lld min saved", "about %lld h saved"] {
            let localizations = try XCTUnwrap(strings[key]?["localizations"] as? [String: Any])
            for language in ["fr", "es"] {
                XCTAssertEqual(Set(Self.values(localizations[language])).count, 2, "\(language): \(key)")
            }
        }
    }

    /// « 1 Tag », « 1 dictado demasiado corto »: one day and one dictation, on the detailed screen.
    func testOneDayAndOneDictationAreSingular() throws {
        let strings = try catalogue()
        for key in ["%lld days", "%lld dictations too short to classify"] {
            let localizations = try XCTUnwrap(strings[key]?["localizations"] as? [String: Any])
            for language in Self.languages {
                XCTAssertEqual(Set(Self.values(localizations[language])).count, 2, "\(language): \(key)")
            }
        }
    }

    // MARK: - Reading the repo

    private static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()

    /// Every literal given to `Text(` or `String(localized:`, as its catalogue key.
    private func localizedKeys() throws -> Set<String> {
        let literal = try NSRegularExpression(pattern: #"(?:Text\(|String\(localized: )"((?:\\\([^"]*?\)|[^"\\])*)""#)
        let interpolation = try NSRegularExpression(pattern: #"\\\(((?:[^()]|\([^()]*\))*)\)"#)
        var keys: Set<String> = []
        for path in Self.views {
            let source = try String(contentsOf: Self.root.appendingPathComponent(path), encoding: .utf8)
            for match in literal.matches(in: source, range: NSRange(source.startIndex..., in: source)) {
                var key = String(source[try XCTUnwrap(Range(match.range(at: 1), in: source))])
                while let hole = interpolation.firstMatch(in: key, range: NSRange(key.startIndex..., in: key)) {
                    let argument = String(key[try XCTUnwrap(Range(hole.range(at: 1), in: key))])
                    let isText = argument.contains("formatted()") || argument.hasPrefix("DeviceNoun")
                    key.replaceSubrange(try XCTUnwrap(Range(hole.range, in: key)), with: isText ? "%@" : "%lld")
                }
                keys.insert(key)
            }
        }
        return keys
    }

    private func catalogue() throws -> [String: [String: Any]] {
        let data = try Data(contentsOf: Self.root.appendingPathComponent("DictusApp/Localizable.xcstrings"))
        let json = try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        return try XCTUnwrap(json["strings"] as? [String: [String: Any]])
    }

    /// The plain value, or the « one » and « other » forms.
    private static func values(_ localization: Any?) -> [String] {
        guard let localization = localization as? [String: Any] else { return [] }
        if let unit = localization["stringUnit"] as? [String: Any] { return [unit["value"] as? String].compactMap { $0 } }
        let plural = (localization["variations"] as? [String: Any])?["plural"] as? [String: Any] ?? [:]
        return ["one", "other"].compactMap { ((plural[$0] as? [String: Any])?["stringUnit"] as? [String: Any])?["value"] as? String }
    }

    /// `%1$lld` and `%lld` are the same argument.
    private static func placeholders(_ text: String) -> [String] {
        let plain = text.replacingOccurrences(of: #"%\d\$"#, with: "%", options: .regularExpression)
        return ["%@", "%lld"].flatMap { Array(repeating: $0, count: plain.components(separatedBy: $0).count - 1) }
    }
}
