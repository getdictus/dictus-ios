// DictusCore/Sources/DictusCore/PadKeyRows.swift
// The rows of keys on a docked iPad keyboard, as Apple's iPad mini draws them (#1354, K4a of
// docs/research/ipad-keyboard/README.md).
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
        /// two-symbol key still types its lower symbol, so « , » needs no shift.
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

    // MARK: - Widths, in letter keys (mini, both ways up, within half a point)

    private struct Widths {
        /// Delete, at the end of row 1.
        let delete: CGFloat
        /// How far in row 2 starts.
        let indent: CGFloat
        let leftShift: CGFloat
    }

    private static func widths(_ layout: LayoutType) -> Widths {
        switch layout {
        case .azerty: return Widths(delete: 1.4, indent: 0.2, leftShift: 1.05)
        case .qwerty: return Widths(delete: 1.2, indent: 0.4, leftShift: 1)
        case .qwertz: return Widths(delete: 1.5, indent: 0.3, leftShift: 1)
        }
    }

    // MARK: - Rows

    /// The four rows of `page`.
    ///
    /// Every row but the second is as wide as the first. Row 2 is narrower by its indent:
    /// `KeyPlaneGeometry.layout(indentsShortRows:)` sets it in and gives the indent's touches
    /// to the row's first key, so no key stands for the empty space.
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
        let keys = characters(page, layout: layout)
        let widths = widths(layout)
        let total = CGFloat(keys.top.count) + widths.delete
        let flank: PadKey.Kind = page == .numbers || page == .symbols ? .symbolsSwitch : .shift
        var bottom = bottomRow(size, orientation, needsGlobe: needsGlobe, total: total)
        if fieldPeriod, !keys.bottom.contains(where: \.typesPeriodOnTap) { bottom = withPeriod(bottom) }
        return [
            keys.top + [PadKey(.delete, units: widths.delete)],
            keys.middle + [PadKey(.returnKey, units: total - widths.indent - CGFloat(keys.middle.count))],
            [PadKey(flank, units: widths.leftShift)] + keys.bottom
                + [PadKey(flank, units: total - widths.leftShift - CGFloat(keys.bottom.count))],
            bottom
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
    /// WHY this row follows the iPad where the others are the mini's: Apple's 11" and 13" rows
    /// have more keys (tab, caps lock, a number row: K4b), but the bottom one has the same six.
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

    /// What a held symbol key offers on these rows, by the symbol a tap types.
    ///
    /// The iPhone's `#+=` page has a « · » key (« étudiant·es », Catalan « l·l »); Apple's iPad
    /// pages have none, so Dictus holds it on « - ». WHY « - »: it is on the `.?123` page of
    /// all three layouts, one tap from the letters, and types a single symbol, so no flick is
    /// on it. « • » is missing from QWERTY, and « § » is not on the same page everywhere.
    public static let symbolHolds: [String: [String]] = ["-": ["\u{00B7}"]]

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
}
