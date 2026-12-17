// DictusCore/Sources/DictusCore/SuggestionRowField.swift
// Which field the suggestion row was computed in, so a row from another field is dropped (#1285).
import Foundation

/// The field the suggestion row describes, so the keyboard can drop a row computed in
/// another field before it hides the Paste pill (#1285, `PasteOfferMoment.keepsSuggestions`).
///
/// WHY not `KeyboardFieldSwitch`: that one takes the field of every appearance as its new
/// baseline, because an appearance opens on the letters anyway (#889). Its baseline is
/// therefore already field B when the keyboard appears there after showing suggestions in
/// field A, and no later callback can tell the row is A's. This baseline survives
/// appearances, and a document the host does not tell yet (nil) never erases it, so the
/// first known field after one is still compared with the row's.
///
/// The keyboard keeps one per process, as `SuggestionState.shared` is: a row typed through
/// one controller is still on screen when another controller appears in the next app.
///
/// A turn re-presents the keyboard in the same field (#1200): same document, row kept.
public struct SuggestionRowField: Sendable, Equatable {

    /// The last field the keyboard was known to type into, nil until one is known.
    public private(set) var document: String?

    public init() {}

    /// The keyboard now types into `current`, nil when the host does not tell it yet.
    /// Returns true when the row was computed in another known field, so it describes
    /// nothing here and must go.
    public mutating func entered(_ current: String?) -> Bool {
        guard let current else { return false }
        defer { document = current }
        guard let previous = document else { return false }
        return previous != current
    }
}
