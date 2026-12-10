// DictusCore/Sources/DictusCore/FieldPeriodKey.swift
// The « . » key next to the space bar in URL, e-mail and web search fields (#1148).

import Foundation

/// A « . » key right of the space bar, in the fields that type addresses, as Apple's keyboard
/// has one there (#1148). Behind an Experiments switch, off by default.
///
/// What Apple does, measured on the iOS 27.2 simulator (French AZERTY and English QWERTY give
/// the same rows; widths are keycaps in points on a 402 pt screen):
///
/// | Field | Apple's bottom row |
/// |---|---|
/// | text | `123` 93 · space 191 · return 93 |
/// | URL | `123` 93 · `.` 60 · `/` 60 · `.fr` 60 · return 93, no space bar |
/// | e-mail | `123` 93 · space 93 · `@` 43 · `.` 43 · return 93 |
/// | web search | `123` 93 · space 182 · `.` 33 · Go 63 |
///
/// WHY only the « . » and not Apple's whole row: Pierre's decision on 2026-12-10 — the key the
/// feedback asked for, in the fields where Apple has it, and nowhere else. The URL row keeps
/// its space bar, as Hex's does (anomalyco/hex, branch `dev`, MIT:
/// `ios/HEXShared/FullKeyboard/KeyboardFieldKind.swift`, `keysRightOfSpace`).
///
/// WHY the key comes out of the space bar's right end: the left end is where #877 aligned it
/// with Apple's, and return keeps its frame. One unit taken from 5.5 leaves the bar 4.5 units,
/// about 181 pt on that screen, against the 188 pt slot of Apple's web search bar; the key's
/// unit (about 40 pt) is Apple's web search « . » slot (39 pt).
public enum FieldPeriodKey {

    /// The key's width, in the bottom row's units (a row is 10).
    public static let unitWidth = 1.0

    /// The narrowest space bar the key may leave, in units: below it the key is not added.
    /// Never reached on an iPhone (4.5 units, or 3 with the globe key); an iPad with the globe
    /// and the hide key (#934) is left exactly 2. The rule is Hex's
    /// (`KeyboardLayout+CommaPeriod.swift`, `spaceBar`: no key where the bar would not keep
    /// a letter-wide space), with Dictus's own floor of two letters.
    public static let minimumSpaceWidth = 2.0

    /// The fields that get the key: the ones where Apple's keyboard has a « . » next to the
    /// bottom row's space bar, or in place of it (URL).
    public static func isField(_ kind: HostFieldPolicy.KeyboardKind) -> Bool {
        switch kind {
        case .url, .email, .webSearch:
            return true
        case .standard, .asciiCapable, .twitter, .numeric, .phone, .namePhone:
            return false
        }
    }

    /// Whether the bottom row carries the key: the switch is on and the field is one of
    /// `isField`'s. Anything else keeps today's row.
    public static func isShown(in kind: HostFieldPolicy.KeyboardKind, switchOn: Bool) -> Bool {
        switchOn && isField(kind)
    }

    /// The space bar's width once the key is taken out of it, or nil when that would leave
    /// less than `minimumSpaceWidth`.
    public static func spaceWidth(carving space: Double) -> Double? {
        let remaining = space - unitWidth
        return remaining >= minimumSpaceWidth ? remaining : nil
    }
}
