// DictusKeyboard/TextPrediction/AppleDictionaryAutocorrect.swift
//
// Apple's dictionary in English (#1102): the keyboard's side of DictusCore's
// `AppleDictionaryWords`, after Hex (github.com/anomalyco/hex, `dev` at 2f8c3b70, MIT,
// Copyright (c) 2026 Christopher Langton), which asks `UITextChecker` what an English word
// is and which word it knows only capitalised
// (`ios/HEXShared/FullKeyboard/Autocorrect/AutocorrectEngine.swift:1215-1217`, `:1243-1264`).
// This file holds the switch as it acts, whether the host field capitalises, and the
// `UITextChecker` the rule asks.
import DictusCore
import UIKit

/// When the space bar asks Apple's dictionary about an English word its list lacks.
enum AppleDictionaryAutocorrect {
    private static let lock = NSLock()
    private static var current = AppleDictionaryWords.Conditions(
        switchOn: KeyboardFeatureSettings.Defaults.appleDictionary, hostAddsCapitals: true
    )

    /// The rule's conditions now: the Experiments switch as read at the last appearance, and
    /// the host field's capitalisation as read at the last host-policy refresh.
    ///
    /// WHY behind a lock, where `SpatialAutocorrect.isOn` is not: the bar's preview reads it
    /// on the suggestion queue while the main thread writes the host's capitalisation at
    /// every keystroke.
    static var conditions: AppleDictionaryWords.Conditions {
        lock.lock()
        defer { lock.unlock() }
        return current
    }

    /// Reads the Experiments switches "Apple's dictionary in English"
    /// (`SharedKeys.keyboardAppleDictionary`) and "Everyday words in French" (#1078,
    /// `SharedKeys.keyboardFrenchEverydayWords`, by the same rule) as they act,
    /// `KeyboardFeatureSettings.isAppleDictionaryEffective`: on a test build (Debug,
    /// TestFlight) the switch, in the App Store build off whatever the store holds. At the
    /// same moments as the spatial switch (`DictusKeyboardBridge.refreshExperiments`), for
    /// the same reason: the switch lives in the app, so an appearance is the first moment a
    /// change can be seen. Returns the value now in force.
    @discardableResult
    static func refresh(_ settings: KeyboardFeatureSettings) -> Bool {
        let isOn = settings.isAppleDictionaryEffective
        let frenchEverydayWords = settings.isFrenchEverydayWordsEffective
        lock.lock()
        current.switchOn = isOn
        current.frenchEverydayWords = frenchEverydayWords
        lock.unlock()
        return isOn
    }

    /// Whether the host field capitalises, from its `autocapitalizationType`. A field with
    /// `.none` (an address bar, a login) gets no capital the user did not type. A host that
    /// gives no type capitalises sentences, as the shift logic reads it
    /// (`DictusKeyboardBridge`, `proxy.autocapitalizationType ?? .sentences`).
    static func readHostField(_ type: UITextAutocapitalizationType?) {
        let adds = (type ?? .sentences) != .none
        lock.lock()
        current.hostAddsCapitals = adds
        lock.unlock()
    }
}

/// A `UITextChecker` in US English, as `AppleDictionaryWords` asks it. The engine's own
/// checker (`TextPredictionEngine.textChecker`), behind the engine's lock: completions use
/// it on the suggestion queue while the space bar asks here on the main thread.
struct UITextCheckerSpelling: SystemSpellChecking {
    let checker: UITextChecker
    let lock: NSLock

    /// en_US, the language #1101 measured (`out/textchecker.md`).
    static let language = "en_US"

    func isWord(_ word: String) -> Bool {
        let range = NSRange(location: 0, length: (word as NSString).length)
        lock.lock()
        defer { lock.unlock() }
        return checker.rangeOfMisspelledWord(
            in: word, range: range, startingAt: 0, wrap: false, language: Self.language
        ).location == NSNotFound
    }
}
