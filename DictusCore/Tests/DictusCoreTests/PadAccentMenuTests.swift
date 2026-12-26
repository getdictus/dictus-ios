// DictusCore/Tests/DictusCoreTests/PadAccentMenuTests.swift
import XCTest
@testable import DictusCore

/// The docked iPad's accent menus (#1387), against what Apple's keyboard showed.
final class PadAccentMenuTests: XCTestCase {
    /// Every menu read on Apple's keyboard (`orders.md`, `proofs/1387`): iPad, language, the
    /// accents that have a key of their own there, held key, rows from the bottom one up, and
    /// what lifting in place typed.
    private let apple: [(size: String, language: String, ownKeys: String, key: String, rows: String, typed: String)] = [
        ("mini", "french", "", "a", "ä æ à â á / ā å ã ª", "à"),
        ("mini", "french", "", "e", "ę ê é è ë / ē ė", "é"),
        ("mini", "french", "", "y", "ÿ", "y"),
        ("mini", "french", "", "u", "ū ü û ù ú", "û"),
        ("mini", "french", "", "i", "į ì î ï í / ī", "î"),
        ("mini", "french", "", "o", "ó ö ô œ ò / ō ø õ º", "ô"),
        ("mini", "french", "", "c", "č ç ć", "ç"),
        ("mini", "french", "", "n", "ñ ń", "ñ"),
        ("mini", "french", "", "E", "Ę Ê É È Ë / Ē Ė", "É"),
        ("mini", "french", "", "Y", "Ÿ", "Y"),
        ("mini", "english", "", "w", "ŵ", "w"),
        ("mini", "english", "", "e", "ě ê è é ë / ė ē ẽ ę", "è"),
        ("mini", "english", "", "r", "ř", "r"),
        ("mini", "english", "", "t", "þ ț ť", "ț"),
        ("mini", "english", "", "y", "ÿ ý ŷ", "ý"),
        ("mini", "english", "", "u", "ǔ û ù ú ü / ų ű ū ũ ů", "ù"),
        ("mini", "english", "", "i", "ǐ î ì í ï / ı ī ĩ į", "ì"),
        ("mini", "english", "", "o", "ǒ ô ò ó ö / ő õ ø œ ō", "ò"),
        ("mini", "english", "", "a", "ǎ â à á ä / ă å ã æ ā / ą", "à"),
        ("mini", "english", "", "s", "š ș ß ş ś", "ß"),
        ("mini", "english", "", "d", "ď ð", "ď"),
        ("mini", "english", "", "g", "ğ ġ", "ğ"),
        ("mini", "english", "", "h", "ħ", "h"),
        ("mini", "english", "", "k", "ķ", "k"),
        ("mini", "english", "", "l", "ľ ł ļ", "ł"),
        ("mini", "english", "", "z", "ż ź ž", "ź"),
        ("mini", "english", "", "c", "č ç ć ċ", "ç"),
        ("mini", "english", "", "n", "ņ ñ ń ň", "ñ"),
        ("mini", "english", "", "E", "Ě Ê È É Ë / Ė Ē Ẽ Ę", "È"),
        ("mini", "english", "", "R", "Ř", "R"),
        ("mini", "english", "", "e", "ě ê è é ë / ė ē ẽ ę", "è"),
        ("mini", "english", "", "o", "ǒ ô ò ó ö / ő õ ø œ ō", "ò"),
        ("mini", "spanish", "ñ", "n", "ń", "n"),
        ("mini", "spanish", "ñ", "a", "ã ä á à â / ª æ ą å ā", "á"),
        ("mini", "spanish", "ñ", "e", "ę ë é è ê / ē ė", "é"),
        ("mini", "spanish", "ñ", "i", "į ì í ï î / ī", "í"),
        ("mini", "spanish", "ñ", "o", "õ ö ó ò ô / ō œ ø º", "ó"),
        ("mini", "spanish", "ñ", "u", "ū ù ú ü û", "ú"),
        ("mini", "spanish", "ñ", "c", "č ç ć", "ç"),
        ("mini", "spanish", "ñ", "s", "š", "s"),
        ("mini", "spanish", "ñ", "d", "đ", "d"),
        ("mini", "spanish", "ñ", "l", "l·l", "l"),
        ("mini", "spanish", "Ñ", "E", "Ę Ë É È Ê / Ē Ė", "É"),
        ("mini", "spanish", "Ñ", "S", "Š", "S"),
        ("mini", "german", "äöüß", "u", "ú û ù ū", "û"),
        ("mini", "german", "äöüß", "s", "ś š", "ś"),
        ("mini", "german", "äöüß", "a", "ã â à á æ / ā å", "à"),
        ("mini", "german", "äöüß", "o", "œ ó ô ò õ / ō ø", "ô"),
        ("mini", "german", "äöüß", "e", "ė ê é è ë", "é"),
        ("mini", "german", "äöüß", "i", "ì í î ï ī", "î"),
        ("mini", "german", "äöüß", "c", "č ç ć", "ç"),
        ("mini", "german", "äöüß", "n", "ñ ń", "ñ"),
        ("mini", "german", "äöüß", "y", "ÿ", "y"),
        ("mini", "german", "ÄÖÜẞ", "Y", "Ÿ", "Y"),
        ("mini", "german", "ÄÖÜẞ", "E", "Ė Ê É È Ë", "É"),
        ("mini", "german", "", "a", "æ á ä à â / ā å ã", "ä"),
        ("mini", "german", "", "o", "õ ò ö ô ó / ō ø œ", "ö"),
        ("mini", "german", "", "u", "ū ù ü û ú", "ü"),
        ("mini", "spanish", "", "n", "ñ ń", "ñ"),
        ("elevenInch", "french", "", "e", "ę ê é è ë / ē ė", "é"),
        ("elevenInch", "french", "", "a", "ä æ à â á / ā å ã ª", "à"),
        ("elevenInch", "french", "", "o", "ó ö ô œ ò / ō ø õ º", "ô"),
        ("elevenInch", "french", "", "y", "ÿ", "y"),
        ("elevenInch", "french", "", "n", "ñ ń", "ñ"),
        ("elevenInch", "french", "", "u", "ū ü û ù ú", "û"),
        ("elevenInch", "french", "", "i", "į ì î ï í / ī", "î"),
        ("elevenInch", "french", "", "c", "č ç ć", "ç"),
        ("elevenInch", "french", "", "E", "Ę Ê É È Ë / Ē Ė", "É"),
        ("elevenInch", "french", "", "Y", "Ÿ", "Y"),
        ("elevenInch", "english", "", "w", "ŵ", "w"),
        ("elevenInch", "english", "", "e", "ě ê è é ë / ė ē ẽ ę", "è"),
        ("elevenInch", "english", "", "r", "ř", "r"),
        ("elevenInch", "english", "", "t", "þ ț ť", "ț"),
        ("elevenInch", "english", "", "y", "ÿ ý ŷ", "ý"),
        ("elevenInch", "english", "", "u", "ǔ û ù ú ü / ų ű ū ũ ů", "ù"),
        ("elevenInch", "english", "", "i", "ǐ î ì í ï / ı ī ĩ į", "ì"),
        ("elevenInch", "english", "", "o", "ǒ ô ò ó ö / ő õ ø œ ō", "ò"),
        ("elevenInch", "english", "", "a", "ǎ â à á ä / ă å ã æ ā / ą", "à"),
        ("elevenInch", "english", "", "s", "š ș ß ş ś", "ß"),
        ("elevenInch", "english", "", "d", "ď ð", "ď"),
        ("elevenInch", "english", "", "g", "ğ ġ", "ğ"),
        ("elevenInch", "english", "", "h", "ħ", "h"),
        ("elevenInch", "english", "", "k", "ķ", "k"),
        ("elevenInch", "english", "", "l", "ľ ł ļ", "ł"),
        ("elevenInch", "english", "", "z", "ż ź ž", "ź"),
        ("elevenInch", "english", "", "c", "č ç ć ċ", "ç"),
        ("elevenInch", "english", "", "n", "ņ ñ ń ň", "ñ"),
        ("elevenInch", "english", "", "E", "Ě Ê È É Ë / Ė Ē Ẽ Ę", "È"),
        ("elevenInch", "english", "", "R", "Ř", "R"),
        ("elevenInch", "english", "", "e", "ě ê è é ë / ė ē ẽ ę", "è"),
        ("elevenInch", "english", "", "o", "ǒ ô ò ó ö / ő õ ø œ ō", "ò"),
        ("elevenInch", "spanish", "ñ", "e", "ę ë é è ê / ē ė", "é"),
        ("elevenInch", "spanish", "ñ", "u", "ū ù ú ü û", "ú"),
        ("elevenInch", "spanish", "ñ", "i", "į ì í ï î / ī", "í"),
        ("elevenInch", "spanish", "ñ", "o", "õ ö ó ò ô / ō œ ø º", "ó"),
        ("elevenInch", "spanish", "ñ", "a", "ã ä á à â / ª æ ą å ā", "á"),
        ("elevenInch", "spanish", "ñ", "s", "š", "s"),
        ("elevenInch", "spanish", "ñ", "d", "đ", "d"),
        ("elevenInch", "spanish", "ñ", "l", "l·l", "l"),
        ("elevenInch", "spanish", "ñ", "c", "č ç ć", "ç"),
        ("elevenInch", "spanish", "ñ", "n", "ń", "n"),
        ("elevenInch", "spanish", "Ñ", "E", "Ę Ë É È Ê / Ē Ė", "É"),
        ("elevenInch", "spanish", "Ñ", "S", "Š", "S"),
        ("elevenInch", "german", "äöüß", "e", "ė ê é è ë", "é"),
        ("elevenInch", "german", "äöüß", "u", "ú û ù ū", "û"),
        ("elevenInch", "german", "äöüß", "i", "ì í î ï ī", "î"),
        ("elevenInch", "german", "äöüß", "o", "œ ó ô ò õ / ō ø", "ô"),
        ("elevenInch", "german", "äöüß", "a", "ã â à á æ / ā å", "à"),
        ("elevenInch", "german", "äöüß", "s", "ś š", "ś"),
        ("elevenInch", "german", "äöüß", "y", "ÿ", "y"),
        ("elevenInch", "german", "äöüß", "c", "č ç ć", "ç"),
        ("elevenInch", "german", "äöüß", "n", "ñ ń", "ñ"),
        ("elevenInch", "german", "ÄÖÜẞ", "E", "Ė Ê É È Ë", "É"),
        ("elevenInch", "german", "ÄÖÜẞ", "Y", "Ÿ", "Y"),
        ("elevenInch", "german", "", "a", "æ á ä à â / ā å ã", "ä"),
        ("elevenInch", "german", "", "o", "õ ò ö ô ó / ō ø œ", "ö"),
        ("elevenInch", "german", "", "u", "ū ù ü û ú", "ü"),
        ("elevenInch", "spanish", "", "n", "ñ ń", "ñ"),
        ("thirteenInch", "french", "éèçàù", "e", "ē ę ê ë ė", "ê"),
        ("thirteenInch", "french", "éèçàù", "a", "ã á â æ ä / ª ā å", "â"),
        ("thirteenInch", "french", "éèçàù", "o", "ó ö ô œ ò / ō ø õ º", "ô"),
        ("thirteenInch", "french", "éèçàù", "y", "ÿ", "y"),
        ("thirteenInch", "french", "éèçàù", "n", "ñ ń", "ñ"),
        ("thirteenInch", "french", "éèçàù", "u", "ú û ü ū", "û"),
        ("thirteenInch", "french", "éèçàù", "i", "į ì î ï í / ī", "î"),
        ("thirteenInch", "french", "éèçàù", "c", "ć č", "ć"),
        ("thirteenInch", "french", "", "E", "Ę Ê É È Ë / Ē Ė", "É"),
        ("thirteenInch", "french", "", "Y", "Ÿ", "Y"),
        ("thirteenInch", "english", "", "w", "ŵ", "w"),
        ("thirteenInch", "english", "", "e", "ě ê è é ë / ė ē ẽ ę", "è"),
        ("thirteenInch", "english", "", "r", "ř", "r"),
        ("thirteenInch", "english", "", "t", "þ ț ť", "ț"),
        ("thirteenInch", "english", "", "y", "ÿ ý ŷ", "ý"),
        ("thirteenInch", "english", "", "u", "ǔ û ù ú ü / ų ű ū ũ ů", "ù"),
        ("thirteenInch", "english", "", "i", "ǐ î ì í ï / ı ī ĩ į", "ì"),
        ("thirteenInch", "english", "", "o", "ǒ ô ò ó ö / ő õ ø œ ō", "ò"),
        ("thirteenInch", "english", "", "a", "ǎ â à á ä / ă å ã æ ā / ą", "à"),
        ("thirteenInch", "english", "", "s", "š ș ß ş ś", "ß"),
        ("thirteenInch", "english", "", "d", "ď ð", "ď"),
        ("thirteenInch", "english", "", "g", "ğ ġ", "ğ"),
        ("thirteenInch", "english", "", "h", "ħ", "h"),
        ("thirteenInch", "english", "", "k", "ķ", "k"),
        ("thirteenInch", "english", "", "l", "ľ ł ļ", "ł"),
        ("thirteenInch", "english", "", "z", "ż ź ž", "ź"),
        ("thirteenInch", "english", "", "c", "č ç ć ċ", "ç"),
        ("thirteenInch", "english", "", "n", "ņ ñ ń ň", "ñ"),
        ("thirteenInch", "english", "", "E", "Ě Ê È É Ë / Ė Ē Ẽ Ę", "È"),
        ("thirteenInch", "english", "", "R", "Ř", "R"),
        ("thirteenInch", "english", "", "e", "ě ê è é ë / ė ē ẽ ę", "è"),
        ("thirteenInch", "english", "", "o", "ǒ ô ò ó ö / ő õ ø œ ō", "ò"),
        ("thirteenInch", "spanish", "ñçº", "e", "ę ë é è ê / ē ė", "é"),
        ("thirteenInch", "spanish", "ñçº", "u", "ū ù ú ü û", "ú"),
        ("thirteenInch", "spanish", "ñçº", "i", "į ì í ï î / ī", "í"),
        ("thirteenInch", "spanish", "ñçº", "o", "õ ö ó ò ô / ō œ ø", "ó"),
        ("thirteenInch", "spanish", "ñçº", "a", "ã ä á à â / ª æ ą å ā", "á"),
        ("thirteenInch", "spanish", "ñçº", "s", "š", "s"),
        ("thirteenInch", "spanish", "ñçº", "d", "đ", "d"),
        ("thirteenInch", "spanish", "ñçº", "l", "l·l", "l"),
        ("thirteenInch", "spanish", "ñçº", "c", "ć č", "ć"),
        ("thirteenInch", "spanish", "ñçº", "n", "ń", "n"),
        ("thirteenInch", "spanish", "ÑÇª", "E", "Ę Ë É È Ê / Ē Ė", "É"),
        ("thirteenInch", "spanish", "ÑÇª", "S", "Š", "S"),
        ("thirteenInch", "german", "äöüß", "e", "ė ê é è ë", "é"),
        ("thirteenInch", "german", "äöüß", "u", "ú û ù ū", "û"),
        ("thirteenInch", "german", "äöüß", "i", "ì í î ï ī", "î"),
        ("thirteenInch", "german", "äöüß", "o", "œ ó ô ò õ / ō ø", "ô"),
        ("thirteenInch", "german", "äöüß", "a", "ã â à á æ / ā å", "à"),
        ("thirteenInch", "german", "äöüß", "s", "ś š", "ś"),
        ("thirteenInch", "german", "äöüß", "y", "ÿ", "y"),
        ("thirteenInch", "german", "äöüß", "c", "č ç ć", "ç"),
        ("thirteenInch", "german", "äöüß", "n", "ñ ń", "ñ"),
        ("thirteenInch", "german", "ÄÖÜ", "E", "Ė Ê É È Ë", "É"),
        ("thirteenInch", "german", "ÄÖÜ", "Y", "Ÿ", "Y"),
        ("thirteenInch", "german", "", "a", "æ á ä à â / ā ã å", "a"),
        ("thirteenInch", "german", "", "o", "õ ò ö ô ó / ō œ ø", "o"),
        ("thirteenInch", "german", "", "u", "ū ù ü û ú", "u"),
        ("thirteenInch", "spanish", "", "n", "ñ ń", "n")
    ]

    func testEveryMeasuredMenu() throws {
        XCTAssertEqual(apple.count, 177)
        for cell in apple {
            let name = "\(cell.size) \(cell.language) \(cell.key)"
            let size = try XCTUnwrap(["mini": .mini, "elevenInch": .elevenInch, "thirteenInch": PadKeyboardSize.thirteenInch][cell.size])
            let language = try XCTUnwrap(SupportedLanguage.allCases.first { "\($0)" == cell.language })
            let menu = try XCTUnwrap(PadAccentMenu.menu(
                for: cell.key, language: language, size: size, keysDrawn: Set(cell.ownKeys.map(String.init))), name)
            XCTAssertEqual(menu.rows.reversed().map { $0.joined(separator: " ") }.joined(separator: " / "), cell.rows, name)
            XCTAssertEqual(menu.preselected ?? cell.key, cell.typed, name)
        }
    }

    // MARK: - Dictus's own layouts

    /// The keys drawn on Dictus's page, as the keyboard view reads them: what a tap types.
    private func menu(
        _ key: String, _ language: SupportedLanguage, _ layout: LayoutType, _ size: PadKeyboardSize, _ page: PadKeyRows.Page = .letters
    ) -> PadAccentMenu? {
        let keys = PadKeyRows.rows(page, layout: layout, size: size, orientation: .portrait, needsGlobe: true).joined()
        return PadAccentMenu.menu(for: key, language: language, size: size, keysDrawn: Set(keys.compactMap {
            switch $0.kind {
            case .character(let character): return character
            case .pair(let lower, _): return lower
            default: return nil
            }
        }))
    }

    /// « é » has a key on the 13" AZERTY. Shift turns it into 2, so « É » is back in the menu;
    /// caps lock draws « É ».
    func testAnAccentLeavesTheMenuOnlyWhileItsKeyIsDrawn() {
        XCTAssertEqual(menu("e", .french, .azerty, .thirteenInch)?.rows, [["ē", "ę", "ê", "ë", "ė"]])
        XCTAssertEqual(menu("E", .french, .azerty, .thirteenInch, .shifted)?.preselected, "É")
        XCTAssertEqual(menu("E", .french, .azerty, .thirteenInch, .capslock)?.preselected, "Ê")
        // Dictus's QWERTY has no « ç » key, where Apple's 13" Spanish has one.
        XCTAssertEqual(menu("c", .spanish, .qwerty, .thirteenInch)?.rows, [["č", "ç", "ć"]])
    }

    /// ß has a key on Dictus's iPad QWERTZ. Without it, ß stays in the menu, last and not selected.
    func testSharpSStaysReachable() {
        for size in PadKeyboardSize.allCases {
            XCTAssertEqual(menu("s", .german, .qwertz, size), PadAccentMenu(rows: [["ś", "š"]], preselected: "ś"), "\(size)")
            XCTAssertEqual(menu("s", .german, .qwerty, size), PadAccentMenu(rows: [["ś", "š", "ß"]], preselected: "ś"), "\(size)")
        }
        XCTAssertEqual(menu("S", .german, .qwerty, .mini, .shifted)?.rows, [["Ś", "Š", "ẞ"]])
        // The 13"'s ß key types « ? » with shift, and ẞ with caps lock.
        XCTAssertEqual(menu("S", .german, .qwertz, .thirteenInch, .shifted)?.rows, [["Ś", "Š", "ẞ"]])
        XCTAssertEqual(menu("S", .german, .qwertz, .thirteenInch, .capslock)?.rows, [["Ś", "Š"]])
    }

    /// Whatever the layout, each accent the iPhone holds is in the menu or on a key, once.
    func testNoAccentIsLost() throws {
        for language in SupportedLanguage.allCases {
            for layout in LayoutType.allCases {
                for size in PadKeyboardSize.allCases {
                    let keys = PadKeyRows.rows(.letters, layout: layout, size: size, orientation: .portrait, needsGlobe: true).joined()
                    for (letter, accents) in AccentedCharacters.mappings(for: language, layout: layout) {
                        let offered = try XCTUnwrap(menu(letter, language, layout, size)).rows.joined()
                        XCTAssertEqual(Set(offered).count, offered.count)
                        for accent in accents where !offered.contains(accent) {
                            XCTAssertTrue(keys.contains {
                                if case .pair(accent, _) = $0.kind { return true }
                                return $0.kind == .character(accent)
                            }, "\(language) \(layout) \(size): \(accent)")
                        }
                    }
                }
            }
        }
    }

    func testALetterThatWasNotMeasuredHasNoMenu() {
        XCTAssertNil(menu("b", .french, .azerty, .mini))
        XCTAssertNil(menu("-", .french, .azerty, .mini))
    }

    /// The English « a » fills three rows. Over the first row of keys only two fit.
    func testARowThatDoesNotFitJoinsTheOneBelow() {
        let menu = PadAccentMenu.menu(for: "a", language: .english, size: .mini, keysDrawn: [], rowsThatFit: 2)
        XCTAssertEqual(menu?.rows, [["ă", "å", "ã", "æ", "ā", "ą"], ["ǎ", "â", "à", "á", "ä"]])
        XCTAssertEqual(menu?.preselected, "à")
    }

    func testTheDropBackToTheLetter() {
        XCTAssertEqual(PadKeyboardSize.allCases.map { PadAccentMenu.dropToLetter($0, .portrait) }, [29, 29, 30.5])
        XCTAssertEqual(PadKeyboardSize.allCases.map { PadAccentMenu.dropToLetter($0, .landscape) }, [29, 29, 37])
    }
}
