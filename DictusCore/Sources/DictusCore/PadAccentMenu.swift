// DictusCore/Sources/DictusCore/PadAccentMenu.swift
// The accent menu of a held letter on a docked iPad: its rows, and the accent a lift in place
// types (#1387).

/// What a held letter offers on a docked iPad, in Apple's places.
///
/// Measured on Apple's keyboard, iPadOS 26.5, on the mini, the 11" and the 13", in French,
/// English, Spanish and German (`orders.md` on the `proofs/1387` branch). Every menu read there
/// comes from one list per letter: the first five accents fill the bottom row from its middle
/// outwards, the next five the row above. So an accent that has a key of its own leaves the list
/// first, and those left take the free places, as on Apple's 13" AZERTY.
public struct PadAccentMenu: Equatable, Sendable {
    /// Top row first, each left to right, in the case of the held key. Empty when every accent
    /// has a key of its own.
    public let rows: [[String]]
    /// The accent selected when the menu opens. Nil when lifting in place types the letter.
    public let preselected: String?

    static let accentsPerRow = 5

    /// The menu of `key`, or nil where Apple's was not measured: the caller keeps its own.
    ///
    /// - Parameters:
    ///   - key: the held letter as drawn, « E » while the keyboard shows capitals.
    ///   - keysDrawn: what a tap types on each key of the page on screen. An accent among them
    ///     is not offered; one that takes shift or a flick still is, as Apple's « ª » is.
    ///   - rowsThatFit: how many rows can open above the key. The highest one takes the rest:
    ///     no accent is lost off the top of the keyboard.
    public static func menu(
        for key: String, language: SupportedLanguage, size: PadKeyboardSize, keysDrawn: Set<String>, rowsThatFit: Int = 3
    ) -> PadAccentMenu? {
        let letter = key.lowercased()
        guard measuredLetters(language).contains(letter) else { return nil }
        let ownKeyLetters = AccentedCharacters.lettersWithOwnKey(on: letter, language: language)
        let accents = ownKeyLetters + (order(language)[letter] ?? language.profile.longPressAccents[letter] ?? [])

        func drawn(_ accents: [String]) -> [String] {
            accents.map { key == letter ? $0 : AccentedCharacters.shifted($0) }.filter { !keysDrawn.contains($0) }
        }
        let missing = missingFromApple(language)[letter] ?? []
        let offered = drawn(accents.filter { !missing.contains($0) })

        // The one exception, on the 13" only: German's a, o, u and Spanish's n, on a layout
        // without the ä, ö, ü or ñ key.
        let selectsNothing = size == .thirteenInch && !drawn(ownKeyLetters).isEmpty
        var rows = stride(from: 0, to: offered.count, by: accentsPerRow).map { start in
            let row = Array(offered[start..<min(start + accentsPerRow, offered.count)])
            return placed(row, at: start == 0 || selectsNothing ? middleOut(row.count) : upperRowPlaces[row.count - 1])
        }
        // Last, and never selected: Apple has no place to copy for them.
        for accent in drawn(missing) {
            if let last = rows.indices.last, rows[last].count < accentsPerRow {
                rows[last].append(accent)
            } else {
                rows.append([accent])
            }
        }
        if rows.count > rowsThatFit {
            rows = Array(rows[..<(rowsThatFit - 1)]) + [rows[(rowsThatFit - 1)...].flatMap { $0 }]
        }
        return PadAccentMenu(
            rows: rows.reversed(),
            preselected: offered.count > 1 && !selectsNothing ? offered[0] : nil
        )
    }

    /// How far below the held key's middle, in points, lifting types the letter again.
    ///
    /// Apple's types it at 30 on the mini, upright and turned, and on the 11" upright: a point
    /// less, so that a finger there is past the line. The 13" upright types the accent at 30 and
    /// the letter at 31; turned, the accent at 35.5 and the letter at 38.
    public static func dropToLetter(_ size: PadKeyboardSize, _ orientation: KeyPlaneOrientation) -> Double {
        guard size == .thirteenInch else { return 29 }
        return orientation == .landscape ? 37 : 30.5
    }

    // MARK: - Places

    /// The middle, then right, left, right, left. Of an even row, the middle is the left of the two.
    private static func middleOut(_ count: Int) -> [Int] {
        let middle = (count - 1) / 2
        return (0..<count).map { $0.isMultiple(of: 2) ? middle - $0 / 2 : middle + ($0 + 1) / 2 }
    }

    /// The rows above fill in an order of their own, the same in every menu of a given length.
    private static let upperRowPlaces = [[0], [1, 0], [2, 1, 0], [2, 1, 0, 3], [3, 2, 1, 4, 0]]

    private static func placed(_ accents: [String], at places: [Int]) -> [String] {
        zip(places, accents).sorted { $0.0 < $1.0 }.map(\.1)
    }

    // MARK: - Apple's lists

    private static func measuredLetters(_ language: SupportedLanguage) -> Set<String> {
        switch language {
        case .french: return Set("aeyuiocn".map(String.init))
        case .english: return Set("wertyuioasdghklzcn".map(String.init))
        case .spanish: return Set("euioasdlcn".map(String.init))
        case .german: return Set("euioasycn".map(String.init))
        }
    }

    /// The letters whose order is not the iPhone's (`LongPressAccents`): most preferred first.
    private static func order(_ language: SupportedLanguage) -> [String: [String]] {
        switch language {
        case .french: return ["o": ["ô", "œ", "ö", "ò", "ó", "õ", "ø", "ō", "º"]]
        case .english:
            return [
                "e": ["è", "é", "ê", "ë", "ě", "ẽ", "ē", "ė", "ę"],
                "u": ["ù", "ú", "û", "ü", "ǔ", "ũ", "ū", "ű", "ů", "ų"],
                "i": ["ì", "í", "î", "ï", "ǐ", "ĩ", "ī", "ı", "į"],
                "o": ["ò", "ó", "ô", "ö", "ǒ", "œ", "ø", "õ", "ō", "ő"]
            ]
        case .spanish: return ["o": ["ó", "ò", "ö", "ô", "õ", "ø", "œ", "ō", "º"]]
        case .german: return [:]
        }
    }

    /// What Dictus offers and no measured iPad menu does. Apple's German iPad keyboard has a ß key.
    private static func missingFromApple(_ language: SupportedLanguage) -> [String: [String]] {
        language == .german ? ["s": ["ß"]] : [:]
    }
}
