// DictusCore/Sources/DictusCore/PadKeyRows.swift
// The rows of keys on a docked iPad keyboard, as Apple draws them on each size: the mini's four
// rows (#1354, K4a of docs/research/ipad-keyboard/README.md), tab and caps lock on the 11", and
// the 13"'s five rows with its number row (#1355, K4b).
//
// Apple's rows were captured on the iPadOS 27.2 simulator (French: `proofs/1341`; English,
// Spanish and German: `proofs/` of #1354's pull request). Drawing the mini's rows on every
// iPad first, and an app key in the slot of Apple's dictation key, is what Hex does
// (https://github.com/anomalyco/hex, `dev`, `ios/HEXShared/FullKeyboard/KeyboardPadRows.swift`,
// MIT, Copyright (c) 2026 Christopher Langton). No Hex code is copied; the widths are measured.
import CoreGraphics

/// One key of an iPad row: what it is, and how wide.
public struct PadKey: Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        case character(String)
        /// Apple's two-symbol key: a tap types `lower`; shift, or a flick down, types `upper`.
        case pair(lower: String, upper: String)
        /// Dictus's adaptive apostrophe and accent key (French AZERTY).
        case accent
        case shift
        case delete
        case returnKey
        /// `.?123` on the letters, `ABC` on the symbols.
        case pageSwitch
        /// `#+=` on the first symbols page, `123` on the second.
        case symbolsSwitch
        case globe
        case emoji
        case space
        case hideKeyboard
        case tab
        case capsLock
        /// A place Apple gives to undo or redo, or leaves bare: no keycap, and it types nothing.
        case empty
    }

    public let kind: Kind
    /// Width in letter keys, the gap beside the key included: a letter is 1.
    public let units: CGFloat

    public init(_ kind: Kind, units: CGFloat = 1) {
        self.kind = kind
        self.units = units
    }

    /// Whether one tap types « . », with no shift and no flick.
    var typesPeriodOnTap: Bool {
        switch kind {
        case .character(let character): return character == "."
        case .pair(let lower, _): return lower == "."
        default: return false
        }
    }
}

public enum PadKeyRows {
    public enum Page: CaseIterable, Sendable {
        case letters
        /// Shift tapped: a two-symbol key is its upper symbol alone.
        case shifted
        /// Caps lock, and the capital a new sentence starts with: letters are capitals, and a
        /// two-symbol key still types its lower symbol, so « À » or « , » needs no shift.
        case capslock
        case numbers
        case symbols
    }

    /// Whether the keyboard draws these rows: an iPad, docked. The floating keyboard (under
    /// `PadKeyboardPose.floatingWidthLimit`) is the iPhone's and keeps its rows (K5). A view
    /// with no width yet counts as docked, as it does for the declared height
    /// (`PadGridHeight.isFloatingWidth`).
    ///
    /// The hardware decides, not the host's idiom: in an iPhone-only app Apple shows its full
    /// iPad keyboard too.
    public static func areUsed(device: DeviceCapabilities, keyboardWidth: CGFloat) -> Bool {
        device.isIPad && !PadGridHeight.isFloatingWidth(keyboardWidth)
    }

    // MARK: - Widths, in letter keys (both ways up, within half a point)

    private struct Widths {
        /// Tab, before the first letter of row 1; nil on the mini, which has none.
        let tab: CGFloat?
        /// Delete, at the end of row 1.
        let delete: CGFloat
        /// Caps lock on the 11"; on the mini, how far in row 2 starts.
        let rowTwoStart: CGFloat
        let leftShift: CGFloat
    }

    private static func widths(_ layout: LayoutType, size: PadKeyboardSize) -> Widths {
        switch (layout, size) {
        case (.azerty, .mini): return Widths(tab: nil, delete: 1.4, rowTwoStart: 0.2, leftShift: 1.05)
        case (.qwerty, .mini): return Widths(tab: nil, delete: 1.2, rowTwoStart: 0.4, leftShift: 1)
        case (.qwertz, .mini): return Widths(tab: nil, delete: 1.5, rowTwoStart: 0.3, leftShift: 1)
        case (.azerty, _): return Widths(tab: 1, delete: 1.5, rowTwoStart: 1.3, leftShift: 2)
        case (.qwerty, _): return Widths(tab: 1.25, delete: 1.25, rowTwoStart: 1.55, leftShift: 2)
        case (.qwertz, _): return Widths(tab: 1, delete: 1.75, rowTwoStart: 1.3, leftShift: 1.75)
        }
    }

    /// The 13" iPad's side keys: 109.5, 125.5 and 90 pt cells where a letter's is 71 pt.
    private enum Full {
        /// Tab and delete.
        static let tab: CGFloat = 1.54
        static let capsLock: CGFloat = 1.77
        /// The left shift, with a key between it and the first letter (AZERTY, QWERTZ).
        static let leftShift: CGFloat = 1.27
        /// Thirteen keys and delete: every row is this wide.
        static let total: CGFloat = 13 + tab
    }

    // MARK: - Rows

    /// How many rows the keyboard draws, on every page: four, five on the 13". The declared
    /// height is computed from it (`PadGridHeight`), so the two cannot disagree.
    public static func rowCount(_ size: PadKeyboardSize) -> Int {
        PadKeyboardGeometry.apple(size, .portrait).rowCount
    }

    /// The rows of `page`: `rowCount(size)` of them.
    ///
    /// Every row but the mini's second is as wide as the first. That one is narrower by its
    /// indent: `KeyPlaneGeometry.layout(indentsShortRows:)` sets it in and gives the indent's
    /// touches to the row's first key, so no key stands for the empty space.
    ///
    /// `fieldPeriod` is on in the fields that type addresses (`FieldPeriodKey`, #1148): a page
    /// without a « . » key to tap then gets one right of the space bar, taken from its width.
    public static func rows(
        _ page: Page,
        layout: LayoutType,
        size: PadKeyboardSize,
        orientation: KeyPlaneOrientation,
        needsGlobe: Bool,
        fieldPeriod: Bool = false
    ) -> [[PadKey]] {
        let above = size == .thirteenInch ? fullRows(page, layout: layout) : shortRows(page, layout: layout, size: size)
        let total = above[0].reduce(0) { $0 + $1.units }
        var bottom = bottomRow(size, orientation, needsGlobe: needsGlobe, total: total)
        if fieldPeriod, !above.joined().contains(where: \.typesPeriodOnTap) { bottom = withPeriod(bottom) }
        return above + [bottom]
    }

    /// The three rows above the bottom one on the mini and the 11".
    private static func shortRows(_ page: Page, layout: LayoutType, size: PadKeyboardSize) -> [[PadKey]] {
        let keys = characters(page, layout: layout)
        let widths = widths(layout, size: size)
        let total = (widths.tab ?? 0) + CGFloat(keys.top.count) + widths.delete
        let isSymbols = page == .numbers || page == .symbols
        let flank: PadKey.Kind = isSymbols ? .symbolsSwitch : .shift
        // Apple puts undo in the caps lock place of the symbol pages. A keyboard extension
        // cannot undo in the host's text, so the place stays bare there.
        let rowTwoStart = widths.tab == nil ? [] : [PadKey(isSymbols ? .empty : .capsLock, units: widths.rowTwoStart)]
        return [
            (widths.tab.map { [PadKey(.tab, units: $0)] } ?? []) + keys.top + [PadKey(.delete, units: widths.delete)],
            rowTwoStart + keys.middle
                + [PadKey(.returnKey, units: total - widths.rowTwoStart - CGFloat(keys.middle.count))],
            [PadKey(flank, units: widths.leftShift)] + keys.bottom
                + [PadKey(flank, units: total - widths.leftShift - CGFloat(keys.bottom.count))]
        ]
    }

    /// The four rows above the bottom one on the 13": the number row, then the letters with
    /// Apple's extra two-symbol keys.
    ///
    /// On AZERTY and QWERTZ return is as tall as rows 2 and 3: a return key ends each, the
    /// upper one wider, and the view draws the two as one keycap.
    private static func fullRows(_ page: Page, layout: LayoutType) -> [[PadKey]] {
        let keys = fullCharacters(page, layout: layout)
        func ending(_ row: [PadKey], with kind: PadKey.Kind) -> [PadKey] {
            row + [PadKey(kind, units: Full.total - row.reduce(0) { $0 + $1.units })]
        }
        let isSymbols = page == .numbers || page == .symbols
        let tab = PadKey(.tab, units: Full.tab)
        let rowTwo = [tab] + keys.top
        let rowThree = [PadKey(isSymbols ? .empty : .capsLock, units: Full.capsLock)] + keys.middle
        let rowFour: [PadKey]
        if isSymbols {
            // Apple's redo key and the bare place after it, then nine symbols. This page has
            // no `#+=`: every symbol is on it.
            rowFour = ending([PadKey(.empty, units: Full.leftShift + 2)] + keys.bottom, with: .empty)
        } else {
            let leftShift = Full.leftShift + CGFloat(11 - keys.bottom.count)
            rowFour = ending([PadKey(.shift, units: leftShift)] + keys.bottom, with: .shift)
        }
        return [
            ending(keys.numbers, with: .delete),
            // QWERTY's row 2 has a thirteenth key where the tall return starts elsewhere.
            keys.top.count == 13 ? rowTwo : ending(rowTwo, with: .returnKey),
            ending(rowThree, with: .returnKey),
            rowFour
        ]
    }

    /// The bottom row with a « . » key right of the space bar, as `KeyboardLayouts` puts one on
    /// the iPhone's rows: the bar gives up its width and no other key moves.
    private static func withPeriod(_ row: [PadKey]) -> [PadKey] {
        guard let index = row.firstIndex(where: { $0.kind == .space }),
              let space = FieldPeriodKey.spaceWidth(carving: Double(row[index].units)) else { return row }
        var row = row
        row[index] = PadKey(.space, units: CGFloat(space))
        row.insert(PadKey(.character("."), units: CGFloat(FieldPeriodKey.unitWidth)), at: index + 1)
        return row
    }

    /// Globe, `.?123`, emoji, space, `.?123`, hide, at the widths Apple gives this row on each
    /// iPad. Emoji takes the slot of Apple's dictation key: Dictus's microphone stays in its bar.
    ///
    /// Its six keys are the same on every iPad; only their widths differ.
    private static func bottomRow(
        _ size: PadKeyboardSize, _ orientation: KeyPlaneOrientation, needsGlobe: Bool, total: CGFloat
    ) -> [PadKey] {
        let points = bottomRowKeycaps(size, orientation)
        let gap = PadKeyboardGeometry.apple(size, orientation).keyGap
        let row = 3 * (points.small + gap) + points.space + gap + points.pageSwitch + gap + points.hide + gap
        func units(_ keycap: CGFloat) -> CGFloat { (keycap + gap) / row * total }
        let small = units(points.small)
        // iPadOS asks for a globe on every iPad. Were it not to, its slot goes to the space bar.
        return (needsGlobe ? [PadKey(.globe, units: small)] : [])
            + [PadKey(.pageSwitch, units: small),
               PadKey(.emoji, units: small),
               PadKey(.space, units: units(points.space) + (needsGlobe ? 0 : small)),
               PadKey(.pageSwitch, units: units(points.pageSwitch)),
               PadKey(.hideKeyboard, units: units(points.hide))]
    }

    struct BottomRowKeycaps {
        /// Globe, left `.?123` and dictation, the same width.
        let small: CGFloat
        let space: CGFloat
        let pageSwitch: CGFloat
        let hide: CGFloat
    }

    /// Apple's keycaps in points (docs/research/ipad-keyboard/1338-apple-audit.md, #1338).
    static func bottomRowKeycaps(_ size: PadKeyboardSize, _ orientation: KeyPlaneOrientation) -> BottomRowKeycaps {
        switch (size, orientation) {
        case (.mini, .portrait): return BottomRowKeycaps(small: 57, space: 330, pageSwitch: 91.5, hide: 91.5)
        case (.mini, .landscape): return BottomRowKeycaps(small: 89, space: 527, pageSwitch: 140, hide: 140.5)
        case (.elevenInch, .portrait): return BottomRowKeycaps(small: 59, space: 400, pageSwitch: 87.5, hide: 88)
        case (.elevenInch, .landscape): return BottomRowKeycaps(small: 80, space: 601, pageSwitch: 119.5, hide: 119.5)
        case (.thirteenInch, .portrait): return BottomRowKeycaps(small: 89, space: 447.5, pageSwitch: 138, hide: 137.5)
        case (.thirteenInch, .landscape): return BottomRowKeycaps(small: 117.5, space: 598.5, pageSwitch: 182, hide: 182.5)
        }
    }

    // MARK: - Held symbols

    /// What a held symbol key offers on every iPad, by the symbol a tap types.
    ///
    /// The iPhone's `#+=` page has a « · » key (« étudiant·es », Catalan « l·l »); Apple's iPad
    /// pages have none, so Dictus holds it on « - ». WHY « - »: it is on the `.?123` page of
    /// all three layouts, one tap from the letters, and types a single symbol, so no flick is
    /// on it. « • » is missing from QWERTY, and « § » is not on the same page everywhere.
    private static let sharedHolds: [String: [String]] = ["-": ["\u{00B7}"]]

    /// What the 13" iPad's one symbol page holds as well: the symbols the other sizes have on
    /// their two pages and that Apple's 13" page has no key for. Each is on the key it looks or
    /// reads closest to, where Apple's iPhone keyboard holds it too: « § » on « & ».
    private static let fullPageHolds: [String: [String]] = [
        "-": ["\u{00B7}", "\u{2013}", "\u{2014}"],  // · – —
        "=": ["\u{2260}"],  // ≠
        ".": ["\u{2022}"],  // •
        "?": ["\u{00BF}"],  // ¿
        "!": ["\u{00A1}"],  // ¡
        "&": ["\u{00A7}"]  // §
    ]

    /// What the key that types `symbol` offers when held, nil when it holds nothing.
    ///
    /// The 13"'s own holds are on its symbol page only: on the letters, « ? » or « . » is a
    /// key's shifted symbol, and a slow tap there has to keep typing it.
    public static func symbolHolds(_ symbol: String, size: PadKeyboardSize, onSymbolPage: Bool) -> [String]? {
        size == .thirteenInch && onSymbolPage ? fullPageHolds[symbol] : sharedHolds[symbol]
    }

    // MARK: - Characters

    private struct Characters {
        let top: [PadKey]
        let middle: [PadKey]
        let bottom: [PadKey]

        init(_ top: String, _ middle: String, _ bottom: [PadKey]) {
            self.top = PadKeyRows.keys(top)
            self.middle = PadKeyRows.keys(middle)
            self.bottom = bottom
        }
    }

    private static func keys(_ characters: String) -> [PadKey] {
        characters.map { PadKey(.character(String($0))) }
    }

    private static func pair(_ lower: String, _ upper: String) -> PadKey {
        PadKey(.pair(lower: lower, upper: upper))
    }

    /// The two-symbol keys after the last letter: `? ,` and `' .` on Apple's AZERTY, `! ,` and
    /// `? .` elsewhere. Shifted, each shows and types its upper symbol only; in caps lock both
    /// symbols stay, and a tap types the lower one.
    private static func punctuation(_ layout: LayoutType, shifted: Bool) -> [PadKey] {
        let pairs = layout == .azerty ? [(",", "?"), (".", "'")] : [(",", "!"), (".", "?")]
        return pairs.map { shifted ? PadKey(.character($0.1)) : pair($0.0, $0.1) }
    }

    private static func characters(_ page: Page, layout: LayoutType) -> Characters {
        switch page {
        case .letters, .shifted, .capslock:
            func cased(_ letters: String) -> String { page == .letters ? letters : letters.uppercased() }
            let end = punctuation(layout, shifted: page == .shifted)
            switch layout {
            case .azerty:
                return Characters(cased("azertyuiop"), cased("qsdfghjklm"),
                                  keys(cased("wxcvbn")) + [PadKey(.accent)] + end)
            case .qwerty:
                return Characters(cased("qwertyuiop"), cased("asdfghjkl"), keys(cased("zxcvbnm")) + end)
            case .qwertz:
                // Apple's German iPad row 3 ends with a ß key, which its iPhone keyboard and
                // `QWERTZLayout` do not have. Its capital is the keyboard's own, ẞ (#322).
                let rows = (page == .letters ? QWERTZLayout.lowercasedLettersRows : QWERTZLayout.lettersRows).map { $0.joined() }
                return Characters(rows[0], rows[1], keys(rows[2]) + end + keys(page == .letters ? "\u{00DF}" : "\u{1E9E}"))
            }
        case .numbers:
            let end = punctuation(layout, shifted: false)
            switch layout {
            case .azerty: return Characters("1234567890", "@#&\"€(!)-*", keys("%_+=/;:") + end)
            case .qwerty: return Characters("1234567890", "@#$&*()'\"", keys("%-+=/;:") + end)
            case .qwertz: return Characters("1234567890+", "\"§€%&/()='#", keys("—`´…@;:") + end + keys("-"))
            }
        case .symbols:
            switch layout {
            case .azerty: return Characters("1234567890", "~°[]{}^$£¥", keys("§<>|\\…•?'"))
            case .qwerty: return Characters("1234567890", "€£¥_^[]{}", keys("§|~…\\<>!?"))
            case .qwertz: return Characters("1234567890*", "$£¥¿–\\[]{}|", keys("¡<>≠•^~!?_"))
            }
        }
    }

    // MARK: - Characters of the 13" iPad

    private struct FullCharacters {
        /// Thirteen keys, the number row.
        let numbers: [PadKey]
        let top: [PadKey]
        let middle: [PadKey]
        let bottom: [PadKey]
    }

    private static func fullCharacters(_ page: Page, layout: LayoutType) -> FullCharacters {
        if page == .numbers || page == .symbols {
            // The keyboard's own currency has row 3, the other of « € » and « $ » closes row 4.
            // QWERTY's « ~ » ends its longer row 2.
            let isQwerty = layout == .qwerty
            return FullCharacters(
                numbers: keys("`1234567890<>"),
                top: keys("[]{}#%^*+=\\|" + (isQwerty ? "~" : "")),
                middle: keys(isQwerty ? "-/:;()$&@£¥" : "-/:;()€&@£¥~"),
                bottom: keys("….,?!'\"_" + (isQwerty ? "€" : "$"))
            )
        }
        /// Two-symbol keys, each written lower then upper: « é2 » types é, and 2 with shift.
        /// Caps lock capitalizes a letter and leaves a symbol, as it does on the other keys.
        func pairs(_ written: String...) -> [PadKey] {
            written.map { pair in
                let lower = String(pair.prefix(1)), upper = String(pair.suffix(1))
                if page == .shifted { return PadKey(.character(upper)) }
                return self.pair(page == .capslock ? lower.uppercased() : lower, upper)
            }
        }
        func letters(_ row: String) -> [PadKey] { keys(page == .letters ? row : row.uppercased()) }
        switch layout {
        case .azerty:
            // The adaptive accent key takes the slot of Apple's dead « ^ ¨ » key: it does that
            // key's job, and Dictus has no dead keys.
            return FullCharacters(
                numbers: pairs("@#", "&1", "é2", "\"3", "'4", "(5", "§6", "è7", "!8", "ç9", "à0", ")°", "-_"),
                top: letters("azertyuiop") + [PadKey(.accent)] + pairs("€*"),
                middle: letters("qsdfghjklm") + pairs("ù%", "`£"),
                bottom: pairs("<>") + letters("wxcvbn") + pairs(",?", ";.", ":/", "=+")
            )
        case .qwerty:
            return FullCharacters(
                numbers: pairs("`~", "1!", "2@", "3#", "4$", "5%", "6^", "7&", "8*", "9(", "0)", "-_", "=+"),
                top: letters("qwertyuiop") + pairs("[{", "]}", "\\|"),
                middle: letters("asdfghjkl") + pairs(";:", "'\""),
                bottom: letters("zxcvbnm") + pairs(",<", ".>", "/?")
            )
        case .qwertz:
            let sharpS = page == .shifted ? PadKey(.character("?")) : pair(page == .capslock ? "\u{1E9E}" : "\u{00DF}", "?")
            return FullCharacters(
                numbers: pairs("^°", "1!", "2\"", "3§", "4€", "5%", "6&", "7/", "8(", "9)", "0=") + [sharpS] + pairs("´`"),
                top: letters("qwertzuiopü") + pairs("+*"),
                middle: letters("asdfghjklöä") + pairs("#'"),
                bottom: pairs("<>") + letters("yxcvbnm") + pairs(",;", ".:", "-_")
            )
        }
    }
}
