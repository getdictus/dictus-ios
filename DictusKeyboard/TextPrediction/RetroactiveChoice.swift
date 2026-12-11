// DictusKeyboard/TextPrediction/RetroactiveChoice.swift
//
// The next word corrects the word before it (#980): `une machine a laver` -> `à laver`. The rule
// and the edit live in DictusCore (`ContextualHomograph.retroactiveForm`,
// `RetroactiveCountingSite`); this file is the keyboard's side of it: the switch as it acts,
// and which rules apply to the two words the space bar just committed.
import DictusCore
import Foundation

/// Whether the space bar may correct the word before the one it commits.
enum RetroactiveChoice {
    /// The Experiments switch (`SharedKeys.keyboardRetroactiveCorrection`, off by default) as
    /// it acts, `KeyboardFeatureSettings.isRetroactiveCorrectionEffective`. Off, nothing of
    /// #980 runs: the bridge keeps no record of the last word and the space bar is develop's.
    ///
    /// WHY a value set at each appearance (`refresh`), as `ContractionChoice.isOn`: the switch
    /// lives in the app, so an appearance is the first moment a change can be seen.
    ///
    /// Main thread only, except for the bench, which sets it once before replaying.
    static var isOn = KeyboardFeatureSettings.Defaults.retroactiveCorrection

    /// Reads the switch from `settings`. Returns the value now in force.
    @discardableResult
    static func refresh(_ settings: KeyboardFeatureSettings) -> Bool {
        isOn = settings.isRetroactiveCorrectionEffective
        return isOn
    }
}

extension TextPredictionEngine {
    /// The rules the word after decides in this engine's language: French only today.
    var retroactiveRules: [ContextualHomograph] {
        SupportedLanguage(rawValue: languageCode)?.profile.retroactiveHomographs ?? []
    }
}

extension BilingualKeyboard {
    /// The French rules (#980) when `commit` decided both `previous` and `word` French, the two
    /// words as typed; none otherwise. A French rule never reads an English word: `well a`
    /// is not `well à`.
    func retroactiveRules(previous: String, word: String) -> [ContextualHomograph] {
        let languages = lastTwoDecidedLanguages(previous: previous, word: word)
        guard languages == [.french, .french] else { return [] }
        return SupportedLanguage.french.profile.retroactiveHomographs
    }
}
