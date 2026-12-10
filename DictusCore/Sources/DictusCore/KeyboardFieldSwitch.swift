// DictusCore/Sources/DictusCore/KeyboardFieldSwitch.swift
// Whether the keyboard, still on screen, is now typing into another text field (#1222).
import Foundation

/// Tells a move to another text field, with the keyboard up, from everything else that
/// happens to the field the keyboard types into (#1222).
///
/// With the 123 page on screen, tapping another field keeps the keyboard up: iOS sends no
/// new appearance, only `textDidChange` / `selectionDidChange`, so #889's reset never ran
/// and Dictus stayed on 123 where Apple's keyboard goes back to the letters (measured 4/4
/// on the iPhone Duo simulator during #1213).
///
/// The signal is the proxy's `documentIdentifier`, as Hex does it (anomalyco/hex, MIT,
/// `ios/HEXShared/FullKeyboard/Engine/FullKeyboardEngine+Field.swift`, `didSwitchField`, at
/// `d012fbc4`): a field change is a known document followed by another known document. A
/// document that reads nil (no host session yet) is never a change; the first one known after
/// it is adopted as the baseline, as Hex's `adoptLazyDocumentIdentifierIfNeeded` does.
///
/// WHY not the input traits, which Hex also compares (its keyboard type route): Dictus reads
/// traits that move inside one field (#1004, a host turning autocorrection off while a mention
/// is typed), so a trait change would send a user typing on 123 back to the letters mid-field.
///
/// WHY a rotation never counts: the controller takes the document it appears in as the new
/// baseline at every appearance, a re-presentation (#1200) included, and a size transition
/// does not change the field. A real appearance opens on the letters anyway (#889).
public struct KeyboardFieldSwitch: Sendable, Equatable {

    /// The document the keyboard was last seen typing into, nil while none is known.
    public private(set) var document: String?

    public init() {}

    /// The keyboard appeared, a re-presentation included: `document` is the field it appears
    /// in, nil when the host does not tell it yet. Never a field change.
    public mutating func appeared(in document: String?) {
        self.document = document
    }

    /// The host's text or caret changed. Returns true when the keyboard is now in another
    /// known document than the last known one.
    public mutating func hostChanged(document current: String?) -> Bool {
        guard let current else { return false }
        defer { document = current }
        guard let previous = document else { return false }
        return previous != current
    }
}

/// Something that can take the keyboard off the page it is on (123, `#+=`, caps lock).
public enum KeyboardPageEvent: Equatable, Sendable {
    /// The key grid is rebuilt, or the keyboard appears (#982, #1200): `KeyboardRebuild`'s rule.
    case rebuild(KeyboardRebuild)
    /// The keyboard, still up, now types into another text field (`KeyboardFieldSwitch`).
    case fieldSwitched

    /// Whether the page on screen survives this event.
    ///
    /// - Parameter lettersOnFieldSwitch: the Experiments switch « Letters when switching
    ///   fields » as it acts (`KeyboardFeatureSettings.isLettersOnFieldSwitchEffective`).
    ///   Off, a field change keeps the page, as on develop; it changes no rebuild's answer.
    public func keepsPage(lettersOnFieldSwitch: Bool) -> Bool {
        switch self {
        case .rebuild(let rebuild): return rebuild.keepsPage
        case .fieldSwitched: return !lettersOnFieldSwitch
        }
    }
}
