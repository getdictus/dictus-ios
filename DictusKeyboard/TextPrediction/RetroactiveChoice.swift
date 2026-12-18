// DictusKeyboard/TextPrediction/RetroactiveChoice.swift
//
// The next word corrects the word before it (#980): `une machine a laver` -> `à laver`. The rule
// and the edit live in DictusCore (`ContextualHomograph.retroactiveForm`,
// `RetroactiveCountingSite`); this file is the keyboard's side of it: whether it runs, and
// which rules apply to the two words the space bar just committed.
import DictusCore
import Foundation

/// Whether the space bar may correct the word before the one it commits.
enum RetroactiveChoice {
    /// Always true in the keyboard: « Fix the previous word » left the Experiments menu,
    /// validated and on for everyone (Pierre, 2026-12-18), and nothing in the keyboard sets
    /// it. A variable only for the keyboard bench (`tools/keyboard-bench`), which sets it once
    /// before replaying to measure with and without (`KB_RETROACTIVE`). False, nothing of
    /// #980 runs: no record of the last word is kept and the space bar is the one before #980.
    static var isOn = true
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
