// DictusCore/Sources/DictusCore/PasteOfferMoment.swift
// When the keyboard re-reads the clipboard for the toolbar's Paste offer (#634, #1285).
import Foundation

/// A moment at which the keyboard re-checks the Paste offer, beyond the ones that are
/// SwiftUI reactions (`onAppear`, visibility, the suggestion row going empty, a copy in
/// this process, the offer's expiry), which always check.
///
/// ### Why two moments come from the view controller (#1285)
///
/// `KeyboardRootView.onAppear` runs **before** `KeyboardViewController.viewWillAppear`
/// wires `KeyboardState.controller` (#134), so its check reads either no controller,
/// hence no Full Access, or the controller being left. A cold appearance was rescued by
/// `isKeyboardVisible` flipping to true; an app switch hands ownership from one
/// controller to the next without the flag ever going false, so it was not. And a field
/// switch reached the offer only as a document change, which skips a clipboard it has
/// already seen. Either way the pill waited for a keystroke.
///
/// Lives in DictusCore so the rule is tested; the keyboard extension has no test bundle.
public enum PasteOfferMoment: Equatable, Sendable {

    /// `viewWillAppear` has wired the controller: Full Access can be read for real. Also
    /// a re-presentation in the same field (a turn, #1200).
    case controllerAttached

    /// The host now edits another field (`KeyboardFieldSwitch`, #1222).
    case fieldEntered

    /// A keystroke or a caret move (`dictusHostDocumentDidChange`).
    case documentChanged

    /// Whether the moment checks even when the clipboard's change count has not moved
    /// since the last check.
    ///
    /// The per-keystroke check must not: it runs on every key, and the count alone
    /// tells it nothing new happened. The other two must: the count is shared through
    /// the App Group, so "already seen" may describe what another keyboard, or this one
    /// before it could read Full Access, saw — not what this toolbar is showing.
    public var checksUnmovedClipboard: Bool {
        switch self {
        case .controllerAttached, .fieldEntered: return true
        case .documentChanged: return false
        }
    }

    /// Whether the suggestion row still describes the document after this moment.
    ///
    /// Not after a field entry: the row was computed for the word being typed in the
    /// field the user left. Kept, it outranks Paste in `ToolbarCentreSlot` and hides a
    /// recent copy in a field it says nothing about, until a keystroke recomputes it —
    /// the "press delete once" of #1285. The slot's order is unchanged: suggestions for
    /// what the user is typing here still win.
    public var keepsSuggestions: Bool {
        switch self {
        case .fieldEntered: return false
        case .controllerAttached, .documentChanged: return true
        }
    }
}
