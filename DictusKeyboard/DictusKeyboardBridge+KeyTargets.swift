// DictusKeyboard/DictusKeyboardBridge+KeyTargets.swift
// Key-target resizing (#949): installs the key picker on the keyboard view, for every
// language that ships a dictionary. Always on, with no switch (Pierre, 2026-12-18).
import DictusCore
import UIKit

/// The picker requests of the keyboard process: a newer request (the language changed) makes
/// one still loading stale, so its completion installs nothing. Main thread only.
private var keyTargetRequests = KeyTargetLoadGate()

extension DictusKeyboardBridge {

    /// Gives the keyboard view the key-target picker of the active language. Called for every
    /// new keyboard view and at every appearance, which is when a language changed in the app
    /// can first be seen; never per tap.
    ///
    /// For a language that ships no dictionary the view holds no picker: its hit test is the
    /// plain one.
    func refreshKeyTargets(trigger: String) {
        guard let view = keyboardView else { return }
        let language = SupportedLanguage.active
        if view.keyTargetPicker?.language == language { return }
        // Never the previous language's letters while this one's prior is built.
        view.keyTargetPicker = nil
        let ticket = keyTargetRequests.begin()
        KeyTargetPriors.prior(for: language) { [weak self, weak view] prior in
            // A refresh that asked again since: this load is stale.
            guard keyTargetRequests.isCurrent(ticket), let self, let view, self.keyboardView === view,
                  SupportedLanguage.active == language else { return }
            #if DEBUG
            AutocorrectDebugLog.keyTargetsConfigured(
                on: prior != nil, language: language.rawValue, reason: "\(trigger):\(prior == nil ? "noDictionary" : "on")"
            )
            #endif
            guard let prior else { return }
            view.keyTargetPicker = KeyTargetPicker(
                language: language,
                model: KeyTargetModel(prior: prior),
                contextBefore: { [weak self] in self?.controller?.textDocumentProxy.documentContextBeforeInput }
            )
        }
    }
}
