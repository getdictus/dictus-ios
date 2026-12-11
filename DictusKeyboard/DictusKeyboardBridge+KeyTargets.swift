// DictusKeyboard/DictusKeyboardBridge+KeyTargets.swift
// Key-target resizing (#949): installs the key picker on the keyboard view when its
// Experiments switch acts, and removes it otherwise.
import DictusCore
import UIKit

extension DictusKeyboardBridge {

    /// Gives the keyboard view a key-target picker when the feature acts, and takes it away
    /// otherwise. Called for every new keyboard view and at every appearance, which is when
    /// a switch changed in the app can first be seen; never per tap.
    ///
    /// Off (its default), in the App Store build (`ExperimentsMenu`: its default, whatever is
    /// stored), or for a language that ships no dictionary, the view holds no picker: its hit
    /// test is exactly develop's.
    func refreshKeyTargets(trigger: String) {
        guard let view = keyboardView else { return }
        let language = SupportedLanguage.active
        guard KeyboardFeatureSettings.forKeyboard().isKeyTargetsEffective else {
            if view.keyTargetPicker != nil { view.keyTargetPicker = nil }
            KeyTargetPriors.release()
            #if DEBUG
            AutocorrectDebugLog.keyTargetsConfigured(on: false, language: language.rawValue, reason: "\(trigger):off")
            #endif
            return
        }
        if view.keyTargetPicker?.language == language { return }
        // Never the previous language's letters while this one's prior is built.
        view.keyTargetPicker = nil
        KeyTargetPriors.prior(for: language) { [weak self, weak view] prior in
            guard let self, let view, self.keyboardView === view, SupportedLanguage.active == language else { return }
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
