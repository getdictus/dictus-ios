// DictusCore/Sources/DictusCore/TextCorrection/EnglishCapitalI.swift
// The English pronoun "I" written with its capital mid-sentence: "i" -> "I", "im" -> "I'm" (#1103).
import Foundation

/// English `so i think im late` → `so I think I'm late`, as Apple's keyboard writes it (#1103).
///
/// After Hex (github.com/anomalyco/hex, branch `dev` at `2f8c3b70`, MIT, Copyright (c)
/// 2026 Christopher Langton):
/// - its table of sure fixes writes `i` → `I`, `im` → `I'm`, `ive` → `I've`
///   (`ios/HEXShared/FullKeyboard/Autocorrect/AutocorrectEngine+Dictionaries.swift:37-40`);
/// - `pronounCapital` gives `i'm`, `i'll`, `i've`, `i'd` typed with their apostrophe,
///   straight or curly, the same capital (same file, `:207-218`);
/// - with the Auto-Capitalization setting off, a fix adds no capital the user did not type:
///   `i` stays `i`, `im` becomes `i'm` (`AutocorrectEngine.swift:268-274`, `withoutAddedCapitals`);
/// - beside a second language, a one-letter word is the keyboard's own language's, so
///   English `i` never becomes `I` through the partner (`AutocorrectEngine.swift:894-896`;
///   Norwegian `i` means "in").
///
/// WHY a rule after the engine's decision, not a row of `englishProfile.overrides`: an
/// override is read before the dictionary and returns the typed word's own casing
/// (`applyOverride`), and a lone `i` never reaches it, being "already valid". What has to
/// change is the casing of the word the space bar is about to write, whichever branch
/// chose it: the typed `i` or `i'm`, the override's `i'm` for `im`, `i've` for `ive`.
///
/// WHY on the word written only: `ill`, `id` and `well` are English words, and whether
/// one is a contraction is the context rules' call (`ContextualContraction`, #1104), not
/// this one's. Only the five spellings of the pronoun are touched, and only their first
/// letter.
public enum EnglishCapitalI {

    /// The pronoun and its contractions, lowercase, with a straight apostrophe.
    static let pronounForms: Set<String> = ["i", "i'm", "i'll", "i've", "i'd"]

    /// `word` with the capital it takes, or nil when it is not the pronoun or already
    /// starts with a capital. The apostrophe typed is kept: `i’m` → `I’m`.
    public static func capitalized(_ word: String) -> String? {
        guard word.first == "i" else { return nil }
        let straight = word.replacingOccurrences(of: "\u{2019}", with: "'")
        guard pronounForms.contains(straight.lowercased()) else { return nil }
        return "I" + word.dropFirst()
    }

    /// When the rule acts: the Experiments switch as it acts
    /// (`KeyboardFeatureSettings.isEnglishCapitalIEffective`), and whether the host field
    /// capitalises (`UITextAutocapitalizationType` other than `.none`).
    public struct Conditions: Equatable, Sendable {
        public var switchOn: Bool
        public var hostAddsCapitals: Bool

        public init(switchOn: Bool, hostAddsCapitals: Bool) {
            self.switchOn = switchOn
            self.hostAddsCapitals = hostAddsCapitals
        }

        /// The switch off: the keyboard as it was before #1103.
        public static let off = Conditions(switchOn: false, hostAddsCapitals: true)

        var acts: Bool { switchOn && hostAddsCapitals }

        /// Whether `correction` is `typed` with only the pronoun's capital added, while the
        /// rule acts: the casing-only change the space bar must let through
        /// (`AutocorrectRejectionMemory.commit`'s `allowsCasingChange`), which otherwise
        /// takes `i` → `I` for no correction at all.
        ///
        /// WHY no language here: the space bar does not know which language decided the
        /// word on a bilingual keyboard. It does not need to: no other language's engine
        /// proposes the capital pronoun for a lowercase one (their dictionaries are
        /// lowercase, and a capital is only ever the typed word's), so only this rule's
        /// answer matches.
        public func allowsCasingChange(_ correction: String?, of typed: String) -> Bool {
            guard acts, let correction else { return false }
            return EnglishCapitalI.capitalized(typed) == correction
        }
    }

    /// What the space bar writes for `typed` once the pronoun takes its capital: the
    /// engine's `proposal` with its correction capitalised, or for a word it keeps, the
    /// typed word capitalised. `proposal` unchanged when the rule does not apply:
    ///
    /// - `conditions` say it does not act: the switch is off, or the host field does not
    ///   capitalise, and then no capital is added that was not typed;
    /// - `language` is not English (on a bilingual keyboard, the language decided for the
    ///   word);
    /// - the proposal is a suggestion, which the space bar never writes;
    /// - the word written is not the pronoun, or already has its capital.
    public static func applied(
        to proposal: CorrectionProposal?,
        typed: String,
        language: SupportedLanguage?,
        conditions: Conditions
    ) -> CorrectionProposal? {
        guard conditions.acts, language == .english else { return proposal }
        if case .suggest? = proposal { return proposal }
        let written = proposal?.autocorrection?.correction ?? typed
        guard let capital = capitalized(written) else { return proposal }
        return .autocorrect(capital, alternatives: proposal?.autocorrection?.alternatives ?? [])
    }
}
