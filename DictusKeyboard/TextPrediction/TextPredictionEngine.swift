// DictusKeyboard/TextPrediction/TextPredictionEngine.swift
// Core prediction logic: word completions, spell-checking, and accent suggestions.
import UIKit
import DictusCore

/// Provides word completions, spell-checking, and accent suggestions for the keyboard.
///
/// WHY a class (not struct):
/// UITextChecker is a reference type (NSObject subclass) and maintains internal state
/// for its learned words dictionary. Using a class avoids copy-on-write issues and
/// ensures a single UITextChecker instance is reused throughout the keyboard session.
///
/// WHY UITextChecker:
/// Apple's built-in spell checker and word completion engine. It uses the system
/// dictionary which is already installed on every iOS device -- no additional data
/// download needed. We combine its completions with our FrequencyDictionary to
/// rank results by word frequency (most common words first).
class TextPredictionEngine {

    /// Shared instance — engines are heavy (~3 MiB FrequencyDictionary + AOSP trie mmap).
    /// Per-controller instances were leaking via SwiftUI @ObservedObject zombies that
    /// survive their owning KeyboardViewController.deinit (KeyboardRootView struct held
    /// alive by KeyboardState.shared.objectWillChange subscription). Sharing the heavy
    /// resources means the leak no longer multiplies memory per app-switch cycle.
    static let shared = TextPredictionEngine()

    private let textChecker = UITextChecker()
    /// The space bar (main thread) asks `textChecker` too since #1102, while completions run
    /// on the suggestion queue; `UITextChecker` is not documented as thread-safe.
    private let textCheckerLock = NSLock()
    // Readable: `SuggestionState.setLanguage` hands its words to `LearnedWordDoubts` (#1297).
    private(set) var frequencyDict = FrequencyDictionary()
    // Not private: `ElisionLetterAutocorrect.swift` reads it (#1079).
    let aospTrieEngine = AOSPTrieEngine()
    private var language: String = "fr"
    /// The layout the dictionaries were last loaded for. See `setLanguage`.
    private(set) var loadedLayout: LayoutType?

    /// The active language's data profile, or nil if `language` is not a registered
    /// `SupportedLanguage`. Used to gate language-specific pipeline stages by
    /// reading profile data instead of hardcoded language string comparisons.
    var profile: LanguageProfile? {
        SupportedLanguage(rawValue: language)?.profile
    }

    /// Whether this process has already reported that the prune was done in an
    /// earlier session. See `reportPruneAlreadyDone()`.
    private var hasReportedPruneAlreadyDone = false

    /// Contact names and text replacements (#873). Written on the main thread
    /// when the keyboard appears, read by `spellCheck` on the main thread (space)
    /// and on the suggestion queue (bar), hence the lock.
    private var supplementaryLexicon = SupplementaryLexicon.empty
    private let lexiconLock = NSLock()

    /// The local language model that reranks the trie's correction and proposes next words
    /// (#996). Empty, as it stays unless a Debug build turns the model on.
    let languageModelSlot = LanguageModelSlot()

    /// Not private: the bilingual bench (`tools/keyboard-bench --pair`, #1009) holds one
    /// engine per language. The keyboard itself only uses `shared`.
    init(language: String = "fr") {
        self.language = language
        loadDictionaries(for: language)
    }

    /// Updates the active language for completions and spell-checking.
    /// Reloads the frequency dictionary for the new language.
    ///
    /// WHY reload on language change:
    /// We only keep one language's frequency data in memory at a time
    /// to stay within the keyboard extension's memory budget (~177 MB measured on iPhone 15 Pro Max (#992), varies by device).
    ///
    /// WHY nothing happens when neither the language nor the layout changed (#555):
    /// `viewWillAppear` calls this on every keyboard appearance. Each load parses
    /// and sorts a whole frequency file on the main thread and remounts the trie
    /// and n-grams, and before this guard every appearance paid for it with data
    /// that had not changed. The layout is part of the key because the trie's
    /// substitution costs are built for the layout active at load time.
    func setLanguage(_ lang: String) {
        let layout = LayoutType.active
        guard lang != language || layout != loadedLayout else { return }
        language = lang
        loadDictionaries(for: lang)
    }

    /// Replaces the contacts + text replacements lexicon (#873).
    func setSupplementaryLexicon(_ lexicon: SupplementaryLexicon) {
        lexiconLock.lock()
        supplementaryLexicon = lexicon
        lexiconLock.unlock()
    }

    /// The lexicon's single words, lowercased: what swipe typing reads beside its model
    /// (#1090, `SwipeOwnWords`).
    var lexiconWords: [String] {
        lexiconLock.lock()
        let lexicon = supplementaryLexicon
        lexiconLock.unlock()
        return lexicon.lowercasedWords
    }

    /// The lexicon's verdict on `word`, or nil when the lexicon does not know it.
    func lexiconDecision(for word: String) -> SupplementaryLexicon.Decision? {
        lexiconLock.lock()
        let lexicon = supplementaryLexicon
        lexiconLock.unlock()
        return lexicon.decision(for: word, isDictionaryWord: aospTrieEngine.wordExists(word.lowercased()))
    }

    /// The lexicon's verdict or a context rule's spelling for `word`, in the order
    /// `SupplementaryLexicon.earlyAnswer` documents, or nil when none applies.
    private func earlyAnswer(
        for word: String, previousWord: String?, context: String?
    ) -> SupplementaryLexicon.EarlyAnswer? {
        lexiconLock.lock()
        let lexicon = supplementaryLexicon
        lexiconLock.unlock()
        return lexicon.earlyAnswer(
            for: word, previousWord: previousWord, context: context, rules: contextRules,
            isDictionaryWord: aospTrieEngine.wordExists(word.lowercased())
        )
    }

    /// Turns an early answer into the proposal `correctionProposal` returns: a
    /// lexicon keep is nil, every other answer is applied at the space.
    private func proposal(
        for early: SupplementaryLexicon.EarlyAnswer, word: String, previousWord: String?
    ) -> CorrectionProposal? {
        switch early {
        case .lexicon(let decision):
            return lexiconResult(decision, for: word).map {
                .autocorrect($0.correction, alternatives: $0.alternatives)
            }
        case .homograph(let spelling):
            #if DEBUG
            AutocorrectDebugLog.autocorrectDecision(
                original: word, corrected: spelling,
                branch: "contextual-homograph", prevWord: previousWord
            )
            #endif
            return .autocorrect(spelling, alternatives: [])
        case .contextOverride(let corrected):
            #if DEBUG
            AutocorrectDebugLog.autocorrectDecision(
                original: word, corrected: corrected,
                branch: "context-override", prevWord: previousWord
            )
            #endif
            return .autocorrect(corrected, alternatives: [])
        case .loneLetter(let decision):
            return loneLetterProposal(decision, for: word, previousWord: previousWord)
        }
    }

    /// The phrase of the text replacement shortcut `word` is, or nil (#1022).
    func textReplacement(for word: String) -> String? {
        lexiconLock.lock()
        let lexicon = supplementaryLexicon
        lexiconLock.unlock()
        return lexicon.expansion(ofShortcut: word)
    }

    /// Turns a lexicon verdict into a `spellCheck` result: nil keeps the word.
    private func lexiconResult(
        _ decision: SupplementaryLexicon.Decision,
        for word: String
    ) -> (correction: String, alternatives: [String])? {
        switch decision {
        case .keep:
            #if DEBUG
            AutocorrectDebugLog.autocorrectSkipped(word: word, reason: "lexicon")
            #endif
            return nil
        case .replace(let text):
            #if DEBUG
            AutocorrectDebugLog.autocorrectDecision(
                original: word, corrected: text, branch: "lexicon", prevWord: nil
            )
            #endif
            return (text, [])
        }
    }

    /// Loads both dictionaries for `lang` and runs the work that can only happen
    /// once a dictionary is actually loaded.
    private func loadDictionaries(for lang: String) {
        // Verify language is available in UITextChecker
        let available = UITextChecker.availableLanguages
        if !available.contains(where: { $0.hasPrefix(lang) }) {
            print("[TextPredictionEngine] Warning: '\(lang)' not in available languages: \(available)")
        }
        loadedLayout = LayoutType.active
        frequencyDict.load(language: lang)
        aospTrieEngine.load(language: lang) { [weak self] _ in
            // The user dictionary's one-shot prune (#287). This is the first
            // moment in a cold session at which anything can ask the dictionary a
            // question, so it has to be one of the triggers — but it is not a
            // privileged one. A completion can belong to a load that has since
            // been superseded, and the trie it finds may be another language's
            // entirely; the gate below is what decides, not the fact of being
            // called from here.
            self?.pruneUserDictionaryIfPossible(trigger: "dictionary-loaded")
        }
    }

    /// Attempts the user dictionary's one-shot prune, and says so when it cannot.
    ///
    /// WHY there are several triggers and no privileged one (#287). Two triggers
    /// exist because neither is sufficient alone: the load completion is the only
    /// moment a cold session can ask the dictionary anything, and it is
    /// rare once a session is warm — a load only happens on a language or layout
    /// change since #555, and before that `viewWillAppear` issued one on every
    /// appearance, tearing the mmap down before the previous completion ran. That
    /// starvation is why the prune never once ran on device. `viewWillAppear`
    /// therefore also attempts it before calling `setLanguage`, while the
    /// dictionary is mounted.
    ///
    /// Neither is trusted, and that is the point. `UserDictionaryPruneGate` holds
    /// the one precondition — the mounted dictionary is the active language's —
    /// so a trigger cannot be wrong, only early. Adding another is safe.
    ///
    /// Whenever the prune is still owed and cannot be done, a probe says why, so
    /// an export can never again be ambiguous between "never called", "called and
    /// declined", and "done long ago".
    func pruneUserDictionaryIfPossible(trigger: String) {
        let decision = UserDictionaryPruneGate.decide(
            alreadyPruned: UserDictionary.shared.hasPrunedTrieDuplicates,
            mountedLanguage: aospTrieEngine.mountedLanguage,
            activeLanguage: SupportedLanguage.active.rawValue
        )
        switch decision {
        case .run:
            UserDictionary.shared.pruneTrieDuplicatesIfNeeded(using: aospTrieEngine)
        case .alreadyDone:
            reportPruneAlreadyDone()
        case .notMounted, .languageMismatch:
            PersistentLog.log(.diagnosticProbe(
                component: "UserDictionaryPrune",
                instanceID: "",
                action: "skipped",
                details: "trigger=\(trigger) reason=\(decision.reason)"
            ))
        }
    }

    /// Says, once per keyboard process, that the prune has already been done.
    ///
    /// WHY this line has to exist. `userDictionaryPruned` is written once in the
    /// life of an install, and `PersistentLog` is a 1 MB file trimmed from the
    /// head — so an hour of ordinary use scrolls that line out of every later
    /// export. Without a standing statement, "this install was cleaned long ago"
    /// and "the prune is broken and never ran" are the same observation: silence.
    /// The third device pass on #287 was spent on exactly that ambiguity.
    ///
    /// WHY once per process and not once per call: `viewWillAppear` runs on every
    /// keyboard appearance, seventeen times in an hour of real use, and iOS keeps
    /// several controllers alive. One line per process is enough to date the
    /// state, and anything finer is the noise #255 was about.
    private func reportPruneAlreadyDone() {
        guard !hasReportedPruneAlreadyDone else { return }
        hasReportedPruneAlreadyDone = true
        PersistentLog.log(.diagnosticProbe(
            component: "UserDictionaryPrune",
            instanceID: "",
            action: "alreadyDone",
            details: "learnedCount=\(UserDictionary.shared.count)"
        ))
    }

    /// Whether `word` is genuinely new to the active language's dictionary —
    /// the gate the word-boundary learning site needs (#287 decision 2).
    ///
    /// WHY false while the dictionary is still loading: the answer would be
    /// "unknown" for every word typed in that window, and learning them all is
    /// exactly the pollution this gate exists to stop. AOSP LatinIME takes the
    /// same position for the same reason — it turns learning off entirely on a
    /// slow InputConnection, because a word it cannot vet is a word it should
    /// not keep. If we cannot ask, we do not learn.
    func isUnknownToDictionary(_ word: String) -> Bool {
        aospTrieEngine.isReady && !aospTrieEngine.knowsWord(word)
    }

    /// Returns up to 3 word completions for a partial word, ranked by frequency.
    ///
    /// HOW IT WORKS:
    /// 1. UITextChecker.completions() returns all possible completions from the system dictionary
    /// 2. We order those completions by our frequency dictionary, most common first
    ///    (the dictionary answers with a frequency count: higher = more common)
    /// 3. LearnedWordCompletions gives one word the user taught us the first slot (#346)
    /// 4. We return only the top 3 to fill the suggestion bar's 3 slots
    ///
    /// WHY frequency-based ranking:
    /// UITextChecker returns completions in alphabetical order by default. Ranking by
    /// word frequency ensures "les" appears before "lesparre" when typing "le".
    ///
    /// WHY the learned set is read here on every keystroke, with no cache:
    /// it lives in memory, holds tens of entries since #287 stopped learning
    /// words the trie already knows, and this runs on the suggestion queue. A
    /// cache would only add an invalidation to get wrong — the other process
    /// writes to this dictionary too.
    func suggestions(for partialWord: String) -> [String] {
        guard !partialWord.isEmpty else { return [] }

        let nsString = partialWord as NSString
        let range = NSRange(location: 0, length: nsString.length)

        // `?? []` and not an early return: a prefix the system checker has
        // nothing to say about is exactly the case a learned word exists for.
        textCheckerLock.lock()
        let completions = textChecker.completions(
            forPartialWordRange: range,
            in: partialWord,
            language: language
        ) ?? []
        textCheckerLock.unlock()

        let ranked = frequencyDict.sortedMostCommonFirst(completions)
        return LearnedWordCompletions.merge(
            typedPrefix: partialWord,
            learnedWords: UserDictionary.shared.learnedWordsByLastUsed,
            systemCompletions: ranked
        )
    }

    /// Returns the best correction and alternatives for a misspelled word.
    /// Returns nil if the word is correctly spelled or is a user-learned word.
    ///
    /// WHY two-pass lookup:
    /// Pass 1: Check UserDictionary first. Words the user has learned (via rejection
    /// or repetition) are always considered correct -- no trie lookup needed. This
    /// prevents the trie from "correcting" names, slang, or jargon the user has taught.
    /// Pass 2: Delegate to AOSPTrieEngine for proximity-weighted, accent-aware correction
    /// against the 100K+ word binary trie dictionary.
    ///
    /// WHY AOSPTrieEngine instead of SymSpell:
    /// The trie walks candidates during lookup with keyboard proximity scoring,
    /// supporting 100K+ words in ~0.4 MiB per language via mmap. SymSpell pre-generated
    /// all edit-distance deletes, using 15 MiB for just 10K words.
    /// - Parameter isAtSentenceStart: whether the word sits at a sentence start
    ///   in the host document (start-of-field, after newline or after .!?).
    ///   Drives the proper-noun guard (#199): mid-sentence capitalized unknown
    ///   words are preserved. Defaults to `true`, the conservative value —
    ///   callers without position info keep full correction behavior (only the
    ///   position-independent acronym rule applies).
    func spellCheck(
        _ word: String,
        isAtSentenceStart: Bool = true
    ) -> (correction: String, alternatives: [String])? {
        checkWord(word, isAtSentenceStart: isAtSentenceStart, previousWord: nil)?.proposal.autocorrection
    }

    /// What `checkWord` proposes, and whether it was already decided with the previous
    /// word, in which case the bigram rerank must leave it alone. A suggestion (#993)
    /// always counts as decided: the rerank would turn it into a correction.
    struct CheckedWord {
        let proposal: CorrectionProposal
        let rankedInContext: Bool

        init(correction: String, alternatives: [String], rankedInContext: Bool = false) {
            proposal = .autocorrect(correction, alternatives: alternatives)
            self.rankedInContext = rankedInContext
        }

        init(_ proposal: CorrectionProposal) {
            self.proposal = proposal
            rankedInContext = true
        }
    }

    /// The body of `spellCheck(_:isAtSentenceStart:)`. `previousWord` is only read by
    /// the trie pass and the accent pass, which rank their candidates with it (#993).
    /// `appleDictionary`: see `appleDictionaryVerdict` (#1102). `notes` takes what the spatial
    /// decoder needs to know of the check besides its proposal. `textBefore` is the text before
    /// the word the language model reads (#996); only the trie pass reads it.
    func checkWord(
        _ word: String,
        isAtSentenceStart: Bool,
        previousWord: String?,
        appleDictionary: AppleDictionaryWords.Conditions = .off,
        notes: CheckNotes? = nil,
        textBefore: String? = nil
    ) -> CheckedWord? {
        guard !word.isEmpty else { return nil }

        // The user's own contacts and text replacements (#873) outrank every
        // dictionary rule below, the language overrides included.
        if let decision = lexiconDecision(for: word) {
            return lexiconResult(decision, for: word).map { CheckedWord(correction: $0.correction, alternatives: $0.alternatives) }
        }

        // Language-specific overrides bypass everything — e.g., "ca" is never valid French.
        // Must check before UserDictionary, otherwise typing "ca" twice
        // would "learn" it and block the ça correction permanently.
        if let result = aospTrieEngine.languageOverride(for: word) {
            #if DEBUG
            AutocorrectDebugLog.autocorrectDecision(
                original: word, corrected: result.correction,
                branch: "language-override", prevWord: nil
            )
            #endif
            return CheckedWord(correction: result.correction, alternatives: result.alternatives)
        }

        // Apostrophe prefix fix: when the user types an apostrophe after an
        // invalid contraction prefix ("v'est", "qj'on"), correct the prefix via
        // keyboard proximity (`ElisionRepair.prefixSlips`, French only).
        //
        // WHY before everything else:
        // Our downstream apostrophe split only validates the part AFTER the
        // apostrophe — "v'est" → checks "est" (valid) → returns nil (no correction).
        // We need to intercept wrong prefixes explicitly.
        // #1079, behind its Experiments switch, first: a doubled elision, and the letter
        // before the apostrophe read like any other. Off, `prefixCheck` is develop's branch.
        if let repaired = prefixCheck(word, previousWord: previousWord, isAtSentenceStart: isAtSentenceStart) {
            return repaired
        }

        // Two-pass lookup: user dictionary first (learned words are always "correct").
        // Extract the word part after any apostrophe for user dict check, matching
        // the same apostrophe handling that AOSPTrieEngine uses internally.
        let lowered = word.lowercased()
        let wordToCheck: String
        let apostrophePrefix: String?
        if let apoIndex = lowered.lastIndex(of: "'") {
            wordToCheck = String(lowered[lowered.index(after: apoIndex)...])
            apostrophePrefix = String(lowered[...apoIndex])
        } else {
            wordToCheck = lowered
            apostrophePrefix = nil
        }
        // A learned word is kept as typed, unless it was learned on repetition alone and sits
        // near a common word (#1297): that word is then offered, never applied.
        if UserDictionary.shared.isLearned(wordToCheck) {
            let near = LearnedWordDoubts.shared.nearWord(for: wordToCheck).flatMap { allowsElided($0, after: apostrophePrefix) ? $0 : nil }
            #if DEBUG
            AutocorrectDebugLog.autocorrectSkipped(word: word, reason: near == nil ? "user-learned" : "user-learned-doubtful")
            #endif
            return near.map { CheckedWord(.suggest([Self.capitalized((apostrophePrefix ?? "") + $0, like: word)])) }
        }

        // Accent restoration runs BEFORE wordExists check.
        // "arrive" is a word, but after "est" it is "arrivé"; "manana" is in the trie
        // as a rare word, but "mañana" is 275 times as frequent (#994).
        // "deja" → "déjà", "apres" → "après", "tres" → "très"
        // The apostrophe prefix must be reassembled: wordToCheck is only the
        // part after the apostrophe, so "J'etais" checks "etais" → "étais" and
        // the correction is "j'" + "étais", not bare "étais".
        let isCapitalized = word.first?.isUppercase == true
        let display = { (spelling: String) -> String in
            let full = (apostrophePrefix ?? "") + spelling
            return isCapitalized ? full.capitalized : full
        }
        let elided = { (spelling: String) in self.allowsElided(spelling, after: apostrophePrefix) }
        switch aospTrieEngine.accentRestoration(wordToCheck, previousWord: previousWord) {
        case .restore(let accented) where elided(accented):
            let corrected = display(accented)
            #if DEBUG
            AutocorrectDebugLog.autocorrectDecision(
                original: word, corrected: corrected, branch: "accent", prevWord: previousWord
            )
            #endif
            return CheckedWord(correction: corrected, alternatives: [])
        case .ambiguous(let spellings) where spellings.contains(where: elided):
            // Two accented spellings, equally likely (#993): `reserve` is `réserve` or
            // `réservé`. Keep what was typed, offer both.
            #if DEBUG
            AutocorrectDebugLog.autocorrectSkipped(word: word, reason: "ambiguous-accent")
            #endif
            return CheckedWord(.suggest(spellings.filter(elided).map(display)))
        case .restore, .ambiguous, .keepTyped:
            break
        }

        // Valid word guard: if the word exists in the trie dictionary, it's correct.
        // This prevents aggressive corrections like "fais" → "vais".
        // Runs AFTER accent expansion so "tres" → "très" still works.
        // Asked in the dictionary's spelling (#1042): "cœur" typed with its ligature is
        // the trie's "coeur", and was corrected to "cour" while it was looked up as typed.
        if aospTrieEngine.hasWord(wordToCheck) {
            #if DEBUG
            AutocorrectDebugLog.autocorrectSkipped(word: word, reason: "already-valid")
            #endif
            return nil
        }

        // The key left of the apostrophe typed in its place (#1006): "qunil" → "qu'il".
        // Before the contraction expansion, which reads "qunon" as "qu'non": French
        // never elides before a consonant.
        if let repaired = profile?.elisionRepair?.repairApostropheSlip(word) {
            let corrected = Self.capitalized(repaired, like: word)
            #if DEBUG
            AutocorrectDebugLog.autocorrectDecision(
                original: word, corrected: corrected, branch: "apostrophe-slip", prevWord: nil
            )
            #endif
            return CheckedWord(correction: corrected, alternatives: [])
        }

        // Contraction expansion: "Cest" → "C'est", "jai" → "j'ai"
        // Runs BEFORE the proper-noun guard: like accent expansion, it's a
        // high-confidence exact transformation (registered prefix + dictionary
        // suffix), so a capitalized "Cest" mid-sentence must correct to "C'est"
        // rather than be preserved as a pseudo-name (and worse, learned).
        // #1079, behind its switch: the typo candidates compete with the missing apostrophe.
        if let expanded = aospTrieEngine.contractionExpansion(word) {
            return contractionCheck(word, expanded: expanded, wordToCheck: wordToCheck, previousWord: previousWord)
        }

        // Proper-noun guard (#199): only unknown words reach this point.
        // An unknown capitalized word mid-sentence ("vu Mathilde") or an
        // all-caps acronym ("SNCF") is most likely intentional — preserve it
        // instead of forcing the closest dictionary word. Runs AFTER the
        // high-confidence branches (languageOverride, UserDictionary, accent
        // and contraction expansion) but BEFORE the fuzzy ones (split, trie).
        // The preserved word is then learned via handleSpace's recordUsage path,
        // protecting future occurrences even at sentence start.
        // #1108, behind « Lettre avant l'apostrophe »: an acronym after an elision too (`L'IA`).
        if ProperNounGuard.isLikelyProperNoun(word: word, isAtSentenceStart: isAtSentenceStart,
                                              acronymAfterElision: ElisionLetterAutocorrect.isOn) {
            #if DEBUG
            AutocorrectDebugLog.autocorrectSkipped(word: word, reason: "likely-proper-noun")
            #endif
            return nil
        }

        // A learned word one edit away (#498). Runs after the dictionary and
        // proper-noun guards, so it only ever rewrites a word that is neither a
        // dictionary word nor a likely name, and before the fuzzy passes, which
        // would otherwise pick a dictionary word for a word the user taught.
        if let learned = LearnedWordCorrection.target(
            for: wordToCheck,
            learnedWords: UserDictionary.shared.allLearnedWords,
            dictionaryKnows: aospTrieEngine.wordExists
        ), allowsElided(learned, after: apostrophePrefix) {
            let full = (apostrophePrefix ?? "") + learned
            let isCapitalized = word.first?.isUppercase == true
            let corrected = isCapitalized ? full.capitalized : full
            #if DEBUG
            AutocorrectDebugLog.autocorrectDecision(
                original: word, corrected: corrected, branch: "learned", prevWord: nil
            )
            #endif
            return CheckedWord(correction: corrected, alternatives: [])
        }

        // A close typo of an app or brand name the dictionary does not hold: `iphon`.
        // Same place as a learned word, for the same reasons. Decided here: the rerank
        // must not swap it for a neighbour.
        if let name = curatedNameCorrection(for: word, wordToCheck: wordToCheck, apostrophePrefix: apostrophePrefix) {
            return CheckedWord(.autocorrect(name, alternatives: []))
        }

        // #1102: an English word Apple's dictionary knows, before the fuzzy passes below.
        // #1078: French slang the list lacks (`kiffe`), by the same verdict.
        if let verdict = appleDictionaryVerdict(for: word, conditions: appleDictionary) {
            notes?.knownToApple = true
            return appleDictionaryCheck(verdict, for: word, previousWord: previousWord)
        }

        // Word splitting + single-word correction comparison.
        //
        // Strategy (informed by real user feedback + debug log analysis):
        //
        // 1. Split with bigram evidence (any strategy) → accept. The n-gram
        //    model confirms this is a real phrase pattern.
        //
        // 2. Split with boundary signal but NO bigram evidence → compare ED.
        //    Our Wikipedia corpus misses colloquial phrases like "pas mal"
        //    (bigram score 0) but the spacebar-neighbor key proves a missed
        //    space. Accept the split only when it fits the input noticeably
        //    better than the trie's single-word correction (split ED + 1 ≤
        //    single ED). This rejects "fonction agités" cases where single-
        //    word correction is at ED 0 or 1 but keeps "pas mal" cases
        //    where single-word "Pascal" is at ED 2 and split ED is 1.
        //
        // 3. No split → fall through to trie single-word correction.
        //
        // The halves are then written by the accent pass (#1006): "suisnarrive" →
        // "suis arrivé". The edit distances below compare the letters as typed.
        if let candidate = trySplit(wordToCheck, previousWord: previousWord) {
            let splitHasBoundary = candidate.usesBoundaryKey
            let splitHasBigram = candidate.hasBigram
            let useSplit: Bool
            if splitHasBigram {
                useSplit = true  // bigram confirmed, accept
            } else if splitHasBoundary {
                useSplit = acceptsBoundarySplit(candidate, word: word, wordToCheck: wordToCheck)
            } else {
                useSplit = false  // direct split rejected without bigram (prevented by trySplit)
            }

            let split = GluedWordSplit.written(candidate, previousWord: previousWord, restore: aospTrieEngine.accentRestoration)
            if useSplit {
                let result = Self.capitalized(split, like: word)
                #if DEBUG
                AutocorrectDebugLog.autocorrectDecision(
                    original: word, corrected: result,
                    branch: splitHasBoundary ? "split-boundary" : "split-bigram",
                    prevWord: previousWord
                )
                #endif
                return CheckedWord(correction: result, alternatives: [])
            }
            #if DEBUG
            AutocorrectDebugLog.note("split \"\(split)\" rejected (ED comparison favored single-word)")
            #endif
        }

        // Pass 5: the trie's candidates, ranked with the previous word (#993).
        return trieCorrection(of: word, wordToCheck: wordToCheck, apostrophePrefix: apostrophePrefix,
                              previousWord: previousWord, frenchEverydayWords: appleDictionary.frenchEverydayWords,
                              textBefore: textBefore, notes: notes)
    }

    /// Whether a split found only through a key next to the space bar, with no bigram
    /// to confirm it, beats the trie's single-word correction.
    private func acceptsBoundarySplit(_ candidate: GluedWordSplit.Candidate, word: String, wordToCheck: String) -> Bool {
        switch aospTrieEngine.check(word) {
        case .corrected(let correction, _):
            let splitED = Self.editDistance(wordToCheck, candidate.left + candidate.right)
            let singleLower = correction.lowercased()
            let singleWordPart: String
            if let idx = singleLower.lastIndex(of: "'") {
                singleWordPart = String(singleLower[singleLower.index(after: idx)...])
            } else {
                singleWordPart = singleLower
            }
            let singleED = Self.editDistance(wordToCheck, singleWordPart)
            // Accept split only if strictly better fit (split + 1 ≤ single).
            // "pasnmal": split "pasmal" ED 1, single "pascal" ED 2 → 1+1=2 ≤ 2 ✓
            // "fonctionnalités": split "fonctionagités" ED ~3, single ED 0/1 → reject ✓
            return (splitED + 1) <= singleED
        case .keepTyped:
            // Every single-word candidate put a consonant after an elision. The typed
            // word stays: a split would drop the prefix (`d'bonbjour` → `bon jour`).
            return false
        case .noCandidate:
            return true  // no single-word alternative, accept split
        }
    }

    /// The trie's candidates for `word` (lowercased, no apostrophe prefix), each with
    /// its bigram score after `previousWord` when the n-gram data is loaded.
    func rankedCandidates(for word: String, previousWord: String?) -> [CorrectionCandidate] {
        let candidates = aospTrieEngine.correctionCandidates(for: word)
        guard let previous = previousWord?.lowercased(), !previous.isEmpty, aospTrieEngine.ngramsLoaded else {
            return candidates
        }
        return candidates.map {
            CorrectionCandidate(
                word: $0.word, cost: $0.cost, frequency: $0.frequency,
                context: aospTrieEngine.bigramScore(for: $0.word, after: previous)
            )
        }
    }

    /// Predict next words based on context (1-2 previous words).
    /// Falls back to top frequent words when no n-gram match exists.
    ///
    /// WHY fallback to frequency:
    /// When the user types a word not in the n-gram model (rare word, name, etc.),
    /// showing the most common words is better than an empty suggestion bar.
    /// These are the words most likely to follow any context.
    func predictNextWords(after words: [String]) -> [String] {
        let predictions = aospTrieEngine.predictNextWords(after: words)
        if predictions.isEmpty {
            return frequencyDict.topWords(count: 3)
        }
        return predictions
    }

    /// Spell check with n-gram context boosting.
    /// Uses two strategies to find context-appropriate corrections:
    /// 1. Rerank existing spell corrections using bigram scores
    /// 2. Check if n-gram predictions are close to the typed word (prediction-based)
    ///
    /// Strategy 2 is the key insight: instead of asking "what are the corrections for sui?"
    /// and hoping "suis" appears, we ask "what does the n-gram model predict after je?"
    /// and check if any prediction (like "suis") is close to what was typed ("sui").
    ///
    /// `context` is the text before the cursor, ending with `word`. It lets a word
    /// with two correct spellings take the one the sentence calls for (#501).
    func spellCheck(
        _ word: String,
        previousWord: String?,
        isAtSentenceStart: Bool = true,
        context: String? = nil
    ) -> (correction: String, alternatives: [String])? {
        correctionProposal(
            for: word, previousWord: previousWord, isAtSentenceStart: isAtSentenceStart, context: context
        )?.autocorrection
    }

    /// What `spellCheck(_:previousWord:isAtSentenceStart:)` decides, plus the
    /// suggestions it offers when it keeps the typed word (#993). The suggestion bar
    /// reads this; the space bar reads `spellCheck`, so a suggestion is never applied.
    ///
    /// `spatial` is where the finger landed for each character of `word` (#1011). With
    /// it, the spatial decoder reads the taps before the trie reads the letters; without
    /// it, nothing changes.
    ///
    /// `otherLanguageKnowsWord`: on a bilingual keyboard (#1015), the other language has
    /// the word as typed. The decoder then treats it as a known word, which it changes
    /// only on its larger margin, as Hex does: without this, the English decoder read
    /// French words typed right as typos (study of 2026-11-21, section 7).
    ///
    /// `textBefore`: the text before the word, which the language model reads to rerank the
    /// trie's correction (#996, `LanguageModelContext`); nil leaves the model out.
    func correctionProposal(
        for word: String,
        previousWord: String?,
        isAtSentenceStart: Bool = true,
        spatial: SpatialCorrection.Input? = nil,
        otherLanguageKnowsWord: Bool = false,
        context: String? = nil,
        appleDictionary: AppleDictionaryWords.Conditions = .off,
        textBefore: String? = nil
    ) -> CorrectionProposal? {
        // The space bar replaces both words with the elision (#1006). A correction of
        // this word alone would be wrong: `ce st` made `s't`.
        if let previousWord, elisionAcrossSpace(previousWord: previousWord, word: word) != nil {
            return nil
        }

        // Lexicon verdicts (#873) return before the bigram rerank, which could
        // otherwise swap a replacement phrase or a kept name for a neighbour.
        // The lexicon and both context rules, in the order `earlyAnswer` documents.
        if let early = earlyAnswer(for: word, previousWord: previousWord, context: context) {
            return proposal(for: early, word: word, previousWord: previousWord)
        }

        // The dictionary writes every word lowercase (`tools/dict_builder.py`), so a
        // curated name it proposes for a misspelling takes its casing here, in the one
        // place every dictionary branch returns through: `whatsap` -> "WhatsApp".
        return dictionaryProposal(
            for: word, previousWord: previousWord, isAtSentenceStart: isAtSentenceStart, spatial: spatial,
            otherLanguageKnowsWord: otherLanguageKnowsWord, appleDictionary: appleDictionary, textBefore: textBefore
        )?.inCuratedCasing
    }

    /// What the trie proposes for `word` from its letters: the spell check, then the
    /// bigram rerank. The tail of `correctionProposal`, apart since #1011 so the spatial
    /// decoder can be weighed against it.
    private func trieProposal(
        for word: String, previousWord: String?, isAtSentenceStart: Bool,
        appleDictionary: AppleDictionaryWords.Conditions, notes: CheckNotes,
        textBefore: String? = nil
    ) -> CorrectionProposal? {
        let applied = { (result: (correction: String, alternatives: [String])?) -> CorrectionProposal? in
            result.map { .autocorrect($0.correction, alternatives: $0.alternatives) }
        }
        let checked = checkWord(word, isAtSentenceStart: isAtSentenceStart, previousWord: previousWord,
                                appleDictionary: appleDictionary, notes: notes, textBefore: textBefore)
        let result = checked?.proposal.autocorrection

        // If no previous word context or n-grams not loaded, return standard result.
        // A trie correction was already ranked with the previous word.
        guard let prev = previousWord, !prev.isEmpty, aospTrieEngine.ngramsLoaded,
              checked?.rankedInContext != true else {
            return checked?.proposal
        }

        // A learned word has no bigrams, so the rerank below would trade it for
        // any n-gram prediction one edit away (#498).
        if let correction = result?.correction,
           UserDictionary.shared.isLearned(String(correction.lowercased().split(separator: "'").last ?? "")) {
            return applied(result)
        }

        let lowered = word.lowercased()
        let wordToCheck: String
        let prefix: String?
        if let apoIdx = lowered.lastIndex(of: "'") {
            wordToCheck = String(lowered[lowered.index(after: apoIdx)...])
            prefix = String(lowered[...apoIdx])
        } else {
            wordToCheck = lowered
            prefix = nil
        }

        let prevLower = prev.lowercased()

        // Get n-gram predictions close to the typed word (edit distance exactly 1).
        // Only for words of 3+ characters — short words like "a", "à", "un" have too
        // many neighbors at distance 1-2, causing false corrections (e.g., "a" → "la").
        // Max distance 1 (not 2): distance 2 is too permissive even for longer words
        // (e.g., "suis" → "vais" at distance 2 would be a false correction).
        let closePredictions: [(String, UInt16)]
        if wordToCheck.count >= 3 {
            let predictions = aospTrieEngine.predictNextWords(after: [prevLower], maxResults: 8)
            closePredictions = predictions.compactMap { prediction in
                guard allowsElided(prediction, after: prefix) else { return nil }
                let dist = Self.editDistance(wordToCheck, prediction)
                guard dist == 1 else { return nil }
                let score = aospTrieEngine.bigramScore(for: prediction, after: prevLower)
                return score > 0 ? (prediction, score) : nil
            }
        } else {
            closePredictions = []
        }

        if let result = result {
            // Have base corrections — merge with close predictions and rerank
            var candidateSet: [String: UInt16] = [:]

            // Score existing corrections
            for candidate in [result.correction] + result.alternatives {
                let lowerCandidate = candidate.lowercased()
                let wordPart: String
                if let apoIdx = lowerCandidate.lastIndex(of: "'") {
                    wordPart = String(lowerCandidate[lowerCandidate.index(after: apoIdx)...])
                } else {
                    wordPart = lowerCandidate
                }
                candidateSet[candidate] = aospTrieEngine.bigramScore(for: wordPart, after: prevLower)
            }

            // Add close predictions (may introduce new candidates like "suis")
            let isCapitalized = word.first?.isUppercase == true
            for (prediction, score) in closePredictions {
                // `prefix ?? ""` reproduces the nil branch exactly: prepending the
                // empty string is the identity, which is what nil returned before.
                let full = (prefix ?? "") + prediction
                let display = isCapitalized ? full.capitalized : full
                if let existing = candidateSet[display] {
                    candidateSet[display] = max(existing, score)
                } else {
                    candidateSet[display] = score
                }
            }

            // CRITICAL: if no candidate has ANY bigram evidence (all scores = 0),
            // the rerank becomes a random pick based on Dictionary iteration order.
            // This corrupted good trie corrections like "main" → "mais" with no
            // real justification. In this case, keep the trie's original result.
            let hasAnyBigramEvidence = candidateSet.values.contains { $0 > 0 }
            guard hasAnyBigramEvidence else {
                #if DEBUG
                AutocorrectDebugLog.note(
                    "bigram-rerank skipped (no evidence) for \"\(word)\" prev=\"\(prev)\", keeping \"\(result.correction)\""
                )
                #endif
                return applied(result)
            }

            // CRITICAL: the rerank must not pick a candidate that's FARTHER from
            // the typed input than the original trie winner. Example from debug
            // logs: pejx → trie chose "peux" (ED 1), but bigram("veux" after "tu")
            // = 49828 while bigram("peux" after "tu") = 0 (data gap, our corpus
            // lacks common colloquial phrases). Rerank promoted "veux" (ED 2)
            // over "peux" (ED 1), forcing the user to undo.
            //
            // Fix: filter candidates to those at ED ≤ original winner's ED. The
            // rerank may still reorder within this set, but can never move to a
            // less-proximal candidate. Prevents bigram data gaps from overriding
            // the trie's proximity scoring.
            let originalWordPart: String = {
                let ol = result.correction.lowercased()
                if let idx = ol.lastIndex(of: "'") {
                    return String(ol[ol.index(after: idx)...])
                } else {
                    return ol
                }
            }()
            let originalED = Self.editDistance(wordToCheck, originalWordPart)

            let eligible = candidateSet.filter { candidate, _ in
                let cl = candidate.lowercased()
                let cWordPart: String
                if let idx = cl.lastIndex(of: "'") {
                    cWordPart = String(cl[cl.index(after: idx)...])
                } else {
                    cWordPart = cl
                }
                return Self.editDistance(wordToCheck, cWordPart) <= originalED
            }
            // Safety: if filter removed everything (shouldn't happen — original is always eligible),
            // fall back to full set.
            let candidates = eligible.isEmpty ? candidateSet : eligible

            // Ties go to the word itself, so the answer never depends on the
            // `Dictionary`'s hash order (#993: `meef` was `meer` or `meet` by process).
            let reranked = candidates.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }
            let newCorrection = reranked[0].key
            let newAlternatives = reranked.dropFirst().map { $0.key }
            #if DEBUG
            if newCorrection != result.correction {
                let beforeScore = candidateSet[result.correction] ?? 0
                let afterScore = reranked[0].value
                AutocorrectDebugLog.bigramRerank(
                    word: word, prevWord: prev,
                    before: (result.correction, beforeScore),
                    after: (newCorrection, afterScore)
                )
            }
            #endif
            return .autocorrect(newCorrection, alternatives: Array(newAlternatives.prefix(2)))
        }

        // Word is valid (spellCheck returned nil) — do not override with n-gram
        // predictions. This prevents "je fais" → "je vais" when "fais" is valid.
        return nil
    }

    /// The elision `previousWord` and `word` make when the space between them stands
    /// for an apostrophe (#1006): `qu il` → `qu'il`, `ce st` → `c'est`. The space bar
    /// replaces both words with it. Nil for a text replacement shortcut or a learned word.
    func elisionAcrossSpace(previousWord: String, word: String) -> String? {
        guard let repair = profile?.elisionRepair,
              !UserDictionary.shared.isLearned(word.lowercased()) else { return nil }
        if case .replace = lexiconDecision(for: word) { return nil }
        guard let joined = repair.joinAcrossSpace(previousWord: previousWord, word: word, isWord: aospTrieEngine.wordExists)
        else { return nil }
        return Self.capitalized(joined, like: previousWord)
    }

    /// Whether `word` may follow the apostrophe prefix `prefix` in the active language:
    /// French never elides before a consonant, so `votre` may not follow `d'`.
    private func allowsElided(_ word: String, after prefix: String?) -> Bool {
        profile?.allowsElided(word, after: prefix) ?? true
    }

    /// Whether a whole word, prefix included, is allowed in the active language.
    func allowsElision(_ word: String) -> Bool {
        profile?.allowsElision(word) ?? true
    }

    /// `text` with a capital first letter when `typed` starts with one. Only the first
    /// letter: `String.capitalized` would write "Qu'Il".
    static func capitalized(_ text: String, like typed: String) -> String {
        typed.first?.isUppercase == true ? text.prefix(1).uppercased() + text.dropFirst() : text
    }

    /// Levenshtein edit distance between two strings. O(n*m) but strings are
    /// short (< 20 chars) so this is sub-microsecond.
    private static func editDistance(_ a: String, _ b: String) -> Int {
        let a = Array(a), b = Array(b)
        if a.isEmpty { return b.count }
        if b.isEmpty { return a.count }
        var dp = Array(0...b.count)
        for i in 1...a.count {
            var prev = dp[0]
            dp[0] = i
            for j in 1...b.count {
                let temp = dp[j]
                if a[i - 1] == b[j - 1] {
                    dp[j] = prev
                } else {
                    dp[j] = min(prev, dp[j], dp[j - 1]) + 1
                }
                prev = temp
            }
        }
        return dp[b.count]
    }

    // MARK: - Word Splitting

    /// Keys adjacent to the spacebar on each keyboard layout.
    /// When the user presses one of these instead of space, two words get fused.
    /// On AZERTY: bottom row is W-X-C-V-B-N — only N (rightmost, next to space/comma)
    /// and B are truly adjacent to the spacebar. V was previously included but is
    /// 3 keys from space, causing false splits like "calvier" → "cal hier".
    /// On QWERTY: bottom row is Z-X-C-V-B-N-M — M is rightmost (next to space),
    /// N and B are close enough to count.
    /// QWERTZ shares the QWERTY set: its bottom row is Y-X-C-V-B-N-M, so the three
    /// keys adjacent to the spacebar are the same ones (#151).
    private static let azertySpacebarNeighbors: Set<Character> = ["n", "b", ","]
    private static let qwertySpacebarNeighbors: Set<Character> = ["n", "b", "m"]

    /// Short words (2 chars) that are allowed to appear as split parts.
    /// Standard split requires ≥3 chars per part to avoid noise like "ho ne",
    /// but French has many 2-char pronouns/articles/connectives that commonly
    /// start missed-space compounds (e.g., "tuboeux" should split as "tu peux",
    /// "jepense" as "je pense"). This allowlist restricts the 2-char relaxation
    /// to words that are structurally plausible as a left/right split half.
    /// The set is shared by every language. Each word past the French ones was
    /// admitted only after the split-pass bench (tools/split-pass-bench, #499) showed
    /// it recovers glues and adds no false or wrong split in any language. "de",
    /// "of", "el", "zu", "so" and "sa" were measured and left out for adding one, and
    /// "no" for trapping on "queno" (#499).
    private static let shortSplitAllowlist: Set<String> = [
        "je", "tu", "il", "on", "me", "te", "se", "ne",
        "le", "la", "un", "du", "au", "en",
        "et", "ou", "ni", "si", "ça", "où", "ce",
        "pu", "vu",
        "to", "is", "in", "at", "by", "be", "go", "my",
        "es", "mi", "lo",
        "an", "er"
    ]

    /// Whether a split part is long enough or belongs to the short-word allowlist.
    private static func isValidSplitPart(_ part: String) -> Bool {
        return part.count >= 3 || (part.count == 2 && shortSplitAllowlist.contains(part))
    }

    /// The split of `word` the split pass proposes, chosen by `GluedWordSplit.best`.
    ///
    /// Evidence sources:
    /// - boundary key: the split dropped a spacebar-neighbor char, strong physical evidence
    /// - bigram: the pair (left, right) has a bigram score > 0, linguistic evidence
    ///
    /// Rules for a candidate:
    /// - Direct split (no boundary): REQUIRES bigram. Prevents "honnête lent".
    /// - Boundary split: allowed WITHOUT bigram (our n-gram corpus misses
    ///   colloquial phrases like "pas mal"). Caller applies an ED comparison
    ///   with the single-word correction to decide.
    ///
    /// `previousWord` adds the bigram of the left half after it to the score.
    private func trySplit(_ word: String, previousWord: String?) -> GluedWordSplit.Candidate? {
        let chars = Array(word)
        // Minimum absolute part length 2; each part must also pass isValidSplitPart
        // which requires either ≥3 chars or membership in the short-word allowlist.
        // This lets "tu peux" split from "tuboeux" while still blocking "ho ne"
        // from "honne" (since "ho" is not allowlisted).
        let minPartLength = 2
        guard chars.count >= 4 else { return nil }

        let spacebarNeighbors = LayoutType.active == .azerty
            ? Self.azertySpacebarNeighbors
            : Self.qwertySpacebarNeighbors
        let previous = previousWord?.lowercased()

        var candidates: [GluedWordSplit.Candidate] = []
        func candidate(left: String, right: String, usesBoundaryKey: Bool) -> GluedWordSplit.Candidate {
            GluedWordSplit.Candidate(
                left: left, right: right, usesBoundaryKey: usesBoundaryKey,
                bigram: aospTrieEngine.bigramScore(for: right, after: left),
                contextBigram: previous.map { aospTrieEngine.bigramScore(for: left, after: $0) } ?? 0,
                frequencyProduct: UInt64(aospTrieEngine.wordFrequency(left)) * UInt64(aospTrieEngine.wordFrequency(right))
            )
        }

        for splitPos in minPartLength...(chars.count - minPartLength) {
            let left = String(chars[0..<splitPos])
            let right = String(chars[splitPos...])

            // Both parts must meet the length/allowlist requirement.
            guard Self.isValidSplitPart(left), aospTrieEngine.wordExists(left) else { continue }

            // Boundary-char removal at spacebar neighbor (bigram OPTIONAL)
            if spacebarNeighbors.contains(chars[splitPos]) {
                let rightAfter = String(chars[(splitPos + 1)...])
                if Self.isValidSplitPart(rightAfter) {
                    if aospTrieEngine.wordExists(rightAfter) {
                        // Case A: both halves valid as-is
                        candidates.append(candidate(left: left, right: rightAfter, usesBoundaryKey: true))
                    } else if rightAfter.count >= 3, let c = aospTrieEngine.spellCheck(rightAfter) {
                        // Case B: right half needs spell correction (min 3 chars to avoid
                        // correcting short garbage into arbitrary words).
                        candidates.append(candidate(left: left, right: c.correction, usesBoundaryKey: true))
                    }
                }
            }

            // Direct split — REQUIRES bigram evidence (no boundary signal to fall back on)
            guard Self.isValidSplitPart(right), aospTrieEngine.wordExists(right) else { continue }
            let direct = candidate(left: left, right: right, usesBoundaryKey: false)
            if direct.hasBigram { candidates.append(direct) }
        }

        let winner = GluedWordSplit.best(candidates)
        #if DEBUG
        if let winner {
            AutocorrectDebugLog.splitEvaluation(
                word: word,
                boundaryBest: GluedWordSplit.best(candidates.filter(\.usesBoundaryKey)).map { "\($0.left) \($0.right)" },
                bigramBest: GluedWordSplit.best(candidates.filter { !$0.usesBoundaryKey }).map { "\($0.left) \($0.right)" },
                winner: "\(winner.left) \(winner.right)"
            )
        }
        #endif
        return winner
    }

}

// MARK: - Bilingual check (#1015)

// WHY an extension: the class body is at SwiftLint's 650-line budget since #1017. In the
// same file, the extension still reads the engine's private trie and frequencies.
extension TextPredictionEngine {
    /// The language this engine's dictionaries are for.
    var languageCode: String { language }

    /// This engine's trie, as the bilingual check questions it (#1015), or nil while it
    /// is not loaded. Built on every call: it is two references and a number, and the
    /// language and its frequency file change with `setLanguage`.
    var languageEvidence: TrieLanguageEvidence? {
        guard aospTrieEngine.isReady, let supported = SupportedLanguage(rawValue: language),
              frequencyDict.topCount > 0 else { return nil }
        return TrieLanguageEvidence(language: supported, trie: aospTrieEngine,
                                    scale: TrieFrequencyScale(topCount: Double(frequencyDict.topCount)))
    }
}

// MARK: - Lone letters (#977)

// WHY in an extension: the class body is at SwiftLint's 650-line budget (see below).
extension TextPredictionEngine {
    /// The language's rules for `SupplementaryLexicon.earlyAnswer`, with the layout in
    /// use and the user's learned words for the lone-letter rule. Nil without a profile.
    fileprivate var contextRules: SupplementaryLexicon.Rules? {
        profile.map {
            SupplementaryLexicon.Rules(
                profile: $0, layout: loadedLayout ?? LayoutType.active, isLearned: UserDictionary.shared.isLearned
            )
        }
    }

    /// `LoneLetterCorrection`'s decision as `correctionProposal` returns it: a kept
    /// letter is nil, a corrected one is applied at the space. It returns before the
    /// trie and its bigram rerank, which could swap the `à` a homograph rule chose for a
    /// neighbour, and before the spatial decoder.
    fileprivate func loneLetterProposal(
        _ decision: LoneLetterCorrection.Decision, for word: String, previousWord: String?
    ) -> CorrectionProposal? {
        switch decision {
        case .correct(let letter):
            #if DEBUG
            AutocorrectDebugLog.autocorrectDecision(original: word, corrected: letter, branch: "lone-letter", prevWord: previousWord)
            #endif
            return .autocorrect(letter, alternatives: [])
        case .keep:
            #if DEBUG
            AutocorrectDebugLog.autocorrectSkipped(word: word, reason: "lone-letter")
            #endif
            return nil
        }
    }
}

// MARK: - Dictionary proposal

// WHY an extension: the class body is at SwiftLint's 650-line budget (see below).
extension TextPredictionEngine {
    /// What `correctionProposal` proposes once neither the lexicon nor a context rule
    /// answered: a language override, a contextual contraction, or the trie and the
    /// spatial decoder.
    ///
    /// Seven parameters, over SwiftLint's five: they are `correctionProposal`'s own, passed on
    /// one to one from its only caller; a struct built for this one private call would only
    /// rename them.
    fileprivate func dictionaryProposal( // swiftlint:disable:this function_parameter_count
        for word: String,
        previousWord: String?,
        isAtSentenceStart: Bool,
        spatial: SpatialCorrection.Input?,
        otherLanguageKnowsWord: Bool,
        appleDictionary: AppleDictionaryWords.Conditions,
        textBefore: String?
    ) -> CorrectionProposal? {
        let applied = { (result: (correction: String, alternatives: [String])?) -> CorrectionProposal? in
            result.map { .autocorrect($0.correction, alternatives: $0.alternatives) }
        }

        // Language overrides are authoritative — return before the bigram
        // rerank can replace them. Concrete failure this prevents (#222):
        // "je lai" → override "l'ai", but the corpus tokenizes "j'ai" as ONE
        // token so bigram("ai" after "je") = 0, while bigram("lui" after "je")
        // is huge and "lui" sits at edit distance 1 of "lai" — the rerank
        // replaced the override with "lui" ("je lai fais" → "je lui fais").
        if let override = aospTrieEngine.languageOverride(for: word) {
            #if DEBUG
            AutocorrectDebugLog.autocorrectDecision(
                original: word, corrected: override.correction,
                branch: "language-override", prevWord: previousWord
            )
            #endif
            return applied(override)
        }
        // A contraction that is also a word (`ill` for `I'll`, #995) needs the
        // previous word, which only this entry point has.
        if let profile = profile,
           let contraction = contextualContraction(
               profile: profile, word: word, previousWord: previousWord, isAtSentenceStart: isAtSentenceStart
           ) {
            #if DEBUG
            AutocorrectDebugLog.autocorrectDecision(
                original: word, corrected: contraction,
                branch: "contextual-contraction", prevWord: previousWord
            )
            #endif
            return .autocorrect(contraction, alternatives: [])
        }

        // #1011: the taps, read by the spatial decoder. It comes after every authoritative
        // branch above (lexicon, overrides, contractions) and is weighed against the trie,
        // which only has the letters. When it keeps the word, the trie decides.
        // A word Apple's dictionary decided (#1102) is a known word to the decoder, which
        // then changes it only on its larger margin, as Hex's decoder treats a word
        // `UITextChecker` accepts (`AutocorrectEngine.swift:1215-1217`).
        let notes = CheckNotes()
        let trie = trieProposal(for: word, previousWord: previousWord, isAtSentenceStart: isAtSentenceStart,
                                appleDictionary: appleDictionary, notes: notes, textBefore: textBefore)
        guard let spatial else { return trie }
        return spatialProposal(for: word, previousWord: previousWord, spatial: spatial,
                               otherLanguageKnowsWord: otherLanguageKnowsWord, trie: trie, notes: notes)
    }
}

// MARK: - Curated names as targets

extension TextPredictionEngine {
    /// `word` corrected to a curated app or brand name (`CuratedNameCorrection`), in
    /// the name's casing, its apostrophe prefix kept: `l'iphon` -> "l'iPhone". Only
    /// the prefix takes a sentence-start capital, never the name: "L'iPhone", "iPhone".
    fileprivate func curatedNameCorrection(for word: String, wordToCheck: String, apostrophePrefix: String?) -> String? {
        guard let name = CuratedNameCorrection.target(for: wordToCheck, dictionaryKnows: aospTrieEngine.wordExists),
              allowsElided(name.lowercased(), after: apostrophePrefix)
        else { return nil }
        let corrected = apostrophePrefix.map { Self.capitalized($0, like: word) + name } ?? name
        #if DEBUG
        AutocorrectDebugLog.autocorrectDecision(
            original: word, corrected: corrected, branch: "curated-name", prevWord: nil
        )
        #endif
        return corrected
    }
}

// MARK: - Spatial autocorrect (#1011)

// WHY an extension: the class body is at SwiftLint's 650-line budget since #1035. In the same
// file, the extension still reads the engine's private language and dictionary.
extension TextPredictionEngine {
    /// The spatial decoder's reading of `word`'s taps, weighed against the trie's `trie`
    /// proposal: the decoder's correction when it has one the trie does not, else `trie`.
    ///
    /// `otherLanguageKnowsWord`: see `correctionProposal`; the decoder then treats the word as
    /// known (#1015). `notes`: what the trie's check left for it.
    ///
    /// Six parameters, over SwiftLint's five: `dictionaryProposal`'s own, from its only caller.
    fileprivate func spatialProposal( // swiftlint:disable:this function_parameter_count
        for word: String, previousWord: String?, spatial: SpatialCorrection.Input,
        otherLanguageKnowsWord: Bool, trie: CorrectionProposal?, notes: CheckNotes
    ) -> CorrectionProposal? {
        guard let decoder = SpatialAutocorrect.decoder(for: language) else { return trie }
        let trieCorrection = trie?.autocorrection?.correction
        // The same word up to its accents: the accents are the trie's, whose French rules
        // (#1000, #1008) know `suis arrivé` where the word-pair model may not.
        let trieWord = trieCorrection.map { SpatialDecoder.withoutAccents($0.lowercased()) }
        guard let read = SpatialCorrection.correct(
                  word, previousWord: previousWord, input: spatial, with: decoder,
                  facts: SpatialCorrection.Facts(
                      // #1261: `visualisee` is known once the trie puts its accent back.
                      isKnown: SpatialCorrection.isKnown(
                          word,
                          dictionaryKnows: otherLanguageKnowsWord || notes.knownToApple || !isUnknownToDictionary(word),
                          trieCorrection: trieCorrection
                      ),
                      isLearned: UserDictionary.shared.isLearned(word.lowercased()),
                      trieCorrection: trieCorrection,
                      trieRanking: notes.trieRanking
                  )
              ),
              SpatialDecoder.withoutAccents(read.correction.lowercased()) != trieWord else { return trie }
        let proposal = read.isSpelledByTrie
            ? accentedSpelling(of: read, like: word, previousWord: previousWord)
            : CorrectionProposal.autocorrect(read.correction, alternatives: read.alternatives)
        #if DEBUG
        let corrected = proposal.autocorrection?.correction ?? read.correction
        AutocorrectDebugLog.autocorrectDecision(
            original: word, corrected: corrected, branch: "spatial", prevWord: previousWord
        )
        AutocorrectDebugLog.noteWinnerOverride(
            word: word, best: notes.trieRanking.first, winner: corrected, reason: "spatial"
        )
        #endif
        return proposal
    }

    /// The decoder's reading in the trie's spelling, given the accents the sentence calls for,
    /// as a trie correction is (#1265, `CorrectedWordAccents`): after `a`, `marche` is `marché`.
    private func accentedSpelling(
        of read: SpatialCorrection.Result, like word: String, previousWord: String?
    ) -> CorrectionProposal {
        let lowered = read.correction.lowercased()
        let bareStart = lowered.lastIndex(of: "'").map { lowered.index(after: $0) } ?? lowered.startIndex
        let prefix = String(lowered[..<bareStart])
        guard case let .restore(accented) = aospTrieEngine.accentRestoration(
            String(lowered[bareStart...]), previousWord: previousWord
        ) else { return .autocorrect(read.correction, alternatives: read.alternatives) }
        let corrected = Self.capitalized(prefix + accented, like: word)
        return .autocorrect(corrected, alternatives: [read.correction] + read.alternatives.filter { $0 != corrected })
    }
}

/// What a word's check leaves for the spatial decoder besides its proposal. A class: the
/// check fills it in from the passes it goes through, and one check never shares it.
final class CheckNotes {
    /// `appleDictionaryVerdict` decided the word: the decoder counts it as known (#1102).
    var knownToApple = false
    /// The trie's candidates, best first, when the check got that far (#1265).
    var trieRanking: [String] = []
}

// MARK: - Apple's dictionary in English (#1102)

// WHY an extension: the class body is at SwiftLint's 650-line budget. In the same file, it
// still reads the engine's private checker, language and trie.
extension TextPredictionEngine {
    /// `AppleDictionaryWords`' verdict on `word`, asked of this engine's `UITextChecker`, or
    /// nil: the switch off, another language than English, a word the list holds (the
    /// trie's `already-valid` keeps it), or a word Apple does not know either. Costs no
    /// lookup with the switch off. On, for an English word the list lacks, one validity
    /// check of `UITextChecker`, two for a word it rejects (then the word capitalised), at
    /// the space and in the bar's preview (one check p50 7 µs, p95 91 µs on the #1101 run's
    /// partial words; never its guesses, see `SystemSpellChecking`).
    ///
    /// #1078: with « Everyday words in French » on, a French word of `FrenchEverydayWords.slang`
    /// is kept too, by the same verdict, so the spatial decoder treats it as known as well.
    private func appleDictionaryVerdict(
        for word: String, conditions: AppleDictionaryWords.Conditions
    ) -> AppleDictionaryWords.Verdict? {
        if FrenchEverydayWords.keeps(word, language: SupportedLanguage(rawValue: language),
                                     switchOn: conditions.frenchEverydayWords) {
            #if DEBUG
            AutocorrectDebugLog.note("french-everyday-word \"\(word)\"")
            #endif
            return .keep
        }
        guard conditions.switchOn, !aospTrieEngine.hasWord(word.lowercased()) else { return nil }
        return AppleDictionaryWords.verdict(
            for: word, language: SupportedLanguage(rawValue: language), conditions: conditions,
            checker: UITextCheckerSpelling(checker: textChecker, lock: textCheckerLock)
        )
    }

    /// The trie's decision for `candidates`, after `FrenchEverydayWords` (#1078): with the
    /// switch on, in French, a correction costing `maximumCost` or more of an unknown word
    /// of `minimumLength` letters or more is only offered (`kiffe` → `livre`, cost 1.26).
    /// `languageModelWeight` above 0 reranks a correction by the candidates' language-model
    /// verdict (#996, `CorrectionRanking.rerank`); at 0 this is `CorrectionRanking.decide`.
    /// After `previousWord`, a subject pronoun in French, spellings of the same letters are one
    /// reading and the better ranked is written (#1265, `ParticipleContext.expectsConjugatedVerb`).
    private func decided(
        _ candidates: [CorrectionCandidate], word: String, frenchEverydayWords: Bool, evidence: [String: Double]? = nil,
        languageModelWeight: Double = 0, after previousWord: String? = nil
    ) -> CorrectionRanking.Decision {
        let verbExpected = profile?.participleContext?.expectsConjugatedVerb(after: previousWord) ?? false
        return FrenchEverydayWords.applied(
            to: CorrectionRanking.rerank(
                candidates, evidence: evidence, languageModelWeight: languageModelWeight, verbExpected: verbExpected
            ),
            candidates: candidates, word: word,
            language: SupportedLanguage(rawValue: language), switchOn: frenchEverydayWords
        )
    }

    /// The verdict as `checkWord` returns it: nil keeps the word, and Apple's capital is
    /// a correction already decided, which the bigram rerank must leave alone.
    private func appleDictionaryCheck(
        _ verdict: AppleDictionaryWords.Verdict, for word: String, previousWord: String?
    ) -> CheckedWord? {
        switch verdict {
        case .keep:
            #if DEBUG
            AutocorrectDebugLog.autocorrectSkipped(word: word, reason: "apple-dictionary")
            #endif
            return nil
        case .spelling(let spelling):
            #if DEBUG
            AutocorrectDebugLog.autocorrectDecision(
                original: word, corrected: spelling, branch: "apple-dictionary", prevWord: previousWord
            )
            #endif
            return CheckedWord(.autocorrect(spelling, alternatives: []))
        }
    }

    /// Apple's spelling of `word` when the rule writes one (`venmo` → "Venmo"), else nil.
    /// The space bar's memory refuses a change of case alone unless told it is one
    /// (`AutocorrectRejectionMemory.commit`, `allowsCasingChange`); this is how it is told.
    func appleDictionarySpelling(of word: String, conditions: AppleDictionaryWords.Conditions) -> String? {
        guard case .spelling(let spelling)? = appleDictionaryVerdict(for: word, conditions: conditions) else {
            return nil
        }
        return spelling
    }
}

// MARK: - English capital I (#1103)

// WHY an extension: the class body is at SwiftLint's 650-line budget.
extension TextPredictionEngine {
    /// `correctionProposal` (with Apple's dictionary, #1102), then the English pronoun's capital (`EnglishCapitalI`) on the
    /// word it writes, in this engine's language. The monolingual keyboard's space bar and
    /// preview; the bilingual check applies the capital itself, on the language it decided
    /// for the word (`BilingualKeyboard.commit`), and asks each engine without it.
    func correctionProposal(
        for word: String,
        previousWord: String?,
        isAtSentenceStart: Bool,
        spatial: SpatialCorrection.Input? = nil,
        context: String?,
        appleDictionary: AppleDictionaryWords.Conditions = .off,
        capitalI: EnglishCapitalI.Conditions,
        textBefore: String? = nil
    ) -> CorrectionProposal? {
        // Apple's dictionary (#1102) decides inside the engine; the capital is then given to
        // the word the space bar is about to write.
        let proposal = correctionProposal(
            for: word, previousWord: previousWord, isAtSentenceStart: isAtSentenceStart, spatial: spatial,
            context: context, appleDictionary: appleDictionary, textBefore: textBefore
        )
        let capitalized = EnglishCapitalI.applied(
            to: proposal, typed: word, language: SupportedLanguage(rawValue: language), conditions: capitalI
        )
        #if DEBUG
        if capitalized != proposal, let written = capitalized?.autocorrection?.correction {
            AutocorrectDebugLog.autocorrectDecision(
                original: word, corrected: written, branch: "english-capital-i", prevWord: previousWord
            )
        }
        #endif
        return capitalized
    }
}

// MARK: - English word pairs for the trie (#1106)

// WHY an extension: the class body is at SwiftLint's 650-line budget.
extension TextPredictionEngine {
    /// What each trie candidate gains from the word before by the English typing model's pairs
    /// (`EnglishPairRanking.evidence`, DictusCore), or nil: another language than English, no
    /// word before, one candidate or none, or a candidate the n-grams have context for (their
    /// bigram score then decides, as before).
    ///
    /// WHY these checks before the model: `en.hextm` is mapped on first use
    /// (`SpatialAutocorrect.decoder(for:)`), and with spatial autocorrect, swipe typing and the
    /// contractions all off (a Debug build's switches: Release keeps spatial autocorrect and the
    /// contractions on, #1129), nothing else maps it. A French keyboard, or an English word the
    /// n-grams rank, never does. Once mapped, it is the one mapping every English feature
    /// shares: read-only pages, only the rows looked up resident (+0.1 MB measured, #1101).
    fileprivate func pairEvidence(for candidates: [CorrectionCandidate], previousWord: String?) -> [String: Double]? {
        guard SupportedLanguage(rawValue: language) == .english, previousWord?.isEmpty == false,
              candidates.count > 1, candidates.allSatisfy({ $0.context == 0 }) else { return nil }
        let evidence = EnglishPairRanking.evidence(
            for: candidates, previous: previousWord, language: .english,
            model: SpatialAutocorrect.decoder(for: SupportedLanguage.english.rawValue)?.model
        )
        #if DEBUG
        if let evidence {
            let gains = evidence.filter { $0.value != 0 }.sorted { $0.key < $1.key }
                .map { "\($0.key)=\(String(format: "%.2f", $0.value))" }.joined(separator: " ")
            AutocorrectDebugLog.note("trie-pairs prev=\"\(previousWord ?? "")\" \(gains)")
        }
        #endif
        return evidence
    }
}

// MARK: - Trie pass

// WHY an extension: the class body is at SwiftLint's 650-line budget; the language model's
// rerank (#996) took it over. In the same file, it still reads the engine's private rules.
extension TextPredictionEngine {
    /// The trie pass of `checkWord`. `CorrectionRanking` keeps the typed word when two
    /// candidates are equally good, rather than letting whichever the trie listed
    /// first win (#993). In English, when the n-grams know none of the candidates after
    /// the previous word, the typing model's word pairs rank them (#1106, `pairEvidence`).
    /// With the language model on (#996), it reranks a correction from `textBefore`.
    fileprivate func trieCorrection(
        of word: String,
        wordToCheck: String,
        apostrophePrefix: String?,
        previousWord: String?,
        frenchEverydayWords: Bool = false,
        textBefore: String? = nil,
        notes: CheckNotes? = nil
    ) -> CheckedWord? {
        let isCapitalized = word.first?.isUppercase == true
        let written = { (candidate: String) -> String in
            let full = (apostrophePrefix ?? "") + candidate
            return isCapitalized ? full.capitalized : full
        }
        // French never elides before a consonant: `d'cirre` is not `d'votre`. With
        // every candidate dropped, the decision keeps the typed word.
        var candidates = rankedCandidates(for: wordToCheck, previousWord: previousWord)
            .filter { allowsElided($0.word, after: apostrophePrefix) }
        let evidence = pairEvidence(for: candidates, previousWord: previousWord)
        var decision = decided(candidates, word: wordToCheck, frenchEverydayWords: frenchEverydayWords,
                               evidence: evidence, after: previousWord)
        if let modelled = languageModelVerdict(on: candidates, decision: decision, textBefore: textBefore,
                                               written: written) {
            candidates = modelled.candidates
            decision = decided(candidates, word: wordToCheck, frenchEverydayWords: frenchEverydayWords,
                               evidence: evidence, languageModelWeight: modelled.weight, after: previousWord)
        }
        notes?.trieRanking = decision.ranked
        #if DEBUG
        AutocorrectDebugLog.trieCandidates(word: word, candidates: candidates, decision: decision)
        #endif
        // The corrected word gets the accents a typed one would (#1006): `est zrrive`
        // is corrected to `arrive`, and after `est` that is `arrivé`.
        let accented = decision.proposal.map {
            CorrectedWordAccents.restored($0) { aospTrieEngine.accentRestoration($0, previousWord: previousWord) }
        }
        guard let proposal = accented?.mapWords(written) else {
            #if DEBUG
            AutocorrectDebugLog.autocorrectSkipped(word: word, reason: "no-trie-candidate")
            #endif
            return nil
        }
        #if DEBUG
        if let correction = proposal.autocorrection?.correction {
            AutocorrectDebugLog.autocorrectDecision(
                original: word, corrected: correction, branch: "trie", prevWord: previousWord
            )
            // Noted only: the line is written once the word is applied (#1265 review).
            if let written = accented?.autocorrection?.correction {
                AutocorrectDebugLog.noteWinnerOverride(
                    word: word, best: decision.ranked.first, winner: written,
                    reason: AutocorrectDebugLog.overrideReason(
                        winner: written, decision: decision, candidates: candidates, evidence: evidence
                    )
                )
            }
        } else {
            AutocorrectDebugLog.autocorrectSkipped(word: word, reason: "ambiguous-candidates")
        }
        #endif
        // A trie result is ranked with the previous word already, a suggestion included.
        return CheckedWord(proposal)
    }
}

// MARK: - Local language model (#996)

// WHY an extension: the class body is at SwiftLint's 650-line budget. The model's state is
// the class's one `languageModelSlot`; the switch that fills it is Debug-only.
extension TextPredictionEngine {
    /// What one nat of the model's log-probability is worth in `CorrectionRanking`'s score.
    /// The largest weight with no new miscorrection on the #954 runs, with a margin: es
    /// breaks at 0.0175 (docs/research/996-llm-rerank/).
    static let languageModelWeight = 0.01
    /// How many of the trie's candidates the model scores. Each reading of more than one
    /// token costs a pass over the model's output layer.
    static let languageModelCandidates = 5
    /// How many of the model's likeliest next tokens the bar looks through for words.
    static let languageModelNextWords = 24
    /// The trie frequency a one-letter word needs to be offered: `a`, `à`, `y` are above it
    /// in French and Spanish (56,700 to 63,900), the fragments the model starts words with
    /// below it in French, Spanish and German (25,500 to 44,900).
    static let languageModelLetterFrequency: UInt16 = 56_000
    /// The languages whose bar takes the model's next words. Not German: there the model
    /// offers Spanish and English words the German dictionary also lists (`Es` → `una`,
    /// `un`, `la`; `Wir` → `have`), and the right word in the top 3 falls from 18.0% to
    /// 16.4% on the #954 run (14/12). Its corrections still apply in German.
    static let languageModelNextWordLanguages: Set<String> = ["fr", "en", "es"]

    /// The model, when it is on and the bar may take its next words in this language.
    private var nextWordsModel: KeyboardLanguageModel? {
        guard Self.languageModelNextWordLanguages.contains(languageCode) else { return nil }
        return languageModelSlot.current?.model
    }

    /// Turns the language model on with `model`, or off with nil. The bench's entry; the
    /// keyboard goes through `refreshLanguageModel`.
    func setLanguageModel(_ model: KeyboardLanguageModel?, weight: Double = languageModelWeight) {
        languageModelSlot.set(model, weight: weight)
    }

    /// `candidates` with the model's verdict on the best of `decision`, each scored as the
    /// space bar would write it (`written`: casing and `j'` included), and the weight to
    /// rerank them by. A candidate it does not score counts as its worst. nil, which keeps
    /// `decision`, when there is no model, no replacement to rerank (the model never turns
    /// a kept word into a correction), no text to read, or no answer within the budget.
    fileprivate func languageModelVerdict(
        on candidates: [CorrectionCandidate], decision: CorrectionRanking.Decision, textBefore: String?,
        written: (String) -> String
    ) -> (candidates: [CorrectionCandidate], weight: Double)? {
        guard decision.replacement != nil, let textBefore, let (model, weight) = languageModelSlot.current else {
            return nil
        }
        // In a fixed order: the space bar reads the taps and the bar's preview does not, so
        // they can rank the same candidates differently, and the model's cache would then
        // miss the preview's answer and leave the space bar without one past its budget.
        let best = decision.ranked.prefix(Self.languageModelCandidates).sorted()
        guard let scores = model.logProbabilities(of: best.map(written), after: textBefore),
              let top = scores.max(), let bottom = scores.min() else { return nil }
        let verdict = Dictionary(zip(best, scores.map { $0 - top }), uniquingKeysWith: { first, _ in first })
        return (candidates.map { $0.scored(byLanguageModel: verdict[$0.word] ?? bottom - top) }, weight)
    }

    /// `predictNextWords(after:)`, with the language model's words first when it is on:
    /// those of its likeliest next words the dictionary or the user knows, then the n-gram
    /// predictions. The model does not read the dictionary (another thread may be swapping
    /// it), so the filter runs here, on the caller's thread. Waits for the model: the
    /// bench's entry; the keyboard's bar uses the variant that does not wait.
    /// - Parameters:
    ///   - textBefore: the text the language model reads, nil to leave it out.
    ///   - budget: what the model may take, nil for the model's own budget.
    func predictNextWords(after words: [String], textBefore: String?, budget: TimeInterval? = nil) -> [String] {
        let ngram = predictNextWords(after: words)
        guard let textBefore, let model = nextWordsModel else { return ngram }
        return merged(model.nextWords(after: textBefore, limit: Self.languageModelNextWords, budget: budget), ngram)
    }

    /// The bar's next words without making the caller wait for the model (#996, 14/12).
    /// Without a model, `deliver` runs at once with the n-gram's words, on the caller's
    /// thread. With one, the call returns at once and `deliver` runs on `queue`, the
    /// caller's serial queue, within `KeyboardLanguageModel.nextWordsBudget`: the model's
    /// words merged in, or the n-gram's alone past the budget. Not at all once `isCurrent`
    /// turns false: a newer keystroke publishes its own words.
    func predictNextWords(
        after words: [String], textBefore: String?, on queue: DispatchQueue,
        isCurrent: @escaping () -> Bool, deliver: @escaping ([String]) -> Void
    ) {
        let ngram = predictNextWords(after: words)
        guard let textBefore, let model = nextWordsModel else {
            deliver(ngram)
            return
        }
        model.nextWords(after: textBefore, limit: Self.languageModelNextWords, isCurrent: isCurrent) { [weak self] modelled in
            queue.async {
                guard let self, isCurrent() else { return }
                deliver(self.merged(modelled, ngram))
            }
        }
    }

    /// The model's words the dictionary or the user knows, then `ngram`, three at most.
    /// On the thread that owns the dictionary.
    private func merged(_ modelled: [String]?, _ ngram: [String]) -> [String] {
        guard let modelled else { return ngram }
        let known = modelled.filter {
            let lowered = $0.lowercased()
            // A one-letter token is mostly the start of a longer word (` w`, ` n`): it is a
            // word only where the language uses it as one, often (`a`, `à`, `y`).
            if lowered.count == 1 {
                return aospTrieEngine.wordFrequency(lowered) >= Self.languageModelLetterFrequency
            }
            return aospTrieEngine.wordExists(lowered) || UserDictionary.shared.isLearned(lowered)
        }
        var seen = Set<String>()
        return (known.prefix(3) + ngram).filter { seen.insert($0.lowercased()).inserted }.prefix(3).map { $0 }
    }

    #if DEBUG
    /// Loads or drops the model to match `KeyboardLanguageModelSwitch`. Cheap when nothing
    /// changed, so the keyboard calls it at every appearance. The load runs on the model's
    /// queue, off the main thread; until it is in, the keyboard decides as without it.
    func refreshLanguageModel() {
        let name = KeyboardLanguageModelSwitch.selectedFile
        guard name != languageModelSlot.file else { return }
        guard !name.isEmpty, let url = KeyboardLanguageModelSwitch.url(of: name) else {
            languageModelSlot.set(nil, weight: Self.languageModelWeight)
            return
        }
        let model = KeyboardLanguageModel()
        model.load {
            let start = Date()
            let opened = LocalLanguageModel.open(path: url.path)
            // The debug log says why a model that was asked for is not there.
            let outcome = opened != nil ? "loaded in \(Int(Date().timeIntervalSince(start) * 1000)) ms"
                : LocalLanguageModel.isAvailable ? "cannot open \(url.path)" : "this build has no llama.cpp"
            AutocorrectDebugLog.note("language model \(name): \(outcome)")
            return opened
        }
        languageModelSlot.set(model, weight: Self.languageModelWeight, file: name)
    }
    #endif
}
