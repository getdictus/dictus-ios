// DictusKeyboard/TextPrediction/BilingualAutocorrect.swift
//
// Bilingual autocorrect (#1015): French and English corrected together, without
// switching language. The partner engine, its fallback and the tie-break by the words
// before follow Hex's bilingual autocorrect (github.com/anomalyco/hex, branch `dev`,
// `AutocorrectEngine.cautiousReplacement` and `KeyboardLanguageList.partner`, MIT,
// Copyright (c) 2026 Christopher Langton). The language window (#1009) and the keep
// rule are Dictus's. This file is the keyboard's side of it: the switch and the second
// engine. The decisions are DictusCore's `BilingualCheck`, tested there.
import DictusCore
import Foundation

/// Whether the bilingual check runs, and the partner engine it holds.
enum BilingualAutocorrect {
    /// Whether the check runs: the Keyboard page's "Bilingual autocorrect" switch
    /// (`SharedKeys.keyboardBilingualAutocorrect`, on by default since 2.1) as it acts,
    /// `KeyboardFeatureSettings.isBilingualAutocorrectEffective`. A Spanish or German
    /// keyboard has no pair (`pairs`), so it stays monolingual with the switch on.
    ///
    /// WHY a value set at each appearance (`refresh`) rather than a read of the store on
    /// every tap: as for `SpatialAutocorrect.isOn`, the switch lives in the app, where the
    /// keyboard is not on screen, so an appearance is the first moment a change can be
    /// seen. Off, `current` is nil and every caller takes the monolingual path.
    ///
    /// The Debug app's launch argument `-DictusDebugBilingualAutocorrect YES` (or `NO`)
    /// writes the same switch (`DictusApp`, `applyKeyboardDebugArgument`), then make the
    /// keyboard reappear.
    ///
    /// Main thread only: set by the bridge's refresh, read by the keystroke handlers.
    private(set) static var isOn = KeyboardFeatureSettings.Defaults.bilingualAutocorrect

    /// The partner of each keyboard language
    /// (`KeyboardFeatureSettings.bilingualPair(for:)`), read with the switch. Empty while
    /// the switch is off.
    private static var pairs: [SupportedLanguage: KeyboardLanguagePair] = [:]

    /// Reads the switch and the partner language from `settings`, the keyboard's view of
    /// the App Group (`KeyboardFeatureSettings.forKeyboard()`), at the same moments as the
    /// spatial switch (`DictusKeyboardBridge.refreshExperiments`). The partner engine is
    /// built or dropped by the next `follow`, which `SuggestionState.setLanguage` runs right
    /// after on every appearance. Returns the value now in force.
    @discardableResult
    static func refresh(_ settings: KeyboardFeatureSettings) -> Bool {
        isOn = settings.isBilingualAutocorrectEffective
        var read: [SupportedLanguage: KeyboardLanguagePair] = [:]
        for language in SupportedLanguage.allCases {
            read[language] = settings.bilingualPair(for: language)
        }
        pairs = read
        if !isOn {
            lock.lock()
            keyboard = nil
            lock.unlock()
        }
        return isOn
    }

    #if DEBUG
    /// The three experiments as the keyboard applies them, for the journal's `TJ SWITCHES`
    /// line: the values in force (`SpatialAutocorrect.isOn`, `isOn`) and Adaptive touch's
    /// rule, `KeyboardFeatureSettings.isAdaptiveTouchEffective`.
    ///
    /// WHY Adaptive touch from the settings: its keyboard code (`AdaptiveTouchSwitch`) is
    /// #1018's, not on this branch; the line reports what its rule gives on these switches.
    static func debugSwitches(_ settings: KeyboardFeatureSettings) -> DebugSwitches {
        DebugSwitches(
            spatial: SpatialAutocorrect.isOn,
            adaptive: settings.isAdaptiveTouchEffective,
            bilingual: isOn,
            source: DebugSwitches.source(of: DebugSwitches.keys, in: AppGroup.defaults)
        )
    }
    #endif

    private static let lock = NSLock()
    private static var keyboard: BilingualKeyboard?
    private static var lexicon: SupplementaryLexicon?

    /// The check for the keyboard's language, or nil when the switch is off or the
    /// language has no partner.
    static var current: BilingualKeyboard? {
        guard isOn else { return nil }
        lock.lock()
        defer { lock.unlock() }
        return keyboard
    }

    /// Follows the keyboard's language: `primary` is the one `engine`, the shared engine,
    /// was just set to. Main thread, from `SuggestionState.setLanguage`.
    ///
    /// The partner is the one `refresh` read for `primary` (`KeyboardFeatureSettings
    /// .bilingualPair(for:)`; French and English pair only). Its engine loads for the
    /// primary's layout, the grid both languages are typed on, and follows it when it
    /// changes. Turning the switch off releases it.
    static func follow(primary: String, engine: TextPredictionEngine) {
        guard isOn, let language = SupportedLanguage(rawValue: primary),
              let pair = pairs[language] else {
            lock.lock()
            keyboard = nil
            lock.unlock()
            return
        }
        let secondary = pair.secondary
        lock.lock()
        let existing = keyboard
        lock.unlock()
        if let existing, existing.pair == pair {
            existing.engine(secondary).setLanguage(secondary.rawValue)
            return
        }
        // Reuse the partner engine across a swap of the pair (fr+en to en+fr): its
        // dictionaries are already loaded.
        let partner: TextPredictionEngine
        if let existing, let reused = existing.engines.values.first(where: {
            $0 !== engine && $0.languageCode == secondary.rawValue
        }) {
            partner = reused
            partner.setLanguage(secondary.rawValue)
        } else {
            partner = TextPredictionEngine(language: secondary.rawValue)
        }
        lock.lock()
        if let lexicon { partner.setSupplementaryLexicon(lexicon) }
        keyboard = BilingualKeyboard(pair: pair, engines: [language: engine, secondary: partner])
        lock.unlock()
    }

    /// The contacts and text replacements lexicon (#873), for the partner engine too:
    /// a contact's name is no typo in either language.
    static func setSupplementaryLexicon(_ supplementary: SupplementaryLexicon) {
        lock.lock()
        lexicon = supplementary
        let engines = keyboard.map { Array($0.engines.values) } ?? []
        lock.unlock()
        for engine in engines { engine.setSupplementaryLexicon(supplementary) }
    }
}

/// A bilingual keyboard's two engines and its language window.
///
/// The window (`LanguageWindow`) names the language of the bar: letters ask that
/// language only, so a second language costs nothing per letter unless the bar is
/// already in it. On a space the word votes, the window moves, and `BilingualCheck`
/// decides the word with both languages, the partner reading the same taps.
///
/// Used from the main thread (space) and the suggestion queue (letters): the window
/// is behind a lock, and each engine is as thread-safe as the keyboard's one engine.
final class BilingualKeyboard {
    let pair: KeyboardLanguagePair
    let engines: [SupportedLanguage: TextPredictionEngine]
    private let lock = NSLock()
    private var window: LanguageWindow
    /// The last two words `commit` decided, as typed (lowercase), and whether each was
    /// decided English: the window in English and the English engine's own decision. Read by
    /// the English context choice (#1104), which acts on English words only.
    private var decidedEnglish: [(word: String, english: Bool)] = []
    /// The last two words `commit` decided, as typed (lowercase), and the language each was
    /// decided in. Read by the retroactive correction (#980), which acts on French words only.
    private var decidedLanguages: [(word: String, language: SupportedLanguage)] = []
    /// Each commit's language and decision, for the bench's trace; nil in the keyboard.
    var onCommit: ((String, SupportedLanguage, BilingualCheck.Decision) -> Void)?

    init(pair: KeyboardLanguagePair, engines: [SupportedLanguage: TextPredictionEngine]) {
        precondition(engines[pair.primary] != nil && engines[pair.secondary] != nil, "an engine per language")
        self.pair = pair
        self.engines = engines
        window = LanguageWindow(pair: pair)
    }

    /// The language the next word is typed in: the bar's.
    var language: SupportedLanguage {
        lock.lock()
        defer { lock.unlock() }
        return window.language
    }

    /// The engine of the bar: completions, the correction preview, next-word predictions.
    var typingEngine: TextPredictionEngine { engine(language) }

    func engine(_ language: SupportedLanguage) -> TextPredictionEngine {
        // swiftlint:disable:next force_unwrapping
        engines[language]! // init checks an engine per language of the pair
    }

    /// What the space bar does with `word`: the word votes, the window moves, and both
    /// languages decide it. `context` is the document before the cursor.
    ///
    /// `appleDictionary` (#1102): Apple's dictionary in English, asked by the window's
    /// language only, so only for a word the window decided English. Never through the
    /// partner: a French window's `venmo` is decided as before.
    ///
    /// `capitalI` (#1103): the English pronoun's capital, on the word decided (after Apple's
    /// dictionary, inside the engine), when the window decided English. Never through the
    /// partner: a French window's `i` stays `i`, as in Hex (`AutocorrectEngine.swift:894-896`),
    /// and the check itself decides as before.
    func commit(
        _ word: String,
        previousWord: String?,
        isAtSentenceStart: Bool,
        spatial: SpatialCorrection.Input?,
        context: String,
        appleDictionary: AppleDictionaryWords.Conditions = .off,
        capitalI: EnglishCapitalI.Conditions = .off,
        textBefore: String? = nil
    ) -> CorrectionProposal? {
        // #1078: French slang votes French and is decided French (`FrenchEverydayWords.keepsInPair`).
        let switchOn = appleDictionary.frenchEverydayWords
        let vote = FrenchEverydayWords.bilingualVote(for: word, primary: pair.primary, secondary: pair.secondary,
                                                     switchOn: switchOn) ?? WordLanguageVote.vote(
            for: word, after: previousWord,
            primary: votingEvidence(pair.primary), secondary: votingEvidence(pair.secondary)
        )
        lock.lock()
        window.push(vote)
        let windowLanguage = window.language
        lock.unlock()
        let active = FrenchEverydayWords.keepsInPair(word, primary: pair.primary, secondary: pair.secondary,
                                                     switchOn: switchOn) ? .french : windowLanguage
        let query = Query(word: word, previousWord: previousWord, isAtSentenceStart: isAtSentenceStart,
                          spatial: spatial, context: context, appleDictionary: appleDictionary,
                          textBefore: textBefore)
        var decision = decide(query, active: active, asksOther: true, logs: true)
        // #1104: what the check decided, before the capital below, which changes no rule.
        let english = active == .english && (decision.rule == .active || decision.rule == .alone)
        lock.lock()
        decidedEnglish = Array((decidedEnglish + [(word.lowercased(), english)]).suffix(2))
        decidedLanguages = Array((decidedLanguages + [(word.lowercased(), active)]).suffix(2))
        lock.unlock()
        decision.proposal = EnglishCapitalI.applied(to: decision.proposal, typed: word, language: active,
                                                    conditions: capitalI)
        onCommit?(word, active, decision)
        return decision.proposal
    }

    /// The English context choice (#1104, `TextPredictionEngine.contractionChoice`) on the
    /// proposal `commit` just returned for `word`, when `commit` decided it English. A French
    /// window's `well` or `its` stays the check's decision, unchanged.
    func contractionChoice(
        applyingTo proposal: CorrectionProposal?, for word: String, context: String,
        isAtSentenceStart: Bool, hostAddsCapitals: Bool
    ) -> CorrectionProposal? {
        guard ContractionChoice.isOn, pair.primary == .english || pair.secondary == .english,
              lastDecided(word)?.english == true else { return proposal }
        return engine(.english).contractionChoice(
            applyingTo: proposal, for: word, context: context, isAtSentenceStart: isAtSentenceStart,
            hostAddsCapitals: hostAddsCapitals
        )
    }

    /// The English revision of the word before `word` (#1104), when `commit` decided both
    /// words English: the word before as typed, then `word`.
    func contractionRevision(
        context: String, word: String, anchor: String?, hostAddsCapitals: Bool
    ) -> EnglishContextChoice.Revision? {
        guard ContractionChoice.isOn, pair.primary == .english || pair.secondary == .english else { return nil }
        lock.lock()
        let decided = decidedEnglish
        lock.unlock()
        guard decided.count == 2, decided[1].word == word.lowercased(), decided[0].english, decided[1].english,
              let revision = engine(.english).contractionRevision(
                context: context, word: word, anchor: anchor, hostAddsCapitals: hostAddsCapitals
              ),
              revision.span.lowercased().hasPrefix(decided[0].word + " ")
        else { return nil }
        return revision
    }

    /// The languages `commit` decided `previous` and then `word` in, the two words as typed;
    /// empty unless they are the last two it decided (#980).
    func lastTwoDecidedLanguages(previous: String, word: String) -> [SupportedLanguage] {
        lock.lock()
        defer { lock.unlock() }
        guard decidedLanguages.count == 2, decidedLanguages[0].word == previous.lowercased(),
              decidedLanguages[1].word == word.lowercased() else { return [] }
        return decidedLanguages.map(\.language)
    }

    /// What `commit` last decided, when it was for `word`.
    private func lastDecided(_ word: String) -> (word: String, english: Bool)? {
        lock.lock()
        defer { lock.unlock() }
        guard let last = decidedEnglish.last, last.word == word.lowercased() else { return nil }
        return last
    }

    /// The contraction the previous word was, now that `word` follows it, with `word`
    /// (`KeyboardLanguagePair.contractionAcrossSpace`, DictusCore): `its a` is `it's a`.
    func contractionAcrossSpace(previousWord: String, word: String) -> String? {
        pair.contractionAcrossSpace(previousWord: previousWord, word: word, isLearned: UserDictionary.shared.isLearned)
    }

    /// The space bar wrote `repaired` in place of the previous word and the one just typed
    /// (`contractionAcrossSpace`, or the engine's elision across a space): its last word is
    /// committed, so it votes and moves the window as a word `commit` decides does.
    ///
    /// WHY (#1077): the repair skips `commit`. Once `Its` starting a sentence stays as typed,
    /// `Its raining` becomes `It's raining` and `raining` never voted, so the French window
    /// stayed French and changed the sentence's next `its` into `ils`.
    func commitAcrossSpace(_ repaired: String) {
        let words = repaired.split(separator: " ").map(String.init)
        guard let word = words.last else { return }
        let vote = WordLanguageVote.vote(
            for: word, after: words.dropLast().last,
            primary: votingEvidence(pair.primary), secondary: votingEvidence(pair.secondary)
        )
        lock.lock()
        window.push(vote)
        lock.unlock()
    }

    /// What the bar previews for the word being typed: the bar's language's correction,
    /// with the keep rules, without moving the window and without taps (the preview never
    /// had them).
    ///
    /// WHY without the other language's correction: a partial word is mostly unknown to
    /// the bar's language, so asking the partner on every letter doubled the letter p95 on
    /// the bench (0.80 to 1.74 ms, French run). The keep rules only read the partner's
    /// trie, which costs nothing measurable. The bar therefore does not preview a fix only
    /// the partner makes (`teh` -> `the` in French); the space bar still applies it.
    ///
    /// `appleDictionary` and `capitalI`: as `commit`, in the bar's language, so the bar
    /// previews `I'm` for `im`.
    func preview(
        _ partial: String, previousWord: String?, isAtSentenceStart: Bool, context: String,
        appleDictionary: AppleDictionaryWords.Conditions = .off,
        capitalI: EnglishCapitalI.Conditions = .off,
        textBefore: String? = nil
    ) -> CorrectionProposal? {
        let query = Query(word: partial, previousWord: previousWord, isAtSentenceStart: isAtSentenceStart,
                          spatial: nil, context: context, appleDictionary: appleDictionary, textBefore: textBefore)
        let active = language
        return EnglishCapitalI.applied(to: decide(query, active: active, asksOther: false, logs: false).proposal,
                                       typed: partial, language: active, conditions: capitalI)
    }

    /// One word to decide, as an engine's `correctionProposal` takes it, and the document
    /// before the cursor.
    private struct Query {
        let word: String
        let previousWord: String?
        let isAtSentenceStart: Bool
        let spatial: SpatialCorrection.Input?
        let context: String
        /// For the active language's engine only (#1102).
        let appleDictionary: AppleDictionaryWords.Conditions
        /// What the keyboard's language model reads (#996), for the active language's engine
        /// only: the partner's engine holds no model.
        let textBefore: String?
    }

    private func decide(_ query: Query, active: SupportedLanguage, asksOther: Bool, logs: Bool) -> BilingualCheck.Decision {
        let (word, previousWord, isAtSentenceStart, spatial) =
            (query.word, query.previousWord, query.isAtSentenceStart, query.spatial)
        // #1078: French slang stays as typed, never the partner's (`commit` decides it French).
        if FrenchEverydayWords.keepsInPair(word, primary: pair.primary, secondary: pair.secondary,
                                           switchOn: query.appleDictionary.frenchEverydayWords) {
            return BilingualCheck.Decision(proposal: nil, rule: .active)
        }
        let other = pair.other(than: active)
        let own = engine(active)
        guard let activeEvidence = evidence(active) else {
            let proposal = own.correctionProposal(for: word, previousWord: previousWord,
                                                  isAtSentenceStart: isAtSentenceStart, spatial: spatial,
                                                  context: query.context, appleDictionary: query.appleDictionary,
                                                  textBefore: query.textBefore)
            return BilingualCheck.Decision(proposal: proposal, rule: .alone)
        }
        // A partner still loading, or one whose dictionary takes any letters, is none.
        let otherEvidence = evidence(other).flatMap { BilingualCheck.isWorking($0) ? $0 : nil }
        let decision = BilingualCheck.decide(
            word, before: query.context, active: activeEvidence, other: otherEvidence,
            own: { otherKnows in
                own.correctionProposal(for: word, previousWord: previousWord, isAtSentenceStart: isAtSentenceStart,
                                       spatial: spatial, otherLanguageKnowsWord: otherKnows, context: query.context,
                                       appleDictionary: query.appleDictionary, textBefore: query.textBefore)
            },
            theirs: {
                guard asksOther else { return nil }
                return self.engine(other).correctionProposal(for: word, previousWord: previousWord,
                                                             isAtSentenceStart: isAtSentenceStart, spatial: spatial,
                                                             context: query.context)
            }
        )
        #if DEBUG
        if logs, decision.rule != .active, decision.rule != .alone {
            AutocorrectDebugLog.autocorrectDecision(
                original: word, corrected: decision.proposal?.autocorrection?.correction ?? word,
                branch: "bilingual.\(decision.rule.rawValue).\(active.rawValue)", prevWord: previousWord
            )
        }
        #endif
        return decision
    }

    private func evidence(_ language: SupportedLanguage) -> TrieLanguageEvidence? {
        engine(language).languageEvidence.flatMap { $0.language == language ? $0 : nil }
    }

    /// A language's evidence for the vote: a dictionary still loading knows no word.
    private func votingEvidence(_ language: SupportedLanguage) -> any LanguageEvidenceSource {
        if let evidence = evidence(language) { return evidence }
        return NoEvidence(language: language)
    }
}

/// The answers of a dictionary not loaded yet: it knows no word.
private struct NoEvidence: LanguageEvidenceSource {
    let language: SupportedLanguage
    func logFrequency(of word: String) -> Double? { nil }
    func accentExpansion(_ word: String) -> String? { nil }
    func contractionExpansion(_ word: String) -> String? { nil }
    func correction(of word: String) -> String? { nil }
    func bigram(_ word: String, after previous: String) -> Double { 0 }
}
