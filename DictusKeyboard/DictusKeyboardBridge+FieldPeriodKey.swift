// DictusKeyboard/DictusKeyboardBridge+FieldPeriodKey.swift
// The « . » key next to the space bar in URL, e-mail and web search fields (#1148).

import Foundation
import DictusCore

// MARK: - Field period key (#1148)

extension DictusKeyboardBridge {

    /// Puts the « . » key next to the space bar, or takes it away, for the field the last
    /// host reading saw (`FieldPeriodKey.isShown`): URL, e-mail and web search, with the
    /// Experiments switch on. Anything else keeps the row as it was built.
    ///
    /// Called from `refreshHostPolicy` (appearance, `textDidChange`, `selectionDidChange`:
    /// another field can take the focus under the keyboard) and from `refreshExperiments`
    /// (each appearance, and each new view the controller builds, which starts without the
    /// key). The view changes only when the answer moved, in place, without the rebuild that
    /// writes the declared height (`GiellaKeyboardView.replaceDefinitionInPlace`, #166).
    func refreshFieldPeriodKey() {
        guard let view = keyboardView else { return }
        let field = suggestionState?.lastHostReading?.traits.keyboard ?? .standard
        let shown = FieldPeriodKey.isShown(in: field, switchOn: fieldPeriodKeySwitchOn)
        guard shown != KeyboardLayouts.hasFieldPeriodKey(view.definition) else { return }
        let swapped = view.replaceDefinitionInPlace(KeyboardLayouts.withFieldPeriodKey(shown, in: view.definition))
        // Field kind and outcome only, never the field's text.
        PersistentLog.log(.diagnosticProbe(
            component: "DictusKeyboardBridge",
            instanceID: "0",
            action: "fieldPeriodKey",
            details: "shown=\(shown) field=\(field.rawValue) swapped=\(swapped)"
        ))
    }
}
