// DictusCore/Tests/DictusCoreTests/PadKeyRowsTests.swift
// Apple's iPad rows (#1354, K4a; #1355, K4b): which keys on each size, where they land, and that
// spatial autocorrect and swipe typing read the letters at their places.
import CoreGraphics
import XCTest
@testable import DictusCore

final class PadKeyRowsTests: XCTestCase {

    // MARK: - Fixtures

    private struct Pose {
        let size: PadKeyboardSize
        let orientation: KeyPlaneOrientation
        let width: CGFloat
        var name: String { "\(size) \(orientation)" }
        var pad: PadKeyboardGeometry { .apple(size, orientation) }
        var grid: CGSize { CGSize(width: width, height: pad.gridHeight(rows: PadKeyRows.rowCount(size))) }
        /// The first row of letters: the 13" has its number row above it.
        var firstLetterRow: Int { size == .thirteenInch ? 1 : 0 }
    }

    private let poses = [
        Pose(size: .mini, orientation: .portrait, width: 756),
        Pose(size: .mini, orientation: .landscape, width: 1158),
        Pose(size: .elevenInch, orientation: .portrait, width: 820),
        Pose(size: .elevenInch, orientation: .landscape, width: 1180),
        Pose(size: .thirteenInch, orientation: .portrait, width: 1032),
        Pose(size: .thirteenInch, orientation: .landscape, width: 1376)
    ]

    private func rows(_ page: PadKeyRows.Page, _ layout: LayoutType, _ pose: Pose, needsGlobe: Bool = true,
                      fieldPeriod: Bool = false) -> [[PadKey]] {
        PadKeyRows.rows(page, layout: layout, size: pose.size, orientation: pose.orientation, needsGlobe: needsGlobe,
                        fieldPeriod: fieldPeriod)
    }

    private func slots(_ rows: [[PadKey]], _ pose: Pose) throws -> [[KeyPlaneSlot]] {
        try XCTUnwrap(pose.pad.keyPlane.layout(
            rows: rows.map { $0.map(\.units) }, width: pose.grid.width, height: pose.grid.height, indentsShortRows: true
        ), pose.name)
    }

    /// The decoder's keys, built as `GiellaKeyboardView.spatialKeys()` builds them.
    private func spatialKeys(
        _ layout: LayoutType, _ pose: Pose, page: PadKeyRows.Page = .letters, fieldPeriod: Bool = false
    ) throws -> SpatialDecoder.Keys {
        let page = rows(page, layout, pose, fieldPeriod: fieldPeriod)
        let items = page.map { row in
            row.map { key -> KeyPlaneGeometry.SpatialKeyItem in
                switch key.kind {
                case .space: return .init(kind: .space, units: key.units)
                case .character(let character) where character.first?.isLetter == true:
                    return .init(kind: .letter(Character(character.lowercased())), units: key.units)
                default: return .init(kind: .other, units: key.units)
                }
            }
        }
        return try XCTUnwrap(pose.pad.keyPlane.spatialKeys(slots: slots(page, pose), rows: items), pose.name)
    }

    private func model(_ language: String) throws -> SpatialDecoderModel {
        let path = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("DictusKeyboard/Resources/\(language).hextm").path
        return try XCTUnwrap(SpatialDecoderModel(path: path), "no \(language).hextm")
    }

    // MARK: - Keys

    func testWhichKeyboardDrawsTheRows() {
        func device(_ identifier: String) -> DeviceCapabilities {
            DeviceCapabilities(physicalMemoryGB: 8, availableMemoryMB: 0,
                               deviceModelIdentifier: identifier, thermalState: .nominal)
        }
        for width: CGFloat in [0, 744, 1376] {
            XCTAssertTrue(PadKeyRows.areUsed(device: device("iPad16,1"), keyboardWidth: width), "\(width)")
        }
        XCTAssertFalse(PadKeyRows.areUsed(device: device("iPad16,1"), keyboardWidth: 320), "floating keeps its rows (K5)")
        for width: CGFloat in [0, 320, 402, 956] {
            XCTAssertFalse(PadKeyRows.areUsed(device: device("iPhone18,1"), keyboardWidth: width), "\(width)")
        }
    }

    func testRowsPerSize() {
        XCTAssertEqual(PadKeyboardSize.allCases.map { PadKeyRows.rowCount($0) }, [4, 4, 5])
        for pose in poses {
            for layout in LayoutType.allCases {
                for page in PadKeyRows.Page.allCases {
                    let rows = rows(page, layout, pose)
                    XCTAssertEqual(rows.count, PadKeyRows.rowCount(pose.size), "\(pose.name) \(layout) \(page)")
                }
            }
        }
    }

    /// Tab on every page of the 11" and 13", caps lock on their letters; neither on the mini.
    func testTabAndCapsLockAreOnTheElevenAndThirteenInchOnly() {
        for pose in poses {
            for layout in LayoutType.allCases {
                for page in PadKeyRows.Page.allCases {
                    let name = "\(pose.name) \(layout) \(page)"
                    let rows = rows(page, layout, pose)
                    let isSymbols = page == .numbers || page == .symbols
                    let first = pose.firstLetterRow
                    let kinds = rows.joined().map(\.kind)
                    XCTAssertEqual(kinds.filter { $0 == .tab }.count, pose.size == .mini ? 0 : 1, name)
                    XCTAssertEqual(kinds.filter { $0 == .capsLock }.count, pose.size == .mini || isSymbols ? 0 : 1, name)
                    guard pose.size != .mini else {
                        XCTAssertFalse(kinds.contains(.empty), name)
                        continue
                    }
                    XCTAssertEqual(rows[first].first?.kind, .tab, name)
                    XCTAssertEqual(rows[first + 1].first?.kind, isSymbols ? .empty : .capsLock, name)
                }
            }
        }
    }

    /// Every row of a page is as wide as the others: the mini's second alone starts further in.
    func testRowsEndTogether() {
        for pose in poses where pose.size != .mini {
            for layout in LayoutType.allCases {
                for page in PadKeyRows.Page.allCases {
                    let widths = rows(page, layout, pose).map { $0.reduce(0) { $0 + $1.units } }
                    for width in widths {
                        XCTAssertEqual(width, widths[0], accuracy: 0.001, "\(pose.name) \(layout) \(page)")
                    }
                }
            }
        }
    }

    /// The 13" iPad's symbols are all on one page: none of its keys asks for a second.
    func testThirteenInchHasOneSymbolPage() {
        for layout in LayoutType.allCases {
            let numbers = rows(.numbers, layout, poses[4])
            XCTAssertFalse(numbers.joined().contains { $0.kind == .symbolsSwitch }, "\(layout)")
            XCTAssertEqual(numbers, rows(.symbols, layout, poses[4]), "\(layout)")
        }
    }

    /// Delete ends row 1, return row 2, a shift opens and closes row 3, `.?123` is on both sides
    /// of the space bar and hide ends the last row, on every four-row page of every layout.
    func testEveryFourRowPageHasApplesStructure() {
        for pose in poses where pose.size != .thirteenInch {
            for layout in LayoutType.allCases {
                for page in PadKeyRows.Page.allCases {
                    let name = "\(pose.name) \(layout) \(page)"
                    let rows = rows(page, layout, pose)
                    let flank: PadKey.Kind = page == .numbers || page == .symbols ? .symbolsSwitch : .shift
                    XCTAssertEqual(rows.count, 4, name)
                    XCTAssertEqual(rows[0].last?.kind, .delete, name)
                    XCTAssertEqual(rows[1].last?.kind, .returnKey, name)
                    XCTAssertEqual(rows[2].first?.kind, flank, name)
                    XCTAssertEqual(rows[2].last?.kind, flank, name)
                    XCTAssertEqual(rows[3].map(\.kind), [.globe, .pageSwitch, .emoji, .space, .pageSwitch, .hideKeyboard], name)
                    for kind in [PadKey.Kind.delete, .returnKey, .space] {
                        XCTAssertEqual(rows.joined().filter { $0.kind == kind }.count, 1, "\(name) \(kind)")
                    }
                }
            }
        }
    }

    /// A row's characters: a two-symbol key in brackets, the accent key as « ´ ».
    private func text(_ row: [PadKey]) -> String {
        row.map { key in
            switch key.kind {
            case .character(let character): return character
            case .pair(let lower, let upper): return "[\(lower)\(upper)]"
            case .accent: return "´"
            default: return ""
            }
        }.joined()
    }

    /// The 13" AZERTY rows, against Apple's (`proofs/1341`; the accent key is Dictus's own).
    func testThirteenInchAzertyRows() {
        let pose = poses[4]
        XCTAssertEqual(rows(.letters, .azerty, pose).map(text), [
            "[@#][&1][é2][\"3]['4][(5][§6][è7][!8][ç9][à0][)°][-_]", "azertyuiop´[€*]", "qsdfghjklm[ù%][`£]",
            "[<>]wxcvbn[,?][;.][:/][=+]", ""
        ])
        XCTAssertEqual(rows(.shifted, .azerty, pose).map(text), [
            "#1234567890°_", "AZERTYUIOP´*", "QSDFGHJKLM%£", ">WXCVBN?./+", ""
        ])
        // Caps lock capitalizes « é è ç à ù » and leaves the symbols: a tap still types « & ».
        XCTAssertEqual(rows(.capslock, .azerty, pose).map(text), [
            "[@#][&1][É2][\"3]['4][(5][§6][È7][!8][Ç9][À0][)°][-_]", "AZERTYUIOP´[€*]", "QSDFGHJKLM[Ù%][`£]",
            "[<>]WXCVBN[,?][;.][:/][=+]", ""
        ])
        XCTAssertEqual(rows(.numbers, .azerty, pose).map(text), [
            "`1234567890<>", "[]{}#%^*+=\\|", "-/:;()€&@£¥~", "….,?!'\"_$", ""
        ])
    }

    /// The 13" QWERTY and QWERTZ rows, against Apple's English and German keyboards (iPadOS 27.2).
    func testThirteenInchQwertyAndQwertzRows() {
        let pose = poses[4]
        XCTAssertEqual(rows(.letters, .qwerty, pose).map(text), [
            "[`~][1!][2@][3#][4$][5%][6^][7&][8*][9(][0)][-_][=+]", "qwertyuiop[[{][]}][\\|]", "asdfghjkl[;:]['\"]",
            "zxcvbnm[,<][.>][/?]", ""
        ])
        XCTAssertEqual(rows(.shifted, .qwerty, pose).map(text), [
            "~!@#$%^&*()_+", "QWERTYUIOP{}|", "ASDFGHJKL:\"", "ZXCVBNM<>?", ""
        ])
        XCTAssertEqual(rows(.numbers, .qwerty, pose).map(text), [
            "`1234567890<>", "[]{}#%^*+=\\|~", "-/:;()$&@£¥", "….,?!'\"_€", ""
        ])
        XCTAssertEqual(rows(.letters, .qwertz, pose).map(text), [
            "[^°][1!][2\"][3§][4€][5%][6&][7/][8(][9)][0=][ß?][´`]", "qwertzuiopü[+*]", "asdfghjklöä[#']",
            "[<>]yxcvbnm[,;][.:][-_]", ""
        ])
        XCTAssertEqual(rows(.shifted, .qwertz, pose).map(text), [
            "°!\"§€%&/()=?`", "QWERTZUIOPÜ*", "ASDFGHJKLÖÄ'", ">YXCVBNM;:_", ""
        ])
        XCTAssertEqual(rows(.numbers, .qwertz, pose).map(text), rows(.numbers, .azerty, pose).map(text))
    }

    /// Return is one tall key on AZERTY: it ends rows 2 and 3, flush right, wider on row 2.
    func testThirteenInchTallReturn() throws {
        for pose in poses where pose.size == .thirteenInch {
            let page = rows(.letters, .azerty, pose)
            let slots = try slots(page, pose)
            XCTAssertEqual(page.map { $0.filter { $0.kind == .returnKey }.count }, [0, 1, 1, 0, 0])
            let upper = try XCTUnwrap(slots[1].last).cap, lower = try XCTUnwrap(slots[2].last).cap
            XCTAssertEqual(upper.maxX, lower.maxX, accuracy: 0.001)
            XCTAssertLessThan(upper.minX, lower.minX)
        }
    }

    func testLetterRowsAndTwoSymbolKeys() {
        let pose = poses[0]
        XCTAssertEqual(rows(.letters, .azerty, pose).map(text), ["azertyuiop", "qsdfghjklm", "wxcvbn´[,?][.']", ""])
        XCTAssertEqual(rows(.shifted, .azerty, pose).map(text), ["AZERTYUIOP", "QSDFGHJKLM", "WXCVBN´?'", ""])
        XCTAssertEqual(rows(.letters, .qwerty, pose).map(text), ["qwertyuiop", "asdfghjkl", "zxcvbnm[,!][.?]", ""])
        XCTAssertEqual(rows(.shifted, .qwerty, pose).map(text), ["QWERTYUIOP", "ASDFGHJKL", "ZXCVBNM!?", ""])
        XCTAssertEqual(rows(.letters, .qwertz, pose).map(text), ["qwertzuiopü", "asdfghjklöä", "yxcvbnm[,!][.?]ß", ""])
        XCTAssertEqual(rows(.shifted, .qwertz, pose).map(text), ["QWERTZUIOPÜ", "ASDFGHJKLÖÄ", "YXCVBNM!?ẞ", ""])
        XCTAssertEqual(rows(.capslock, .qwertz, pose).map(text), ["QWERTZUIOPÜ", "ASDFGHJKLÖÄ", "YXCVBNM[,!][.?]ẞ", ""])
        XCTAssertEqual(rows(.capslock, .azerty, pose).map(text), ["AZERTYUIOP", "QSDFGHJKLM", "WXCVBN´[,?][.']", ""])
    }

    /// No symbol the iPhone's pages type is out of reach on the iPad: tapped, flicked or held.
    func testSymbolPagesLoseNoSymbol() {
        for pose in poses { assertSymbolPagesLoseNoSymbol(pose) }
    }

    private func assertSymbolPagesLoseNoSymbol(_ pose: Pose) {
        let phone = Set("-/:;()€&@\".,?!'[]{}#%^*+=_\\|~<>$£¥·".map(String.init))
        for layout in LayoutType.allCases {
            let typed = reachable([.numbers, .symbols], layout, pose)
            XCTAssertEqual(phone.subtracting(typed), [], "\(pose.name) \(layout)")
        }
    }

    /// Every character `pages` type: tapped, shifted or flicked, or held on a symbol key.
    private func reachable(_ pages: [PadKeyRows.Page], _ layout: LayoutType, _ pose: Pose) -> Set<String> {
        var typed: Set<String> = []
        for page in pages {
            let isSymbols = page == .numbers || page == .symbols
            for key in rows(page, layout, pose).joined() {
                switch key.kind {
                case .character(let character):
                    typed.insert(character)
                    typed.formUnion(PadKeyRows.symbolHolds(character, size: pose.size, onSymbolPage: isSymbols) ?? [])
                // The view holds nothing on a two-symbol key, which is flicked.
                case .pair(let lower, let upper): typed.formUnion([lower, upper])
                case .accent: typed.insert("'")
                default: continue
                }
            }
        }
        return typed
    }

    /// The 13"'s one symbol page takes no character away from what a docked 13" typed before it
    /// had its own rows (#1355): every size then drew the mini's four rows and two symbol pages.
    ///
    /// WHERE THE LIST COMES FROM: develop at `904e79600`, `PadKeyRows.characters(_:layout:)` and
    /// `punctuation(_:shifted:)`, all five pages, plus its `symbolHolds` (« · »). The capitals are
    /// left out, as `letters` checks both cases. The accents held on letters come from
    /// `AccentedCharacters.mappings(for:layout:)`, by base letter: they are kept as long as the
    /// letters are, which the same check covers.
    func testThirteenInchLosesNoCharacterOfTheFourRowKeyboard() {
        let before: [LayoutType: (letters: String, symbols: String)] = [
            .azerty: ("azertyuiopqsdfghjklmwxcvbn", "1234567890@#&\"€(!)-*%_+=/;:,?.'~°[]{}^$£¥§<>|\\…•·"),
            .qwerty: ("qwertyuiopasdfghjklzxcvbnm", "1234567890@#$&*()'\"%-+=/;:,!.?€£¥_^[]{}§|~…\\<>·"),
            .qwertz: ("qwertzuiopüasdfghjklöäyxcvbnmß",
                      "1234567890+\"§€%&/()='#—`´…@;:,!.?-*$£¥¿–\\[]{}|¡<>≠•^~_·")
        ]
        for layout in LayoutType.allCases {
            guard let (letters, symbols) = before[layout] else { XCTFail("no list for \(layout)"); continue }
            let capitals = letters.map { KeyCaseTransform.uppercased(String($0)) }
            let expected = Set(letters.map(String.init) + capitals + symbols.map(String.init))
            for pose in poses {
                // The mini still draws the rows the list was read from: it checks the list itself.
                let typed = reachable(PadKeyRows.Page.allCases, layout, pose)
                if pose.size == .mini { XCTAssertEqual(typed.symmetricDifference(expected), [], "the list, \(layout)") }
                XCTAssertEqual(expected.subtracting(typed).sorted(), [], "missing, \(pose.name) \(layout)")
            }
        }
    }

    /// The hold a key had stays first, so a hold and lift still types it, and a slow tap on the
    /// letters pages types its symbol as before.
    func testThirteenInchHoldsAreOnItsSymbolPageOnly() {
        XCTAssertEqual(PadKeyRows.symbolHolds("=", size: .thirteenInch, onSymbolPage: true), ["≠"])
        XCTAssertEqual(PadKeyRows.symbolHolds(".", size: .thirteenInch, onSymbolPage: true), ["•"])
        XCTAssertEqual(PadKeyRows.symbolHolds("-", size: .thirteenInch, onSymbolPage: true)?.first, "·")
        for symbol in ["=", ".", "?", "!", "&"] {
            XCTAssertNil(PadKeyRows.symbolHolds(symbol, size: .thirteenInch, onSymbolPage: false), symbol)
            XCTAssertNil(PadKeyRows.symbolHolds(symbol, size: .mini, onSymbolPage: true), symbol)
            XCTAssertNil(PadKeyRows.symbolHolds(symbol, size: .elevenInch, onSymbolPage: true), symbol)
        }
    }

    /// « · » is held on a key of the first symbols page that types one symbol, on every layout,
    /// so the hold is found in the same place and competes with no flick.
    func testTheMiddleDotIsHeldOnTheHyphen() {
        for pose in poses {
            XCTAssertEqual(PadKeyRows.symbolHolds("-", size: pose.size, onSymbolPage: true)?.first, "\u{00B7}", pose.name)
            for layout in LayoutType.allCases {
                let numbers = rows(.numbers, layout, pose).joined().map(\.kind)
                XCTAssertEqual(numbers.filter { $0 == .character("-") }.count, 1, "\(pose.name) \(layout)")
            }
        }
    }

    // MARK: - « . » in the fields that type addresses (#1148)

    /// How many keys of `rows` type « . » with one tap.
    private func periods(_ rows: [[PadKey]]) -> Int {
        rows.joined().filter { key in
            switch key.kind {
            case .character(let character): return character == "."
            case .pair(let lower, _): return lower == "."
            default: return false
            }
        }.count
    }

    /// Whether the ordinary rows have a « . » to tap. The 13" has one symbol page, with « . »,
    /// and its AZERTY's « ; . » key types it with shift, not without (#1355).
    private func hasPeriod(_ page: PadKeyRows.Page, _ layout: LayoutType, _ size: PadKeyboardSize) -> Bool {
        guard size == .thirteenInch else { return page != .shifted && page != .symbols }
        switch page {
        case .numbers, .symbols: return true
        case .shifted: return layout == .azerty
        case .letters, .capslock: return layout != .azerty
        }
    }

    /// Every kind of field, every page: one « . » to tap, and only one, in URL, e-mail and web
    /// search fields; the ordinary rows everywhere else.
    func testEveryPageTypesAPeriodInAddressFields() {
        let kinds: [HostFieldPolicy.KeyboardKind] = [
            .standard, .asciiCapable, .url, .email, .webSearch, .twitter, .numeric, .phone, .namePhone
        ]
        for kind in kinds {
            let shown = FieldPeriodKey.isShown(in: kind)
            for pose in poses {
                for layout in LayoutType.allCases {
                    for page in PadKeyRows.Page.allCases {
                        let name = "\(kind) \(pose.name) \(layout) \(page)"
                        let plain = rows(page, layout, pose)
                        let field = rows(page, layout, pose, fieldPeriod: shown)
                        let has = hasPeriod(page, layout, pose.size)
                        let gains = shown && !has
                        XCTAssertEqual(periods(plain), has ? 1 : 0, name)
                        XCTAssertEqual(periods(field), shown || periods(plain) == 1 ? 1 : 0, name)
                        XCTAssertEqual(field == plain, !gains, name)
                    }
                }
            }
        }
    }

    /// The key sits right of the space bar and comes out of its width: no other key moves.
    func testThePeriodComesOutOfTheSpaceBar() throws {
        for pose in poses {
            for layout in LayoutType.allCases {
                for page in PadKeyRows.Page.allCases where !hasPeriod(page, layout, pose.size) {
                    for needsGlobe in [true, false] {
                        let name = "\(pose.name) \(layout) \(page) globe \(needsGlobe)"
                        let plain = try slots(rows(page, layout, pose, needsGlobe: needsGlobe), pose)
                        let fieldRows = rows(page, layout, pose, needsGlobe: needsGlobe, fieldPeriod: true)
                        var field = try slots(fieldRows, pose)
                        let last = fieldRows.count - 1
                        let bar = try XCTUnwrap(fieldRows[last].firstIndex { $0.kind == .space }, name)
                        XCTAssertEqual(fieldRows[last][bar + 1].kind, .character("."), name)
                        let period = field[last].remove(at: bar + 1)
                        XCTAssertEqual(period.cap.width, field[pose.firstLetterRow][1].cap.width, accuracy: 0.001, "a letter wide, \(name)")
                        XCTAssertEqual(period.cap.maxX, plain[last][bar].cap.maxX, accuracy: 0.001, name)
                        XCTAssertEqual(field[last][bar].cap.minX, plain[last][bar].cap.minX, accuracy: 0.001, name)
                        XCTAssertGreaterThan(field[last][bar].cap.width, 2 * period.cap.width, name)
                        field[last].remove(at: bar)
                        var others = plain
                        others[last].remove(at: bar)
                        for (a, b) in zip(field.joined(), others.joined()) {
                            XCTAssertEqual(a.cap.minX, b.cap.minX, accuracy: 0.001, name)
                            XCTAssertEqual(a.cap.maxX, b.cap.maxX, accuracy: 0.001, name)
                        }
                    }
                }
            }
        }
    }

    /// The decoders read the shorter bar, and every letter where it was.
    func testDecodersReadTheShorterSpaceBar() throws {
        let decoder = SpatialDecoder(model: try model("fr"))
        let swipes = SwipeDecoder(model: try model("fr"))
        for pose in poses {
            // The page that gains the key: the letters on the 13", shifted elsewhere.
            let page: PadKeyRows.Page = pose.size == .thirteenInch ? .letters : .shifted
            let plain = try spatialKeys(.azerty, pose, page: page)
            let field = try spatialKeys(.azerty, pose, page: page, fieldPeriod: true)
            let before = try XCTUnwrap(plain.space), bar = try XCTUnwrap(field.space)
            XCTAssertEqual(field.centres, plain.centres, pose.name)
            XCTAssertEqual(field.pitch, plain.pitch, pose.name)
            XCTAssertEqual(bar.minX, before.minX, accuracy: 0.001, pose.name)
            XCTAssertEqual(bar.maxX, before.maxX - plain.pitch.width, accuracy: 0.001, pose.name)

            // « dansble »: the space bar missed upward onto « b ». Still a space on the shorter bar.
            var missed = try "dansble".map { try XCTUnwrap(field.centres[$0]) }
            missed[4].y = (field.bottomRowY + bar.midY) / 2
            XCTAssertEqual(decoder.decide(taps: missed, typed: "dansble", previous: nil, literalIsValid: false, keys: field)?.replacement,
                           "dans le", pose.name)

            for word in ["bonjour", "maison", "demain"] {
                XCTAssertEqual(swipes.decode(SwipePath.through(word, keys: field), keys: field).first?.text.lowercased(), word, pose.name)
            }
        }
    }

    // MARK: - Places

    /// The mini's keycaps against Apple's, scanned in AZERTY (`proofs/1341`, `measure.txt`).
    func testMiniMatchesApplesScan() throws {
        struct Scan {
            let pose: Pose
            let rows: [(first: CGFloat, widths: [CGFloat])]
        }
        func row(_ first: CGFloat, _ left: CGFloat?, _ letter: CGFloat, _ count: Int, _ right: CGFloat) -> (first: CGFloat, widths: [CGFloat]) {
            (first, (left.map { [$0] } ?? []) + Array(repeating: letter, count: count) + [right])
        }
        let scans = [
            Scan(pose: poses[0], rows: [row(6, nil, 54.5, 10, 81), row(19.5, nil, 54.5, 10, 67.5),
                                        row(6, 57.5, 54.5, 9, 77.5), (6, [57, 57, 57, 330, 91.5, 91.5])]),
            Scan(pose: poses[1], rows: [row(7, nil, 87.5, 10, 128), row(27.5, nil, 87.5, 10, 108),
                                        row(7, 92.5, 87.5, 9, 123), (7, [89, 89, 88.5, 527, 140, 140.5])])
        ]
        for scan in scans {
            let slots = try slots(rows(.letters, .azerty, scan.pose), scan.pose)
            for (index, expected) in scan.rows.enumerated() {
                XCTAssertEqual(slots[index].count, expected.widths.count)
                XCTAssertEqual(slots[index][0].cap.minX, expected.first, accuracy: 1, "\(scan.pose.name) row \(index + 1)")
                for (slot, width) in zip(slots[index], expected.widths) {
                    XCTAssertEqual(slot.cap.width, width, accuracy: 1, "\(scan.pose.name) row \(index + 1)")
                }
            }
        }
    }

    /// QWERTY and QWERTZ against the places Apple's mini gives VoiceOver in English and German
    /// (`proofs/` of #1354's pull request): the ends of rows 1 to 3, in cells (keycap and gap).
    /// VoiceOver's cells sit 3 pt right of the keycaps' (AZERTY's « a » reads 3 where the scan
    /// above has its keycap at 6, half a 12 pt gap in): taken off here.
    func testMiniMatchesApplesEnglishAndGerman() throws {
        struct Row { let first: CGFloat; let left: CGFloat; let right: CGFloat }
        let apple: [(LayoutType, [Row])] = [
            (.qwerty, [Row(first: 3, left: 67.5, right: 81), Row(first: 30, left: 67.5, right: 121.5), Row(first: 3, left: 67.5, right: 81)]),
            (.qwertz, [Row(first: 3, left: 60.5, right: 90.5), Row(first: 21, left: 60.5, right: 72.5), Row(first: 3, left: 60.5, right: 90.5)])
        ]
        let pose = poses[0]
        for (layout, expected) in apple {
            let slots = try slots(rows(.letters, layout, pose), pose)
            for (row, places) in zip(slots, expected) {
                let gap = pose.pad.keyGap
                XCTAssertEqual(row[0].cap.minX - gap / 2, places.first - 3, accuracy: 1.5, "\(layout)")
                XCTAssertEqual(row[0].cap.width + gap, places.left, accuracy: 1, "\(layout)")
                XCTAssertEqual(row[row.count - 1].cap.width + gap, places.right, accuracy: 1.5, "\(layout)")
            }
        }
    }

    /// The space bar is Apple's on every iPad, both ways up.
    func testSpaceBarIsApplesWidth() throws {
        let apple: [CGFloat] = [330, 527, 400, 601, 447.5, 598.5]
        for (pose, width) in zip(poses, apple) {
            let slots = try slots(rows(.letters, .azerty, pose), pose)
            XCTAssertEqual(slots[slots.count - 1][3].cap.width, width, accuracy: 1.5, pose.name)
        }
    }

    /// The 11" and 13" upright against Apple's cells (AZERTY: `proofs/1341`, `measure.txt`; the
    /// others read on iPadOS 27.2): the first and last keycap of each row above the bottom one,
    /// against a letter's.
    func testElevenAndThirteenInchMatchApplesUnits() throws {
        typealias Ends = (first: CGFloat, last: CGFloat)
        let apple: [(pose: Pose, layout: LayoutType, rows: [Ends])] = [
            (poses[2], .azerty, [(1, 1.5), (1.3, 1.2), (2, 1.5)]),
            (poses[2], .qwerty, [(1.25, 1.25), (1.55, 1.95), (2, 1.5)]),
            (poses[2], .qwertz, [(1, 1.75), (1.3, 1.45), (1.75, 2)]),
            (poses[4], .azerty, [(1, 1.54), (1.54, 1), (1.77, 0.77), (1.27, 2.27)]),
            (poses[4], .qwerty, [(1, 1.54), (1.54, 1), (1.77, 1.77), (2.27, 2.27)]),
            (poses[4], .qwertz, [(1, 1.54), (1.54, 1), (1.77, 0.77), (1.27, 2.27)])
        ]
        for (pose, layout, expected) in apple {
            let slots = try slots(rows(.letters, layout, pose), pose)
            let letter = slots[pose.firstLetterRow][1].cap.width + pose.pad.keyGap
            for (row, ends) in zip(slots, expected) {
                let name = "\(pose.name) \(layout)"
                XCTAssertEqual((row[0].cap.width + pose.pad.keyGap) / letter, ends.first, accuracy: 0.001, name)
                XCTAssertEqual((row[row.count - 1].cap.width + pose.pad.keyGap) / letter, ends.last, accuracy: 0.001, name)
            }
        }
    }

    /// Every point of the grid is one key's, the empty start of row 2 included: it types the
    /// row's first letter, as on Apple's keyboard.
    func testTouchTargetsTileTheGrid() throws {
        for pose in poses {
            for layout in LayoutType.allCases {
                for page in PadKeyRows.Page.allCases {
                    let slots = try slots(rows(page, layout, pose), pose)
                    let name = "\(pose.name) \(layout) \(page)"
                    for row in slots {
                        XCTAssertEqual(row[0].hit.minX, 0, name)
                        XCTAssertEqual(row[row.count - 1].hit.maxX, pose.width, accuracy: 0.001, name)
                        XCTAssertEqual(row[row.count - 1].cap.maxX, pose.width - pose.pad.sideInset, accuracy: 0.001, name)
                        for (a, b) in zip(row, row.dropFirst()) {
                            XCTAssertEqual(a.hit.maxX, b.hit.minX, accuracy: 0.001, name)
                            XCTAssertEqual(b.cap.minX - a.cap.maxX, pose.pad.keyGap, accuracy: 0.001, name)
                        }
                        for slot in row {
                            XCTAssertGreaterThan(slot.cap.width, 30, name)
                            XCTAssertTrue(slot.hit.insetBy(dx: -0.001, dy: -0.001).contains(slot.cap), name)
                        }
                    }
                    if pose.size == .mini {
                        XCTAssertGreaterThan(slots[1][0].cap.minX, slots[0][0].cap.minX, name)
                    }
                }
            }
        }
    }

    /// Without the iPad's flag, which is every iPhone, a short row still fills the width.
    func testRowsFillTheWidthWithoutTheFlag() throws {
        let plane = KeyPlaneGeometry.apple(.standard, .portrait)
        let slots = try XCTUnwrap(plane.layout(rows: [[1, 1], [1], [1, 1], [1, 1]], width: 402, height: 216))
        XCTAssertEqual(slots[1][0].cap.minX, plane.sideInset, accuracy: 0.001)
        XCTAssertEqual(slots[1][0].cap.maxX, 402 - plane.sideInset, accuracy: 0.001)
    }

    // MARK: - Spatial autocorrect

    /// Each letter's centre is its visible keycap's, one letter apart, on every iPad.
    func testDecoderReadsTheLettersWhereTheyAreDrawn() throws {
        for pose in poses {
            for (layout, letters) in [(LayoutType.azerty, 26), (.qwerty, 26), (.qwertz, 30)] {
                let keys = try spatialKeys(layout, pose)
                let page = rows(.letters, layout, pose)
                let slots = try slots(page, pose)
                // The 13" has ß in its number row, as a two-symbol key: not one of the plane's letters.
                let paired = pose.size == .thirteenInch && layout == .qwertz ? 1 : 0
                XCTAssertEqual(keys.centres.count, letters - paired, "\(pose.name) \(layout)")
                for (row, rowSlots) in zip(page, slots) {
                    for (key, slot) in zip(row, rowSlots) {
                        guard case .character(let character) = key.kind, let centre = keys.centres[Character(character)] else { continue }
                        XCTAssertEqual(centre.x, slot.cap.midX, accuracy: 0.001)
                        XCTAssertEqual(centre.y, slot.cap.midY, accuracy: 0.001)
                    }
                }
                // Past tab, the row's first letters.
                let row = slots[pose.firstLetterRow]
                XCTAssertEqual(keys.pitch.width, row[2].cap.minX - row[1].cap.minX, accuracy: 0.001)
                XCTAssertEqual(keys.space, slots[slots.count - 1][3].cap)
            }
        }
    }

    /// The number row's « é è ç à » and row 3's « ù » are not letters of the plane: a tap there
    /// is read on the base letter's key, and « été » typed on them is left alone.
    func testAccentedNumberRowTapsReadOnTheirBaseLetter() throws {
        let decoder = SpatialDecoder(model: try model("fr"))
        for pose in poses where pose.size == .thirteenInch {
            let keys = try spatialKeys(.azerty, pose)
            let slots = try slots(rows(.letters, .azerty, pose), pose)
            let eAcute = CGPoint(x: slots[0][2].cap.midX, y: slots[0][2].cap.midY)
            XCTAssertNil(keys.centres["é"])
            XCTAssertEqual(keys.tap("é", at: eAcute), keys.centres["e"])
            XCTAssertEqual(keys.tap("À", at: eAcute), keys.centres["a"])
            XCTAssertEqual(keys.tap("e", at: eAcute), eAcute, "a letter with a key stays where it landed")
            XCTAssertEqual(keys.tap("2", at: eAcute), eAcute)
            XCTAssertNil(keys.tap("é", at: nil))

            let t = try XCTUnwrap(keys.centres["t"])
            let taps = [("é", eAcute), ("t", t), ("é", eAcute)].compactMap { keys.tap($0.0, at: $0.1) }
            let decision = try XCTUnwrap(decoder.decide(taps: taps, typed: "été", previous: nil, literalIsValid: true, keys: keys))
            XCTAssertNil(decision.replacement, pose.name)
        }
        // German ü has a key of its own; the number row's ß is read on « s ».
        let german = try spatialKeys(.qwertz, poses[4])
        let point = CGPoint(x: 1, y: 1)
        XCTAssertEqual(german.tap("ü", at: point), point)
        XCTAssertEqual(german.tap("ß", at: point), german.centres["s"])
    }

    /// The typing that worked before the move (`KeyPlanePadTests`), on the new grid: a low tap
    /// on a row 1 key keeps its word, and a slip onto the next key is still corrected.
    func testFrenchTypingOnTheNewGrid() throws {
        let decoder = SpatialDecoder(model: try model("fr"))
        for pose in poses {
            let keys = try spatialKeys(.azerty, pose)
            func taps(_ word: String) throws -> [CGPoint] { try word.map { try XCTUnwrap(keys.centres[$0]) } }

            var low = try taps("port")
            low[0].y += pose.pad.keyHeight * 0.4
            let port = try XCTUnwrap(decoder.decide(taps: low, typed: "port", previous: nil, literalIsValid: true, keys: keys))
            XCTAssertNil(port.replacement, "\(pose.name): a low « p » must stay « port », not « mort »")

            // « bonjoir »: the « u » tapped just past its border with « i ».
            var slip = try taps("bonjour")
            slip[5].x += keys.pitch.width * 0.55
            let bonjour = try XCTUnwrap(decoder.decide(taps: slip, typed: "bonjoir", previous: nil, literalIsValid: false, keys: keys))
            XCTAssertEqual(bonjour.replacement, "bonjour", pose.name)
        }
    }

    // MARK: - Swipe typing

    func testSwipesReadOnTheNewGrid() throws {
        let words: [(language: String, list: [String])] = [
            ("fr", ["bonjour", "merci", "demain", "maison"]),
            ("en", ["hello", "people", "because", "keyboard"]),
            ("de", ["heute", "morgen", "danke", "straße"])
        ]
        let layouts: [String: LayoutType] = ["fr": .azerty, "en": .qwerty, "de": .qwertz]
        for (language, list) in words {
            let layout = try XCTUnwrap(layouts[language])
            let decoder = SwipeDecoder(model: try model(language))
            for pose in poses {
                let keys = try spatialKeys(layout, pose)
                for word in list {
                    let path = SwipePath.through(word, keys: keys)
                    XCTAssertEqual(decoder.decode(path, keys: keys).first?.text.lowercased(), word, "\(pose.name) \(language)")
                }
            }
        }
    }

    // MARK: - Slides and flicks

    /// What a one-finger move types, stepped as `GiellaKeyboardView.touchesMoved` reads it: the
    /// flick, then the border cushion, then the key under the finger.
    private func typed(
        from start: CGPoint, by move: CGVector, on rows: [[PadKey]], _ slots: [[KeyPlaneSlot]]
    ) throws -> String {
        func path(at point: CGPoint) -> IndexPath? {
            for (section, row) in slots.enumerated() {
                if let item = row.firstIndex(where: { $0.hit.contains(point) }) { return IndexPath(indexes: [section, item]) }
            }
            return nil
        }
        var key = try XCTUnwrap(path(at: start)), landing = start, slid = false, flick: CGFloat = 0
        for step in 1...30 {
            let point = CGPoint(x: start.x + move.dx * CGFloat(step) / 30, y: start.y + move.dy * CGFloat(step) / 30)
            flick = 0
            if case .pair = rows[key[0]][key[1]].kind, !slid,
               let progress = TwoSymbolFlick.progress(from: landing, to: point) {
                flick = progress
                continue
            }
            if KeyBorderCushion.holds(slots[key[0]][key[1]].hit, at: point) { continue }
            let under = try XCTUnwrap(path(at: point))
            slid = slid || under != key
            key = under
            landing = point
        }
        switch rows[key[0]][key[1]].kind {
        case .pair(let lower, let upper): return flick > 0.5 ? upper : lower
        case .character(let character): return character
        case .accent: return "accent"
        default: return "other"
        }
    }

    /// A slide sideways corrects a two-symbol key as it does any other key, a diagonal one
    /// included, and a flick down still types the upper symbol of the key it started on.
    func testOnlyAFlickDownKeepsATwoSymbolKey() throws {
        for pose in poses {
            let rows = rows(.letters, .azerty, pose), slots = try slots(rows, pose)
            func centre(_ kind: PadKey.Kind) throws -> CGPoint {
                for (section, row) in rows.enumerated() {
                    if let item = row.firstIndex(where: { $0.kind == kind }) {
                        let cap = slots[section][item].cap
                        return CGPoint(x: cap.midX, y: cap.midY)
                    }
                }
                throw XCTSkip("no \(kind)")
            }
            // The key after « , » is « . » on four rows and « ; » on the 13", and the one before
            // it the accent key or « n ».
            let isFull = pose.size == .thirteenInch
            let next = isFull ? (lower: ";", upper: ".") : (lower: ".", upper: "'")
            let before = isFull ? "n" : "accent"
            let comma = try centre(.pair(lower: ",", upper: "?")), second = try centre(.pair(lower: next.lower, upper: next.upper))
            let plain = try centre(isFull ? .character("n") : .accent), pitch = second.x - comma.x
            func check(_ start: CGPoint, _ dx: CGFloat, _ dy: CGFloat, _ expected: String, line: UInt = #line) throws {
                XCTAssertEqual(try typed(from: start, by: CGVector(dx: dx, dy: dy), on: rows, slots), expected, pose.name, line: line)
            }
            // Sideways, both ways, and with the finger dropping on the way.
            try check(second, -pitch, 0, ",")
            try check(comma, pitch, 0, next.lower)
            try check(second, -pitch, 20, ",")
            try check(comma, pitch, 20, next.lower)
            // From and to an ordinary key.
            try check(comma, -pitch, 0, before)
            try check(plain, pitch, 0, ",")
            try check(plain, pitch, 20, ",")
            // Down, straight and a little askew, and a tap that drifts.
            try check(second, 0, 24, next.upper)
            try check(comma, 0, 24, "?")
            try check(comma, 10, 24, "?")
            try check(second, 0, 60, next.upper)
            try check(second, 0, 0, next.lower)
            try check(second, 3, 5, next.lower)
            try check(second, 0, 15, next.lower)
        }
    }

    func testTheFlickReadsDownOnly() {
        func progress(_ dx: CGFloat, _ dy: CGFloat) -> CGFloat? {
            TwoSymbolFlick.progress(from: CGPoint(x: 100, y: 100), to: CGPoint(x: 100 + dx, y: 100 + dy))
        }
        XCTAssertNil(progress(0, 0))
        XCTAssertNil(progress(-60, 0))
        XCTAssertNil(progress(0, -40))
        XCTAssertNil(progress(-30, 25))
        XCTAssertNil(progress(0, 6))
        XCTAssertEqual(progress(0, 18), 0.5)
        XCTAssertEqual(progress(12, 30), 1)
        XCTAssertEqual(progress(0, 200), 1)
    }
}
