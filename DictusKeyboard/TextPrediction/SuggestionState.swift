// DictusKeyboard/TextPrediction/SuggestionState.swift
// Observable state for the suggestion bar UI, bridging TextPredictionEngine to SwiftUI.
import UIKit
import DictusCore

/// The current mode of the suggestion bar.
///
/// WHY an enum:
/// The suggestion bar displays different content depending on context:
/// - idle: empty bar (user just typed a space or field is empty)
/// - completions: showing word completions for partial input
/// - corrections: showing spell corrections for a complete misspelled word
/// The UI layer uses this to style the bar differently per mode.
enum SuggestionMode {
    case idle
    case completions
    case corrections
    case candidates       // Typed word kept: candidates offered for a tap, none applied on space (#993)
    case predictions      // After space: showing n-gram predicted next words
    case undoAvailable    // After autocorrect: showing undo option for previous correction
    case swipePreview     // While swiping: what the path reads as so far (#948)
    case swipeAlternatives // After a swipe: its other readings, a tap replaces the word (#948)
}

/// Tracks the last autocorrection so the user can undo it.
///
/// WHY:
/// Autocorrect can be wrong. iOS convention is that tapping the suggestion bar
/// after an autocorrection undoes it. We store the original + corrected word
/// and whether a space was auto-inserted, so undo can restore exact state.
struct AutocorrectState {
    let originalWord: String
    let correctedWord: String
    let insertedSpace: Bool
}

/// Observable suggestion state for SwiftUI binding.
///
/// WHY ObservableObject:
/// The suggestion bar is a SwiftUI view that needs to reactively update when
/// suggestions change. @Published properties trigger SwiftUI re-renders
/// automatically when the engine produces new suggestions.
///
/// WHY a separate class from TextPredictionEngine:
/// Separation of concerns: TextPredictionEngine is pure logic (testable without UI),
/// SuggestionState is the UI-facing adapter that holds @Published state and
/// handles UITextDocumentProxy interaction.
class SuggestionState: ObservableObject {

    /// Process-wide shared instance.
    /// Per-controller instances were being retained by SwiftUI's @ObservedObject backing
    /// store past their owning KeyboardViewController.deinit (#134). Sharing makes the
    /// leak no-op since all observers point to the same instance — only one keyboard
    /// is visible at a time.
    static let shared = SuggestionState()

    @Published var suggestions: [String] = []
    @Published var mode: SuggestionMode = .idle
    @Published var currentWord: String = ""

    /// Tracks an autocorrection that can be undone by tapping the suggestion bar.
    /// Set when autocorrect fires on space, cleared on next space or undo tap.
    @Published var pendingUndo: AutocorrectState?

    /// Where in the current document the user refused an autocorrection (#872).
    /// The bar reads it too, so it never previews a correction space will not make.
    let rejectionMemory = AutocorrectRejectionMemory()

    /// Policy derived from the host field's input traits (#200).
    /// Refreshed on the main thread by DictusKeyboardBridge/KeyboardViewController
    /// whenever the field can have changed (appearance, text/selection change,
    /// each keystroke). Cached here because updateAsync/updatePredictions run on
    /// a background queue and cannot read UITextDocumentProxy themselves.
    var hostPolicy: HostFieldPolicy = .allowed

    /// When the English pronoun takes its capital (#1103, `EnglishCapitalI`): the
    /// Experiments switch, set at each appearance (`DictusKeyboardBridge.refreshExperiments`),
    /// and whether the host field capitalises, read with `hostPolicy` and cached here for
    /// the same reason: the preview runs on the background queue.
    var englishCapitalI = EnglishCapitalI.Conditions.off

    /// Whether `proxy`'s field capitalises: anything but `.none`. A host that says nothing
    /// capitalises sentences, as `DictusKeyboardBridge.updateCapitalization` assumes.
    static func addsCapitals(_ proxy: UITextDocumentProxy) -> Bool {
        guard let type = proxy.autocapitalizationType else { return true }
        return type != .none
    }

    /// Decides `hostPolicy` across the readings of one field, so a host that turns
    /// autocorrection off mid-field (after an @ mention, #1004, or a paste, #1127) does
    /// not turn Dictus's off.
    /// Main thread only, like the proxy it reads.
    private var hostPolicyTracker = HostFieldPolicyTracker()

    /// Shared engine — heavy resources (frequency dict, trie) are process-wide singletons
    /// to avoid the per-controller leak documented in #134.
    private let engine = TextPredictionEngine.shared

    /// The engine of the bar: the shared one, or on a bilingual keyboard (#1015) the
    /// engine of the language window's language. Only that language is asked per letter.
    private var typingEngine: TextPredictionEngine {
        BilingualAutocorrect.current?.typingEngine ?? engine
    }

    /// The correction the bar previews for `partial`: what the space bar will do, in the
    /// bar's language and, on a bilingual keyboard, with the other language's check. `retype`
    /// is what the refusals at this place say (#1264): nothing for the word they were made
    /// on, the corrector's answer without the refused corrections for another.
    /// `policy` is the host field's, read on the main thread: it says whether the language
    /// model may read `context` (#996). On the suggestion queue, the model runs here at every
    /// keystroke, so by the space the finished word's answer is usually cached.
    private func previewProposal(_ partial: String, previousWord: String?, context: String,
                                 retype: AutocorrectRetype?, policy: HostFieldPolicy) -> CorrectionProposal? {
        if retype?.isIdentical == true { return nil }
        let proposal = previewProposal(partial, previousWord: previousWord, context: context, policy: policy)
        guard let retype else { return proposal }
        return retype.applied(to: proposal, typed: partial)
    }

    private func previewProposal(
        _ partial: String, previousWord: String?, context: String, policy: HostFieldPolicy
    ) -> CorrectionProposal? {
        let atStart = ProperNounGuard.isAtSentenceStart(context: context, word: partial)
        let appleDictionary = AppleDictionaryAutocorrect.conditions
        let capitalI = englishCapitalI
        let textBefore = LanguageModelContext.text(before: partial, in: context, policy: policy)
        if let bilingual = BilingualAutocorrect.current {
            return bilingual.preview(partial, previousWord: previousWord, isAtSentenceStart: atStart, context: context,
                                     appleDictionary: appleDictionary, capitalI: capitalI, textBefore: textBefore)
        }
        return engine.correctionProposal(for: partial, previousWord: previousWord, isAtSentenceStart: atStart,
                                         context: context, appleDictionary: appleDictionary, capitalI: capitalI,
                                         textBefore: textBefore)
    }

    private init() {}

    /// Serial background queue for suggestion computation.
    /// WHY serial: Ensures suggestion computations don't race each other.
    /// WHY .userInitiated: Suggestions are user-facing but not blocking the touch pipeline.
    private let suggestionQueue = DispatchQueue(
        label: "com.pivi.dictus.suggestions",
        qos: .userInitiated
    )

    /// Current in-flight suggestion work. Cancelled when a new keystroke arrives.
    /// WHY DispatchWorkItem: Thread-safe cancellation built into GCD.
    /// Without coalescing, rapid typing queues 6-10 suggestion computations per second,
    /// all running to completion. With coalescing, only the latest keystroke runs.
    private var currentSuggestionWork: DispatchWorkItem?

    /// Advanced by every request and by a swipe's bar (#948), on the main thread. Each
    /// queued publication carries the value its request took and publishes only while it
    /// is still the latest: `currentSuggestionWork?.isCancelled` alone reads the newest
    /// request's state, not its own, so an older result could still land after a newer
    /// request. Thread-safe, because the language model's next words (#996) read it on
    /// another thread too.
    private let publication = KeystrokeGeneration()

    /// The host field's policy for the proxy's current traits (#200, #1004).
    /// Returns it without storing it: callers compare it to `hostPolicy` first.
    ///
    /// - Parameter fieldFocused: the keyboard is appearing, so this reading is the
    ///   field's focus reading.
    func readHostPolicy(from proxy: UITextDocumentProxy, fieldFocused: Bool = false) -> HostFieldPolicy {
        if fieldFocused { hostPolicyTracker.fieldFocused() }
        let traits = HostInputTraits.traits(for: proxy)
        let policy = hostPolicyTracker.policy(
            for: traits,
            document: DictusTextProxyIdentity.documentIdentifier(of: proxy)?.uuidString,
            text: (proxy.documentContextBeforeInput ?? "") + (proxy.documentContextAfterInput ?? "")
        )
        lastHostReading = (traits, hostPolicyTracker.lastDecision)
        return policy
    }

    /// The traits and the tracker's decision behind the last `readHostPolicy`, which the
    /// Release log writes when the policy changes (#1127).
    private(set) var lastHostReading: (traits: HostFieldTraits, decision: HostFieldPolicyTracker.Decision)?

    /// Whether autocorrect is enabled (reads from App Group shared preferences).
    var autocorrectEnabled: Bool {
        KeyboardFeatureSettings().autocorrect
    }

    /// Whether a space may correct the word at all: the general switch and the field
    /// (`KeyboardFeatureSettings.autocorrectRuns`). Every correction feature acts inside it.
    var autocorrectRuns: Bool {
        KeyboardFeatureSettings().autocorrectRuns(hostAllowsAutocorrect: hostPolicy.autocorrectAllowed)
    }

    /// Updates suggestions based on the current text input state.
    ///
    /// Called on every keystroke from the keyboard view.
    ///
    /// HOW IT WORKS:
    /// 1. Extract the last partial word from the text before the cursor
    /// 2. Check spell correction engine (same engine that fires on space)
    /// 3. If correction found: show [original | **correction** | alternative] (standard mobile layout)
    /// 4. If no correction: show UITextChecker completions
    /// 5. If no partial word (after space/newline), go idle
    ///
    /// WHY show correction in bar:
    /// The bar must preview what space will do. Standard iOS keyboard behavior:
    /// center slot (bold) = what gets auto-applied on space. If the bar shows
    /// completions but space applies a different correction, that's confusing.
    func update(proxy: UITextDocumentProxy) {
        // Host field traits gate (#200): search/URL/email fields get no suggestions.
        hostPolicy = readHostPolicy(from: proxy)
        englishCapitalI.hostAddsCapitals = Self.addsCapitals(proxy)
        guard hostPolicy.suggestionsAllowed else {
            clear()
            return
        }

        guard let context = proxy.documentContextBeforeInput, !context.isEmpty else {
            clear()
            return
        }

        // If text ends with space or newline, no partial word to complete.
        // Don't clear predictions — they were set by handleSpace()/updatePredictions().
        if let lastChar = context.last, lastChar.isWhitespace || lastChar.isNewline {
            if mode != .predictions {
                clear()
            }
            return
        }

        // Extract the last word using substring enumeration
        let partial = extractLastWord(from: context)
        guard !partial.isEmpty else {
            clear()
            return
        }

        currentWord = partial

        // Guard: skip spell correction for tokens containing digits (#74)
        let containsDigit = partial.unicodeScalars.contains {
            CharacterSet.decimalDigits.contains($0)
        }
        if containsDigit {
            // Show completions only (no corrections) for numeric tokens
            let completions = typingEngine.suggestions(for: partial)
            suggestions = completions.isEmpty ? [] : completions
            mode = completions.isEmpty ? .idle : .completions
            return
        }

        // Extract previous word for n-gram context boosting
        let previousWord = extractPreviousWord(from: context, currentWord: partial)

        // Check spell correction first (mirrors what handleSpace will do)
        let proposal = autocorrectEnabled
            ? previewProposal(partial, previousWord: previousWord, context: context,
                              retype: rejectionMemory.retype(context: context), policy: hostPolicy)
            : nil
        if let result = proposal?.autocorrection,
           isVisibleCorrection(result.correction, of: partial) {
            // Standard mobile layout: [original | correction (bold) | alternative],
            // with a learned word claiming the third slot when it extends what
            // was typed (#346). Slot 1 stays the corrector's — see the comment
            // on `correctionsRow`.
            suggestions = LearnedWordCompletions.correctionsRow(
                typedWord: partial,
                correction: result.correction,
                alternative: result.alternatives.first,
                learnedWords: UserDictionary.shared.learnedWordsByLastUsed
            )
            mode = .corrections
            return
        }

        // The corrector kept the typed word but has candidates (#993): offer them.
        if let row = proposal?.suggestionRow(typedWord: partial) {
            suggestions = row
            mode = .candidates
            return
        }

        // No correction — show word completions
        let completions = typingEngine.suggestions(for: partial)
        if completions.isEmpty {
            suggestions = []
            mode = .idle
        } else {
            suggestions = completions
            mode = .completions
        }
    }

    /// Async suggestion update: takes pre-read context string (read on main thread),
    /// then dispatches computation to background. Cancels previous in-flight work.
    ///
    /// WHY a separate method from update(proxy:):
    /// update(proxy:) reads UITextDocumentProxy directly and runs synchronously on main.
    /// updateAsync takes a pre-read context string so the heavy computation
    /// (extractLastWord + engine lookups) runs on a background queue.
    /// The synchronous update() is still used by delete/undo paths where fresh proxy
    /// context is needed immediately.
    func updateAsync(context: String?) {
        // Host field traits gate (#200): reads the cached policy — this method
        // dispatches to a background queue and cannot touch the proxy itself.
        guard hostPolicy.suggestionsAllowed else {
            clearDroppingPending()
            return
        }

        guard let context = context, !context.isEmpty else {
            clearDroppingPending()
            return
        }

        // If text ends with whitespace, no partial word to complete.
        // BUT don't clear if we're showing predictions — handleSpace() already
        // triggered updatePredictions(), and clearing here would race with the
        // async prediction result. Predictions are the correct state after space.
        if let lastChar = context.last, lastChar.isWhitespace || lastChar.isNewline {
            if mode != .predictions && mode != .undoAvailable {
                clear()
            }
            return
        }

        // Cancel previous in-flight computation
        currentSuggestionWork?.cancel()

        // Read on the main thread, like the context: the memory is not thread-safe.
        let retype = rejectionMemory.retype(context: context)
        let policy = hostPolicy

        let ticket = publication.advance()
        let work = DispatchWorkItem { [weak self] in
            guard let self = self else { return }

            let partial = self.extractLastWord(from: context)
            guard !partial.isEmpty else {
                DispatchQueue.main.async { self.clearUnlessSuperseded(ticket) }
                return
            }

            // Guard: skip spell correction for tokens containing digits (#74)
            let containsDigit = partial.unicodeScalars.contains {
                CharacterSet.decimalDigits.contains($0)
            }
            if containsDigit {
                let completions = self.typingEngine.suggestions(for: partial)
                DispatchQueue.main.async { [weak self] in
                    guard let self = self else { return }
                    // Superseded by a newer request or a swipe's bar (#948).
                    guard self.publication.isCurrent(ticket) else { return }
                    self.currentWord = partial
                    self.suggestions = completions.isEmpty ? [] : completions
                    self.mode = completions.isEmpty ? .idle : .completions
                }
                return
            }

            // Extract previous word for n-gram context boosting
            let previousWord = self.extractPreviousWord(from: context, currentWord: partial)

            // Check spell correction first (mirrors what handleSpace will do)
            let proposal: CorrectionProposal?
            if self.autocorrectEnabled {
                proposal = self.previewProposal(partial, previousWord: previousWord, context: context,
                                                retype: retype, policy: policy)
            } else {
                proposal = nil
            }
            let spellResult = proposal?.autocorrection

            // Compute completions as fallback
            let completions = self.typingEngine.suggestions(for: partial)

            // Snapshot the learned set here rather than in the main-thread block
            // below: it is the same background queue `suggestions(for:)` already
            // reads it on, and the corrections row must be built from the same
            // view of the dictionary the completions were.
            let learnedWords = UserDictionary.shared.learnedWordsByLastUsed

            // Publish on main thread (required for @Published)
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                // Check cancellation before publishing stale results
                guard !(self.currentSuggestionWork?.isCancelled ?? true) else { return }
                guard self.publication.isCurrent(ticket) else { return }

                self.currentWord = partial

                // Undo available: show original word as first slot, fill remaining with completions
                if let undo = self.pendingUndo {
                    var undoSuggestions = [undo.originalWord]
                    undoSuggestions.append(contentsOf: completions.prefix(2))
                    self.suggestions = undoSuggestions
                    self.mode = .undoAvailable
                } else if let result = spellResult,
                   self.isVisibleCorrection(result.correction, of: partial) {
                    // Spell correction (standard mobile layout), third slot to a
                    // learned word when one extends the typed prefix (#346).
                    // Same function as the sync path so the two agree.
                    self.suggestions = LearnedWordCompletions.correctionsRow(
                        typedWord: partial,
                        correction: result.correction,
                        alternative: result.alternatives.first,
                        learnedWords: learnedWords
                    )
                    self.mode = .corrections
                } else if let row = proposal?.suggestionRow(typedWord: partial) {
                    // Kept as typed, candidates offered for a tap (#993).
                    self.suggestions = row
                    self.mode = .candidates
                } else if !completions.isEmpty {
                    self.suggestions = completions
                    self.mode = .completions
                } else {
                    self.suggestions = []
                    self.mode = .idle
                }
            }
        }

        currentSuggestionWork = work
        suggestionQueue.async(execute: work)
    }

    /// Delegates spell-checking to the engine.
    /// Returns the best correction and alternatives for a misspelled word, or nil if correct.
    func performSpellCheck(_ word: String) -> (correction: String, alternatives: [String])? {
        return engine.spellCheck(word)
    }

    /// Spell check with optional previous word context for n-gram boosting.
    /// When previousWord is provided, correction candidates are reranked by bigram frequency.
    /// isAtSentenceStart drives the proper-noun guard (#199); defaults to true
    /// (conservative — corrections stay enabled for callers without position info).
    func performSpellCheck(
        _ word: String,
        previousWord: String?,
        isAtSentenceStart: Bool = true,
        context: String
    ) -> (correction: String, alternatives: [String])? {
        return engine.spellCheck(
            word, previousWord: previousWord, isAtSentenceStart: isAtSentenceStart, context: context
        )
    }

    /// The elision the previous word and `word` make across a mistyped space (#1006). On a
    /// bilingual keyboard (#1015), also the contraction `word` shows the previous word was
    /// (`its a` -> `it's a`). The space bar replaces both words with it.
    func elisionAcrossSpace(previousWord: String, word: String) -> String? {
        engine.elisionAcrossSpace(previousWord: previousWord, word: word)
            ?? BilingualAutocorrect.current?.contractionAcrossSpace(previousWord: previousWord, word: word)
    }

    /// What `performSpellCheck(_:previousWord:isAtSentenceStart:)` decides, plus the
    /// corrections the bar offers when the typed word is kept (#993). The space bar
    /// applies only its autocorrection; the learning site reads whether corrections
    /// were offered.
    ///
    /// On a bilingual keyboard (#1015) this is the word's commit: it votes and moves the
    /// language window, so call it once per committed word. `context` is the document
    /// before the cursor, which the check reads the words before from. On a monolingual
    /// keyboard the language model reads it too, where the host field allows it (#996).
    func correctionProposal(
        _ word: String,
        previousWord: String?,
        isAtSentenceStart: Bool,
        spatial: SpatialCorrection.Input? = nil,
        context: String
    ) -> CorrectionProposal? {
        let appleDictionary = AppleDictionaryAutocorrect.conditions
        let textBefore = LanguageModelContext.text(before: word, in: context, policy: hostPolicy)
        if let bilingual = BilingualAutocorrect.current {
            return bilingual.commit(word, previousWord: previousWord, isAtSentenceStart: isAtSentenceStart,
                                    spatial: spatial, context: context, appleDictionary: appleDictionary,
                                    capitalI: englishCapitalI, textBefore: textBefore)
        }
        return engine.correctionProposal(
            for: word, previousWord: previousWord, isAtSentenceStart: isAtSentenceStart, spatial: spatial,
            context: context, appleDictionary: appleDictionary, capitalI: englishCapitalI, textBefore: textBefore
        )
    }

    /// `proposal`, what `correctionProposal` just decided for `word`, with the English
    /// context choice applied (#1104, `TextPredictionEngine.contractionChoice`): on the
    /// bilingual check, only when it decided the word English. Unchanged with its switch off.
    func contractionChoice(
        applyingTo proposal: CorrectionProposal?, for word: String, context: String,
        isAtSentenceStart: Bool, hostAddsCapitals: Bool
    ) -> CorrectionProposal? {
        guard ContractionChoice.isOn else { return proposal }
        if let bilingual = BilingualAutocorrect.current {
            return bilingual.contractionChoice(applyingTo: proposal, for: word, context: context,
                                               isAtSentenceStart: isAtSentenceStart, hostAddsCapitals: hostAddsCapitals)
        }
        return engine.contractionChoice(applyingTo: proposal, for: word, context: context,
                                        isAtSentenceStart: isAtSentenceStart, hostAddsCapitals: hostAddsCapitals)
    }

    /// The English revision of the word before `word` (#1104): `well see` -> `we'll see`.
    /// Nil with the switch off, outside English, or unless the text before `word` still ends
    /// as the space bar left it (`anchor`).
    func contractionRevision(
        context: String, word: String, anchor: String?, hostAddsCapitals: Bool
    ) -> EnglishContextChoice.Revision? {
        guard ContractionChoice.isOn else { return nil }
        if let bilingual = BilingualAutocorrect.current {
            return bilingual.contractionRevision(context: context, word: word, anchor: anchor,
                                                 hostAddsCapitals: hostAddsCapitals)
        }
        return engine.contractionRevision(context: context, word: word, anchor: anchor,
                                          hostAddsCapitals: hostAddsCapitals)
    }

    /// The rules the word after decides (#980), for `previous` then `word`, both as typed: the
    /// language's `retroactiveHomographs` (French only), and in a bilingual keyboard only when
    /// both words were decided French. None with the switch off.
    func retroactiveRules(previous: String, word: String) -> [ContextualHomograph] {
        guard RetroactiveChoice.isOn else { return [] }
        if let bilingual = BilingualAutocorrect.current {
            return bilingual.retroactiveRules(previous: previous, word: word)
        }
        return engine.retroactiveRules
    }

    /// Reads the contacts + text replacements lexicon (#873) and hands it to the
    /// engine. `requestSupplementaryLexicon` needs neither Contacts permission nor
    /// Full Access.
    func refreshSupplementaryLexicon(from controller: UIInputViewController) {
        controller.requestSupplementaryLexicon { [engine] lexicon in
            let entries = lexicon.entries.map { (userInput: $0.userInput, documentText: $0.documentText) }
            let supplementary = SupplementaryLexicon(entries: entries)
            #if DEBUG
            AutocorrectDebugLog.note(
                "lexicon loaded: \(supplementary.shortcutCount) shortcuts, \(supplementary.wordCount) words"
            )
            #endif
            engine.setSupplementaryLexicon(supplementary)
            BilingualAutocorrect.setSupplementaryLexicon(supplementary)
        }
    }

    /// Whether the bar previews `correction` for `word`. A casing-only change is
    /// shown where the space bar applies it (`allowsCasingChange`).
    private func isVisibleCorrection(_ correction: String, of word: String) -> Bool {
        correction != word
            && (correction.lowercased() != word.lowercased() || allowsCasingChange(correction, of: word))
    }

    /// Whether the space bar may write `proposal` for `word` when it only changes the case,
    /// which `AutocorrectRejectionMemory.commit` otherwise refuses: a lexicon word (#873,
    /// `zofiak` -> "Zofiak"), or Apple's capital for an English word (#1102, `venmo` ->
    /// "Venmo"), asked of the bar's engine, which after a commit is the language decided,
    /// or the English pronoun's capital (#1103, `i` -> "I"), only while that rule acts.
    func allowsCasingChange(_ proposal: String?, of word: String) -> Bool {
        guard let proposal else { return false }
        if isInSupplementaryLexicon(word) { return true }
        if englishCapitalI.allowsCasingChange(proposal, of: word) { return true }
        let appleDictionary = AppleDictionaryAutocorrect.conditions
        guard appleDictionary.switchOn else { return false }
        return typingEngine.appleDictionarySpelling(of: word, conditions: appleDictionary) == proposal
    }

    /// The phrase that replaces `word` when it is one of the user's text replacement
    /// shortcuts (#1022). Whether the field lets it expand is `hostPolicy`'s call.
    func textReplacement(for word: String) -> String? {
        engine.textReplacement(for: word)
    }

    /// Whether the lexicon decides `word` (#873). The space handler asks so it
    /// can apply a casing-only replacement (`zofiak` -> "Zofiak").
    func isInSupplementaryLexicon(_ word: String) -> Bool {
        engine.lexiconDecision(for: word) != nil
    }

    // MARK: - Swipe typing (#948)

    /// The swipe under way reads as `word` so far: the bar shows it alone. Any completion
    /// still being computed for the word before the swipe is dropped.
    func showSwipePreview(_ word: String?) {
        currentSuggestionWork?.cancel()
        publication.advance()
        currentWord = ""
        suggestions = word.map { [$0] } ?? []
        mode = .swipePreview
    }

    /// A swipe typed its word: the bar offers its other readings, already in slot order.
    func showSwipeAlternatives(_ words: [String]) {
        currentSuggestionWork?.cancel()
        publication.advance()
        currentWord = ""
        suggestions = words
        mode = words.isEmpty ? .idle : .swipeAlternatives
    }

    /// A background computation found nothing to show: the bar empties, unless a newer
    /// request or a swipe's bar (#948) has replaced that computation since. Main thread.
    private func clearUnlessSuperseded(_ ticket: Int) {
        guard publication.isCurrent(ticket) else { return }
        clear()
    }

    /// Empties the bar for good: a result still being computed for an earlier request is
    /// dropped instead of landing after it (review of #948). Not for the whitespace path of
    /// `updateAsync`, which leaves a pending prediction to arrive.
    func clearDroppingPending() {
        currentSuggestionWork?.cancel()
        publication.advance()
        clear()
    }

    /// Resets the suggestion state to idle.
    func clear() {
        suggestions = []
        mode = .idle
        currentWord = ""
    }

    /// Updates the prediction engine's language. Runs on every keyboard appearance.
    func setLanguage(_ lang: String) {
        engine.setLanguage(lang)
        // #1297: the words learned by repetition are compared with this language's common
        // words, the ones the engine already holds. A copy of a value, read off this thread.
        let words = engine.frequencyDict
        LearnedWordDoubts.shared.prepare(language: lang) { words.entries }
        BilingualAutocorrect.follow(primary: lang, engine: engine)
        #if DEBUG
        AutocorrectDebugLog.switches(BilingualAutocorrect.debugSwitches(.forKeyboard()))
        engine.refreshLanguageModel()
        #endif
    }

    /// Whether the active language's dictionary does not know this word (#287).
    /// The word-boundary learning site asks before recording anything.
    func isUnknownToDictionary(_ word: String) -> Bool {
        engine.isUnknownToDictionary(word)
    }

    /// Attempts the user dictionary's one-shot prune (#287). Call from a moment
    /// with a dictionary already mounted and no load pending — see the engine.
    func pruneUserDictionaryIfPossible(trigger: String) {
        engine.pruneUserDictionaryIfPossible(trigger: trigger)
    }

    // MARK: - N-gram Predictions

    /// Updates suggestion bar with n-gram predicted next words.
    /// Called after space insertion (handleSpace) and after prediction tap (chaining).
    ///
    /// WHY a separate method from update/updateAsync:
    /// Predictions use a different data path: instead of extracting the current partial
    /// word and running spell check, we extract the last 1-2 complete words and query
    /// the n-gram engine. The result is displayed in .predictions mode, not .corrections.
    func updatePredictions(context: String?) {
        // Host field traits gate (#200): no next-word predictions in search/URL fields.
        guard hostPolicy.suggestionsAllowed else {
            clearDroppingPending()
            return
        }

        guard let context = context, !context.isEmpty else {
            clearDroppingPending()
            return
        }

        // Cancel any in-flight completion work
        currentSuggestionWork?.cancel()
        // What the language model may read (#996), decided on the main thread.
        let modelText = LanguageModelContext.text(beforeCursor: context, policy: hostPolicy)

        let ticket = publication.advance()
        let work = DispatchWorkItem { [weak self] in
            guard let self = self else { return }

            // Extract last 1-2 complete words from context
            let words = self.extractLastWords(from: context, count: 2)
            guard !words.isEmpty else {
                DispatchQueue.main.async { self.clearUnlessSuperseded(ticket) }
                return
            }

            // With the language model on (#996), its words come later, within 50 ms,
            // and this queue is free meanwhile. The bar keeps what it shows until then:
            // one publication, never the n-gram's words replaced a moment later. A
            // keystroke typed before they come drops them.
            let publication = self.publication
            self.typingEngine.predictNextWords(
                after: words, textBefore: modelText, on: self.suggestionQueue,
                isCurrent: { publication.isCurrent(ticket) },
                deliver: { [weak self] predictions in
                    print("[SuggestionState] updatePredictions context=\(words) results=\(predictions)")
                    DispatchQueue.main.async { self?.publishPredictions(predictions, ticket: ticket) }
                }
            )
        }

        currentSuggestionWork = work
        suggestionQueue.async(execute: work)
    }

    /// Shows `predictions` after a space, unless a newer request has replaced theirs.
    /// Main thread.
    private func publishPredictions(_ predictions: [String], ticket: Int) {
        // The work item, not the model's answer, is what a newer keystroke cancels.
        guard !(currentSuggestionWork?.isCancelled ?? true) else { return }
        guard publication.isCurrent(ticket) else { return }

        if let undo = pendingUndo {
            var undoSuggestions = [undo.originalWord]
            undoSuggestions.append(contentsOf: predictions.prefix(2))
            suggestions = undoSuggestions
            mode = .undoAvailable
        } else if predictions.isEmpty {
            suggestions = []
            mode = .idle
        } else {
            suggestions = Array(predictions.prefix(3))
            mode = .predictions
        }
    }

    /// Extracts the last N complete words from text context.
    /// Used for n-gram context: "Je suis en " -> ["suis", "en"]
    ///
    /// WHY not reuse extractLastWord: that returns the partial word being typed
    /// (before cursor, no trailing space). For predictions, we need the complete
    /// words before the space -- the n-gram engine looks up what comes AFTER these words.
    private func extractLastWords(from text: String, count: Int) -> [String] {
        var words: [String] = []
        text.enumerateSubstrings(in: text.startIndex..., options: .byWords) { substring, _, _, _ in
            if let word = substring {
                words.append(word)
            }
        }
        let start = max(0, words.count - count)
        return Array(words[start...])
    }

    // MARK: - Private

    /// Extract the word before the current partial word in the text context.
    /// "Je sui" with currentWord "sui" returns "Je".
    /// "J'ai un prblm" with currentWord "prblm" returns "un".
    ///
    /// WHY not just split on spaces: Swift's enumerateSubstrings handles
    /// Unicode word boundaries correctly (apostrophes, hyphens, etc.).
    private func extractPreviousWord(from text: String, currentWord: String) -> String? {
        var words: [String] = []
        text.enumerateSubstrings(in: text.startIndex..., options: .byWords) { substring, _, _, _ in
            if let word = substring {
                words.append(word)
            }
        }
        // The last word should be currentWord; the one before it is previousWord
        guard words.count >= 2, words.last?.lowercased() == currentWord.lowercased() else {
            return nil
        }
        return words[words.count - 2]
    }

    /// Extracts the last word from a text context string.
    ///
    /// WHY manual extraction:
    /// We use Swift's built-in word boundary detection via enumerateSubstrings
    /// to correctly handle Unicode, apostrophes in French (l'homme), and
    /// other edge cases. This is more reliable than splitting on spaces.
    private func extractLastWord(from text: String) -> String {
        var lastWord = ""
        text.enumerateSubstrings(in: text.startIndex..., options: .byWords) { substring, _, _, _ in
            if let word = substring {
                lastWord = word
            }
        }
        return lastWord
    }
}
