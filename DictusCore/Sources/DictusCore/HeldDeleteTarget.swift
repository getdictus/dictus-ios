// DictusCore/Sources/DictusCore/HeldDeleteTarget.swift
// Whether a held backspace's repeat tick has anything left to delete (#419, #431).

import Foundation

/// Whether a held backspace provably has nothing left to delete, from what the host's
/// `UITextDocumentProxy` reports at the tick.
///
/// The keyboard view gives a repeat tick its haptic and its click only when this says there
/// is something to delete, and stops the repeat when it says there is not (#390, #419).
/// Apple's keyboard stops in both cases this covers: the field emptied mid-hold
/// (`docs/research/419-backspace-cadence/`) and the caret at the start of a field that
/// still holds text (`docs/research/431-backspace-offset-zero/`).
///
/// #419's rule, plus one case (#431), in this order:
///
/// 1. **A selection is a pending deletion.** Select all of a field and the selection starts
///    at offset 0, so nothing is before the caret while backspace is about to delete the
///    whole selection. A context-only rule shipped once and was reverted for exactly that
///    case (#419). `selectedText` is what tells the two apart.
/// 2. **A `nil` before-context with text shared after the caret means the caret is at the
///    start (#431).** This is what UIKit actually reports there, measured on the iOS 26.5
///    simulator in a `UITextView` and a `UITextField` holding "abc" with the caret at
///    offset 0: `documentContextBeforeInput == nil`, `documentContextAfterInput == "abc"`,
///    `hasText == true`. Never `""`. A host that answers with the text after the caret is
///    not withholding its context, so its `nil` before the caret is an answer, not silence.
///    #419's predicate returned `false` on `hasText` and let the repeat buzz on.
/// 3. **Everything else is #419's rule, verbatim:** nothing to delete only when `hasText`
///    is false and nothing is reported before the caret.
///    - An explicitly empty before-context (`""`) with `hasText == true` keeps the repeat
///      going. UIKit was never seen reporting `""` at offset 0, so #431 does not need it,
///      and a host that bounds its context to the paragraph (WebKit, rich editors, a run of
///      empty lines) could report `""` while text sits further back; stopping there would
///      cost a deletion, not just a haptic.
///    - `nil` on both sides is a host withholding its context. That is the shape a secure
///      field is expected to have (not measured: iOS never offered Dictus to a host with a
///      secure field, #419); reading its `nil` as "empty" would cost a password field the
///      feedback of a backspace that still works (#286). An empty field lands here too
///      (measured: `hasText == false`, both contexts `nil`), and so does "\nabc" with the
///      caret at offset 0, for which UIKit reports `hasText == false` and nothing on either
///      side.
///
/// Not borrowed from Hex (anomalyco/hex, branch `dev` @ 1c821a5, MIT): its held delete
/// (`KeyboardKeyPlaneView.startDeleteRepeat`, `FullKeyboardEngine.repeatDelete`) ticks and
/// clicks on every repeat without asking, so it has no rule here to reuse.
public enum HeldDeleteTarget {

    /// True when a repeat tick would delete nothing.
    ///
    /// - Parameters:
    ///   - hasText: `UIKeyInput.hasText`: whether the document holds any text the host
    ///     admits to, before or after the caret.
    ///   - selectedText: `UITextDocumentProxy.selectedText`; nil or empty when nothing is
    ///     selected.
    ///   - contextBeforeInput: `UITextDocumentProxy.documentContextBeforeInput`, kept as
    ///     the optional the host gave: nil and `""` are different answers.
    ///   - contextAfterInput: `UITextDocumentProxy.documentContextAfterInput`, which is what
    ///     says whether a `nil` before the caret is withheld or simply nothing. Read only
    ///     when the before-context is `nil`.
    public static func hasNothingToDelete(
        hasText: Bool,
        selectedText: String?,
        contextBeforeInput: String?,
        contextAfterInput: String?
    ) -> Bool {
        guard (selectedText ?? "").isEmpty else { return false }
        // #431: the host shares the text after the caret and reports nothing before it.
        if contextBeforeInput == nil, let contextAfterInput, !contextAfterInput.isEmpty {
            return true
        }
        // #419, unchanged.
        return !hasText && (contextBeforeInput ?? "").isEmpty
    }
}
