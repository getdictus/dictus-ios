// DictusKeyboard/TextPrediction/ContractionChoice.swift
//
// English contractions from the word pairs (#1104): Hex's context choice (github.com/
// anomalyco/hex, `dev` 2f8c3b70, MIT, Copyright (c) 2026 Christopher Langton,
// `ios/HEXShared/FullKeyboard/Autocorrect/AutocorrectEngine.swift:1266-1383`), ported in
// DictusCore's `EnglishContextChoice`. This file is the keyboard's side of it: the switch as
// it acts, the English model, and the step the space bar runs after the engine has decided.
import DictusCore
import Foundation

/// Whether the space bar chooses English contractions from the word pairs.
enum ContractionChoice {
    /// The Experiments page's switch (`SharedKeys.keyboardEnglishContractions`) as it acts,
    /// `KeyboardFeatureSettings.isEnglishContractionsEffective`: on a test build only, off in
    /// the App Store build whatever the store holds. Off, nothing here runs and the keyboard
    /// is develop's.
    ///
    /// WHY a value set at each appearance (`refresh`), as `SpatialAutocorrect.isOn`: the
    /// switch lives in the app, so an appearance is the first moment a change can be seen.
    ///
    /// The Debug app's launch argument `-DictusDebugEnglishContractions YES` (or `NO`)
    /// writes the same switch (`DictusApp.applyKeyboardDebugArgument`).
    ///
    /// Main thread only, except for the bench, which sets it once before replaying.
    static var isOn = KeyboardFeatureSettings.Defaults.englishContractions

    /// Reads the switch from `settings`. Returns the value now in force.
    @discardableResult
    static func refresh(_ settings: KeyboardFeatureSettings) -> Bool {
        isOn = settings.isEnglishContractionsEffective
        return isOn
    }

    /// The English typing model (`en.hextm`), mapped on first use, the one the spatial
    /// decoder and swipe typing read (`SpatialAutocorrect.decoder(for:)`): one mapping,
    /// whichever asks first. Read-only clean pages; only the rows looked up become resident.
    static var englishModel: SpatialDecoderModel? {
        guard let model = SpatialAutocorrect.decoder(for: SupportedLanguage.english.rawValue)?.model,
              model.language == SupportedLanguage.english.rawValue else { return nil }
        return model
    }
}

extension TextPredictionEngine {
    /// `proposal`, the engine's decision for `word` on the space bar, with the English context
    /// choice applied where it keeps the word (`EnglishContextChoice.applied`, DictusCore):
    /// `wont` -> `won't`, `its raining` -> `it's raining` when the word before says so. In this
    /// engine's language: a French, Spanish or German engine returns `proposal` itself.
    ///
    /// `context` is the document before the cursor, ending with `word`. `hostAddsCapitals`:
    /// the field capitalises; where it does not, "id" becomes "i'd".
    func contractionChoice(
        applyingTo proposal: CorrectionProposal?,
        for word: String,
        context: String,
        isAtSentenceStart: Bool,
        hostAddsCapitals: Bool
    ) -> CorrectionProposal? {
        let language = SupportedLanguage(rawValue: languageCode)
        guard ContractionChoice.isOn, language == .english else { return proposal }
        let chosen = EnglishContextChoice.applied(
            to: proposal, typed: word, context: context, isAtSentenceStart: isAtSentenceStart,
            scope: contractionScope(hostAddsCapitals: hostAddsCapitals)
        )
        #if DEBUG
        if chosen != proposal, let written = chosen?.autocorrection?.correction {
            AutocorrectDebugLog.autocorrectDecision(original: word, corrected: written, branch: "context-choice",
                                                    prevWord: nil)
        }
        #endif
        return chosen
    }

    /// The word before `word` revised now that `word` follows it ("well see" -> "we'll see"),
    /// or nil. English only, with the switch on; see `EnglishContextChoice.revision`.
    func contractionRevision(
        context: String, word: String, anchor: String?, hostAddsCapitals: Bool
    ) -> EnglishContextChoice.Revision? {
        // In this engine's language first: a French keyboard never maps the English model.
        guard ContractionChoice.isOn, SupportedLanguage(rawValue: languageCode) == .english else { return nil }
        return EnglishContextChoice.revision(
            context: context, word: word, anchor: anchor, scope: contractionScope(hostAddsCapitals: hostAddsCapitals)
        )
    }

    /// This engine's language, the switch on, the field, the English model, and what the choice
    /// may change: never a word the user taught (ADR 0004), nor a contact's name or a shortcut
    /// the lexicon decides (#873).
    private func contractionScope(hostAddsCapitals: Bool) -> EnglishContextChoice.Scope {
        EnglishContextChoice.Scope(
            language: SupportedLanguage(rawValue: languageCode),
            conditions: .init(switchOn: true, hostAddsCapitals: hostAddsCapitals),
            model: ContractionChoice.englishModel,
            mayChange: { [self] word in !UserDictionary.shared.isLearned(word) && lexiconDecision(for: word) == nil }
        )
    }
}
