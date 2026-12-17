// DictusKeyboard/DictusKeyboardBridge.swift
// Delegate bridge from giellakbd-ios GiellaKeyboardView key events to Dictus text actions.
// Created for Phase 18 Plan 02 -- wires the vendored UICollectionView keyboard
// to textDocumentProxy operations. Haptic and key sound both fire on touchDown in
// GiellaKeyboardView, not here (#286).

import UIKit
import DictusCore

/// Adapts `UITextDocumentProxy` to DictusCore's `TextDocumentEditing` seam (#530).
///
/// An adapter rather than an extension because `UITextDocumentProxy` is itself a
/// protocol, and Swift does not allow a protocol to be given a retroactive
/// conformance to another one. It lives in this file rather than its own so that
/// adding the seam needs no change to the Xcode project.
///
/// Holds the controller weakly, as the bridge does, and reads `textDocumentProxy`
/// through it on every call: the proxy is only valid for the current input context,
/// so caching it would outlive the field it belongs to.
final class ProxyDocumentEditor: TextDocumentEditing {

    private weak var controller: UIInputViewController?

    init(controller: UIInputViewController?) {
        self.controller = controller
    }

    var contextBeforeInput: String? {
        #if DEBUG
        // The counting sites read through this adapter, so the #530 cost instrument
        // has to sample here too — otherwise moving them behind the seam would have
        // silently stopped measuring the reads that matter most.
        let start = DispatchTime.now().uptimeNanoseconds
        defer { MirrorReadCost.sample(nanos: DispatchTime.now().uptimeNanoseconds - start) }
        #endif
        return controller?.textDocumentProxy.documentContextBeforeInput
    }

    func deleteBackward() {
        controller?.textDocumentProxy.deleteBackward()
    }

    func insertText(_ text: String) {
        controller?.textDocumentProxy.insertText(text)
    }
}

// WHY the type_body_length exemption on the class below (#1025): once #1028's trackpad
// landed, the return key's hooks (#1023) took the body to 654 lines of the 650-line budget.
// Those hooks are seven lines that have to sit in it: a property observer, an early return
// and two calls in existing methods. The threshold's rationale in .swiftlint.yml is to
// catch a NEW type ballooning, not to police the large classes that already exist, as for
// UnifiedAudioEngine (#417); moving tested methods out to an extension to make room is a
// restructuring this PR does not owe. Scoped to this class, and only to it.

/// Adapts GiellaKeyboardView delegate callbacks into Dictus keyboard actions.
///
/// WHY a separate bridge class (not making KeyboardViewController the delegate):
/// 1. Single Responsibility: The bridge handles ONLY key event translation.
///    KeyboardViewController handles view lifecycle, height, and hosting.
/// 2. Testability: The bridge can be tested in isolation with a mock proxy.
/// 3. Decoupling: If the vendored delegate protocol changes, only this file changes.
///
/// The bridge receives key events from the UICollectionView keyboard and:
/// - Inserts/deletes text via textDocumentProxy
/// - Manages shift/capslock page state on the keyboard view
/// - Handles auto-full-stop (double-space -> period)
///
/// It emits no key click. The click and the key-tap haptic both fire on touchDown in
/// GiellaKeyboardView, the only layer that knows when a finger lands. The bridge hears
/// about a key once its action is due, and for every letter that is on touchUp —
/// sounding the click from here is what made typing feel out of sync with the
/// haptic (#286). The haptics that remain here are the ones with no touchDown to
/// attach to: the cursor-movement tick, and the emoji toggle's own feedback.
final class DictusKeyboardBridge: NSObject, // swiftlint:disable:this type_body_length
    GiellaKeyboardViewDelegate,
    GiellaKeyboardViewKeyboardKeyDelegate {
    // MARK: - Dependencies

    /// Weak reference to the input view controller for textDocumentProxy access.
    /// WHY weak: The controller owns the bridge (strong ref). If the bridge held
    /// a strong ref back, it would create a retain cycle.
    weak var controller: UIInputViewController?

    /// Reference to the keyboard view for page state management (shift/symbols).
    /// WHY weak: The keyboard view is owned by the controller's view hierarchy.
    ///
    /// A new view (the controller rebuilds it on a layout or language change) gets the
    /// return key of the field already focused at once, not at the next keystroke (#1023).
    weak var keyboardView: GiellaKeyboardView? {
        didSet {
            refreshReturnKey()
            // A new view starts without swipe typing; it gets it back here when it acts (#948).
            refreshExperiments(trigger: "newView")
        }
    }

    /// Reference to the suggestion state for triggering prediction updates.
    /// WHY weak: The controller owns SuggestionState. Bridge must not create a retain cycle.
    weak var suggestionState: SuggestionState?

    /// Callback to toggle emoji picker visibility. Set by KeyboardViewController.
    var onEmojiToggle: (() -> Void)?

    // MARK: - Shift state tracking

    /// Timestamp of the last shift tap, used to detect double-tap for caps lock.
    /// If two shift taps occur within 300ms, we activate caps lock.
    private var lastShiftTapTime: TimeInterval = 0

    /// Threshold for double-tap detection (300ms matches iOS native behavior).
    private static let doubleTapThreshold: TimeInterval = 0.3

    /// Tracks whether shift was activated by the user tapping shift (true)
    /// or by autocapitalization (false). This distinction matters because:
    /// - Manual shift: returns to .normal after ONE character typed (one-shot shift)
    /// - Autocap shift: also returns to .normal after one character, but updateCapitalization
    ///   may re-apply shift if conditions still hold (e.g., still at start of sentence)
    var isManualShift = false

    /// Whether a character was typed since the symbols pages opened (#504). The space
    /// bar returns to letters only after one, as Apple's keyboard does: `123` then
    /// space stays on the page.
    private var typedOnSymbols = false

    /// Whether caps lock was on when the symbols pages opened, so that the space bar's
    /// return to letters gives it back (#504).
    private var capsLockBeforeSymbols = false

    /// Last character inserted by the keyboard, tracked locally to avoid IPC latency.
    /// Used by adaptive accent key (Phase 19 Plan 03) and as supplement to proxy reads.
    var lastInsertedCharacter: String?

    /// Second-to-last character, used for 2-char context (e.g., "qu" detection).
    /// When the user types "qu", lastInsertedCharacter="u" and secondToLastInsertedCharacter="q",
    /// allowing AccentedCharacters to detect the bigram and show apostrophe instead of u-grave.
    var secondToLastInsertedCharacter: String?

    // MARK: - Swipe typing (#948)

    /// The word a swipe just typed, until a key edits the text. See
    /// `DictusKeyboardBridge+SwipeTyping.swift`. Always nil while swipe typing is off.
    var swipedWord: SwipedWord?

    // MARK: - Delete swipe (#609)

    /// The slide from backspace under way, from touch-down to lift. See the extension at
    /// the end of this file.
    private var deleteSwipe: DeleteWordSwipe?

    /// The one character the last backspace tap deleted, when the context before and after
    /// it say so for certain. The delete swipe types it back with its first word.
    private var lastBackspaceDeletion: String?

    /// The whole word the last backspace tap took back right after a swipe typed it, with
    /// the space the swipe added (#948). The delete swipe counts it as its first word.
    private var lastBackspaceSwipedWord: String?

    // MARK: - Mirror trust (#530)

    /// Whether the proxy's mirror is still reflecting this keyboard's own edits.
    ///
    /// Per instance, not shared: only the visible keyboard edits a document, and
    /// several instances live in this process.
    let mirrorSync = MirrorSyncState()

    /// Where the finger landed for each character of the word being typed, for the
    /// spatial decoder (#1011). Filled only while its Debug switch is on.
    var spatialTouches = SpatialTouchBuffer()

    /// The document before the cursor right after the last space bar press, while the English
    /// context choice is on (#1104): a revision of the word before is made only while the
    /// text before the next word still ends this way (`EnglishContextChoice.revision`).
    fileprivate var contractionAnchor: String?

    /// The space bar's commit just wrote a text replacement's phrase (#1022): the space records
    /// no anchor, so the user's own shortcut output (`zz` -> "well") is never revised by the
    /// word after it (review of #1114).
    fileprivate var lastCommitWasTextReplacement = false

    /// The word the last space bar press committed, as typed and as written, while the
    /// retroactive correction is on (#980): the next word may correct it
    /// (`RetroactiveCountingSite.revise`). Nil while the switch is off.
    fileprivate var retroactivePrevious: RetroactiveCorrection.CommittedWord?

    /// The word the space bar press in progress commits, as typed and as written, for
    /// `retroactivePrevious`. Nil when the press commits no single word (a digit, a swiped word,
    /// an elision across the space, a text replacement's phrase).
    fileprivate var spaceCommit: (typed: String, written: String)?

    /// The document, behind the seam the counting sites are tested through (#530).
    /// Rebuilt on demand because `controller` is weak and may be swapped out.
    var documentEditor: TextDocumentEditing { ProxyDocumentEditor(controller: controller) }

    /// The mirror's current length, as it reports it.
    ///
    /// Grapheme count, matching what a delete count is expressed in: one
    /// deleteBackward() removes one grapheme, so the two are the same unit.
    func mirrorLength() -> Int {
        #if DEBUG
        let start = DispatchTime.now().uptimeNanoseconds
        defer { MirrorReadCost.sample(nanos: DispatchTime.now().uptimeNanoseconds - start) }
        #endif
        return controller?.textDocumentProxy.documentContextBeforeInput?.count ?? 0
    }

    /// Checks that the mirror moved by exactly what the edit just issued implies,
    /// and arms the suppression if it did not (#530).
    ///
    /// `before` must be read immediately before the edit and this called immediately
    /// after it, with nothing in between that yields the run loop: that is what makes
    /// a discrepancy attributable to the mirror rather than to a host callback.
    func observeMirror(before: Int, deleted: Int = 0, inserted: Int = 0) {
        mirrorSync.observe(
            before: before,
            after: mirrorLength(),
            deleted: deleted,
            inserted: inserted
        )
    }

    // MARK: - GiellaKeyboardViewDelegate

    func didTriggerKey(_ key: KeyDefinition) {
        // Read by this key's handler, then gone: only the very next edit acts on the word a
        // swipe typed (#948).
        defer { if Self.editsDocument(key) { swipedWord = nil } }
        // An off return key does nothing, as Apple's does (#1023): the host asked for it to
        // be off while the field is empty. Read again here rather than trusting the drawn
        // state, which can be one event behind the document.
        if case .returnkey = key.type, !refreshReturnKey().isEnabled {
            return
        }

        // The first keystroke after a dictation ends its undo offer (#266). The
        // safety check would refuse anyway once the typed character lands, but the
        // proxy's view of the document can lag the keystroke by an event, and an
        // offer that is still on screen for that one event is an offer that can be
        // tapped. Ending it at the source does not depend on the host's timing.
        if Self.editsDocument(key) {
            KeyboardState.shared.invalidateDictationUndo(reason: "keystroke")
            // Typing is the user moving on from a failed dictation (#933): its held
            // message gives the slot back to the suggestions.
            KeyboardState.shared.clearStatusMessageOnUserAction(reason: "keystroke")
        }

        switch key.type {
        case .input(let character, let alternate):
            if alternate == "accent" {
                handleAdaptiveAccentKey()
            } else if character == KeyboardLayouts.emojiKeyGlyph {
                // Emoji button: identified by the emoji glyph on the key.
                // No alternate text so the key shows only the smiley icon.
                handleEmojiToggle()
            } else {
                handleInputKey(character)
            }

        case .backspace:
            handleBackspace()

        case .spacebar:
            returnToLettersAfterSymbols()
            handleSpace()

        case .returnkey:
            handleReturn()

        case .shift:
            handleShift()

        case .symbols:
            handleSymbolsToggle()

        case .shiftSymbols:
            handleShiftSymbolsToggle()

        case .comma:
            handleInputKey(",")

        case .fullStop:
            handleInputKey(".")

        case .tab:
            handleInputKey("\t")

        case .keyboard:
            // Globe/next keyboard button -- advance to next input method
            controller?.advanceToNextInputMode()

        case .keyboardMode:
            // The iPad hide-keyboard key (#934), drawn only on an iPad
            // (`HideKeyboardKey`). `dismissKeyboard()` is UIInputViewController's own,
            // public API and needs no Full Access; the user taps the field to bring the
            // keyboard back. Same call as Hex's (MIT, anomalyco/hex `FullKeyboardView`,
            // `onDismissKey`).
            controller?.dismissKeyboard()

        case .splitKeyboard, .normalKeyboard,
             .sideKeyboardLeft, .sideKeyboardRight:
            // iPad keyboard mode keys -- not supported on iPhone, no-op.
            // The click still plays on touchDown, from KeySound.category(for:).
            break

        case .spacer, .caps:
            // Spacer is a layout element, caps is handled by double-tap shift
            break
        }
    }

    /// Whether triggering `key` changes the document, as opposed to changing only
    /// what the keyboard itself is showing.
    ///
    /// Used by the dictation undo offer (#266): shift, the symbol layers, the globe
    /// and the emoji key leave the field exactly as the dictation left it, so the
    /// offer survives them. Switching to the symbol layer to type a character does
    /// end the offer — on the character, not on the layer switch.
    ///
    /// The emoji key is an `.input` key carrying the smiley glyph rather than a
    /// type of its own; `didTriggerKey` tells the two apart the same way.
    private static func editsDocument(_ key: KeyDefinition) -> Bool {
        switch key.type {
        case .input(let character, _):
            return character != KeyboardLayouts.emojiKeyGlyph
        case .backspace, .spacebar, .returnkey, .comma, .fullStop, .tab:
            return true
        default:
            return false
        }
    }

    func didTriggerDoubleTap(forKey key: KeyDefinition) {
        switch key.type {
        case .shift:
            // Double-tap shift activates caps lock.
            // Haptic and click already fired in touchesBegan.
            keyboardView?.page = .capslock
            lastShiftTapTime = 0 // Reset to prevent triple-tap confusion
            isManualShift = false // Caps lock is its own mode, not "manual shift"

        default:
            // Other keys don't have double-tap behavior in our layout
            break
        }
    }

    func didSwipeKey(_ key: KeyDefinition) {
        // Swipe key inserts the alternate character (e.g., swipe down on "e" for accent)
        // For now, treat same as regular trigger -- Phase 19 will add accent handling
        didTriggerKey(key)
    }

    func didTriggerHoldKey(_ key: KeyDefinition) {
        // Held backspace does not pass through didTriggerKey, and it is the very
        // key someone reaches for when they want the dictation gone (#266).
        if Self.editsDocument(key) {
            KeyboardState.shared.invalidateDictationUndo(reason: "keystroke-hold")
        }

        switch key.type {
        case .backspace:
            handleWordDelete()
        default:
            break
        }
    }

    /// Perform `key`'s auto-repeat action and report whether a deletion was actually
    /// issued.
    ///
    /// WHY the keyboard view asks rather than just calling and assuming (#390): the
    /// repeat tick used to fire its haptic and its click unconditionally, so a repeat
    /// that had outlived its controller kept tapping the user's wrist while every
    /// deletion went nowhere. `controller` is weak and dies with the keyboard, which
    /// makes "is there still a document to delete into" a question this class can
    /// answer and the view cannot.
    ///
    /// WHY the answer is not simply "did the document change": a host may withhold
    /// `documentContextBeforeInput` -- a secure field reports none -- while still
    /// accepting the deletion, so gating the feedback on the context alone would
    /// silence a backspace that works, and #286 must not regress.
    func didTriggerRepeat(_ key: KeyDefinition, wordMode: Bool) -> KeyRepeatOutcome {
        guard let proxy = controller?.textDocumentProxy else { return .unavailable }
        guard !hasNothingToDelete(proxy) else { return .nothingToDelete }

        // The repeat deleted past the touch-down's character: a slide starting now must not
        // type it back (#609).
        deleteSwipe?.forgetTouchDownDeletion()
        if wordMode {
            didTriggerHoldKey(key)
        } else {
            didTriggerKey(key)
        }
        return .deleted
    }

    /// Whether the held backspace provably has nothing left to delete.
    ///
    /// The rule is `HeldDeleteTarget.hasNothingToDelete` in DictusCore, where its cases are
    /// tested: a selection is a pending deletion (the select-all case that reverted the
    /// first attempt at #419); a `nil` before-context with text shared after the caret is a
    /// caret at the start of a field that still holds text, which is how UIKit reports it
    /// (#431, measured); everything else is #419's rule unchanged, so an empty `""`
    /// before-context with `hasText == true` keeps repeating, and a `nil` context on both
    /// sides (a secure field, #286) lets `hasText` alone decide.
    ///
    /// `hasText` comes from `UIKeyInput`, which `UITextDocumentProxy` inherits. It answers
    /// with a boolean rather than with content, so a host that withholds the context can
    /// still answer it.
    ///
    /// **Not verified.** No case could be constructed in the simulator in which this
    /// extension serves a secure field: iOS declined to offer Dictus at all to a host app
    /// that merely had a secure field in its hierarchy (#419). If a secure field did report
    /// `hasText == false` while holding text, or a host withheld the text before the caret
    /// while sharing the text after it, the repeat would stop after the touch-down deletion:
    /// the finger would have to lift and press again. The touch-down deletion itself never
    /// passes through here.
    private func hasNothingToDelete(_ proxy: UITextDocumentProxy) -> Bool {
        HeldDeleteTarget.hasNothingToDelete(
            hasText: proxy.hasText,
            selectedText: proxy.selectedText,
            contextBeforeInput: proxy.documentContextBeforeInput,
            contextAfterInput: proxy.documentContextAfterInput
        )
    }

    func didMoveCursor(_ movement: Int) {
        // Moving the caret is what the undo check tests for, so drop the offer
        // here rather than wait for the host to report the selection change (#266).
        KeyboardState.shared.invalidateDictationUndo(reason: "cursor-moved")
        // The word in front of the cursor is no longer the one being typed (#1014).
        AdaptiveTouchSwitch.current?.forget()
        // The text before the caret is no longer what the last space left (#1104).
        contractionAnchor = nil

        // Spacebar trackpad cursor movement, in UTF-16 units. No haptic per move: Apple's
        // keyboard asks for no feedback after the space bar's own (Hex's reading of iOS 27.2's
        // log, #950), and at the new speeds a tick per move was a buzz.
        controller?.textDocumentProxy.adjustTextPosition(byCharacterOffset: movement)
    }

    func trackpadTextContext() -> (before: String, after: String) {
        let proxy = controller?.textDocumentProxy
        return (proxy?.documentContextBeforeInput ?? "", proxy?.documentContextAfterInput ?? "")
    }

    // MARK: - GiellaKeyboardViewKeyboardKeyDelegate

    @objc func didTriggerKeyboardButton(sender: UIView, forEvent event: UIEvent) {
        // Globe key callback from GiellaKeyboardView's invisible overlay button.
        // handleInputModeList is Apple's dedicated API for the input-switch key: it
        // advances to the next keyboard on tap AND shows the keyboard picker menu on
        // long-press (advanceToNextInputMode only covers the tap). It requires the full
        // touch stream, hence .allTouchEvents on the button.
        controller?.handleInputModeList(from: sender, with: event)
    }

    // MARK: - Host Field Policy (#200)

    /// Re-reads the host field's input traits and updates the cached policy on
    /// SuggestionState. Called whenever the focused field can have changed:
    /// keyboard appearance, textDidChange/selectionDidChange, and before
    /// autocorrect-on-space.
    ///
    /// WHY cached on SuggestionState: updateAsync/updatePredictions run on a
    /// background queue and cannot read UITextDocumentProxy (main-thread only).
    ///
    /// - Parameter fieldFocused: the keyboard is appearing, so this reading is the
    ///   field's focus reading, the one a later mention cannot downgrade (#1004).
    func refreshHostPolicy(fieldFocused: Bool = false) {
        // Same moments as the field's return key type: focus, text and selection changes.
        refreshReturnKey()
        guard let proxy = controller?.textDocumentProxy, let state = suggestionState else { return }
        // Not part of the policy: whether the field capitalises only decides whether Apple's
        // capital may be added to an English word (#1102), or the English pronoun's (#1103),
        // never whether autocorrect runs.
        AppleDictionaryAutocorrect.readHostField(proxy.autocapitalizationType)
        state.englishCapitalI.hostAddsCapitals = SuggestionState.addsCapitals(proxy)
        let policy = state.readHostPolicy(from: proxy, fieldFocused: fieldFocused)
        // Before the guard: a URL field and an e-mail field can share a policy and still be
        // two fields, and the row follows the field, not the policy (#1148).
        refreshFieldPeriodKey()
        guard policy != state.hostPolicy else { return }

        // In every build (#1127): TestFlight logs could not say whether a host had turned
        // autocorrection off. Trait names and the decision only, never the field's text.
        if let reading = state.lastHostReading {
            PersistentLog.log(.hostFieldPolicyChanged(
                decision: reading.decision.rawValue,
                autocorrect: policy.autocorrectAllowed,
                suggestions: policy.suggestionsAllowed,
                reason: policy.reason,
                traits: reading.traits.logSummary
            ))
        }

        #if DEBUG
        AutocorrectDebugLog.hostPolicy(
            autocorrectAllowed: policy.autocorrectAllowed,
            suggestionsAllowed: policy.suggestionsAllowed,
            reason: policy.reason
        )
        #endif

        state.hostPolicy = policy
        if !policy.suggestionsAllowed {
            // A swipe under way in a field that now takes none ends with nothing typed (#948).
            keyboardView?.swipeTyping?.cancelAll()
            // Empty the bar immediately — stale suggestions from the previous
            // field must not survive into a no-suggestions field.
            state.clear()
        }
    }

    // MARK: - Key Action Handlers

    /// Handle character input (letters, numbers, punctuation).
    /// Inserts the character, auto-unshifts after one letter, then rechecks
    /// autocapitalization (e.g., typing "." may prepare shift for next char).
    /// NOTE: Haptic and click fire in GiellaKeyboardView.touchesBegan() for ALL keys
    /// on touchDown, so neither is emitted here.
    private func handleInputKey(_ character: String) {
        TypingSessionLog.counters.keyTyped()
        spaceAfterSwipedWord(before: character)
        revertCorrectionInsideAddress(before: character)
        learnWordMovedPast()

        // A comma, a full stop and the like end the word before them (#872): it is
        // corrected there, without a space, and the mark is inserted below.
        if AutocorrectTrigger.commitsWord(character) {
            autocorrectBeforeCursor(trailing: "", committedBy: character)
        }

        // Insert the character. When on shifted/capslock page, the key definition
        // already contains the uppercase character, so we insert as-is.
        let mirrorBefore = mirrorLength()
        controller?.textDocumentProxy.insertText(character)
        observeMirror(before: mirrorBefore, inserted: character.count)
        secondToLastInsertedCharacter = lastInsertedCharacter
        lastInsertedCharacter = character

        #if DEBUG
        // #530 probe: our own insert, measured immediately. If the mirror does not
        // grow by exactly this character, the divergence starts here.
        MirrorProbe.shared.record(.insert(character))
        MirrorProbe.shared.probe(
            event: "key-insert",
            mirror: controller?.textDocumentProxy.documentContextBeforeInput
        )
        #endif

        // Auto-unshift after one character (unless caps locked).
        // This matches iOS native behavior: shift is "one-shot" unless locked.
        if let page = keyboardView?.page, page == .shifted {
            keyboardView?.page = .normal
            isManualShift = false
        }
        if let page = keyboardView?.page, page == .symbols1 || page == .symbols2 {
            typedOnSymbols = true
        }

        // Recheck autocapitalization after the character was inserted.
        // Example: typing "." won't trigger autocap yet (need space after),
        // but typing after "Hello. " should capitalize.
        updateCapitalization()
        updateAccentKeyDisplay()

        // Trigger suggestion update after every character input.
        let context = controller?.textDocumentProxy.documentContextBeforeInput
        noteSpatialTap(character, context: context)
        suggestionState?.updateAsync(context: context)
    }

    /// Handle backspace/delete key. Always deletes one character.
    /// Autocorrect undo is handled by tapping the suggestion bar, not backspace.
    private func handleBackspace() {
        TypingSessionLog.counters.backspaced()
        // #530: THE measured trigger. In the 2026-09-10 capture this deleteBackward()
        // never reached the mirror — the keyboard's prediction went 54 to 53 while the
        // mirror stayed at 49 — and every character count taken off the mirror after
        // that over-counted. Bracketing the call is what catches it.
        let contextBefore = controller?.textDocumentProxy.documentContextBeforeInput
        // Right after a swipe, Delete takes back its whole word and the space it added (#948).
        let deleteCount = swipedWordDeletionCount(before: contextBefore) ?? 1
        let mirrorBefore = mirrorLength()
        for _ in 0..<deleteCount {
            controller?.textDocumentProxy.deleteBackward()
        }
        observeMirror(before: mirrorBefore, deleted: deleteCount)
        secondToLastInsertedCharacter = nil
        lastInsertedCharacter = nil

        #if DEBUG
        // #530 probe: THE suspect event. The issue's hypothesis is that this
        // deleteBackward() is not reflected in the mirror before the next insert,
        // so the mirror keeps "ton" and the next keystroke appends "n" to it.
        // If that is right, `off` becomes +1 on this line or the one after it.
        MirrorProbe.shared.record(.deleteBackward)
        MirrorProbe.shared.probe(
            event: "key-delete",
            mirror: controller?.textDocumentProxy.documentContextBeforeInput
        )
        #endif

        // Check if the corrected word is still intact in the text after deletion.
        // Keep undo alive if either "correctedWord " or "correctedWord" (without space) is found.
        // This allows undo even after deleting just the trailing space.
        if let undo = suggestionState?.pendingUndo {
            let context = controller?.textDocumentProxy.documentContextBeforeInput ?? ""
            if !context.contains(undo.correctedWord) {
                suggestionState?.pendingUndo = nil
            }
        }

        updateCapitalization()
        updateAccentKeyDisplay()
        let context = controller?.textDocumentProxy.documentContextBeforeInput
        lastBackspaceDeletion = DeleteWordSwipe.touchDownDeletion(before: contextBefore, after: context)
        lastBackspaceSwipedWord = DeleteWordSwipe.touchDownWord(before: contextBefore, after: context, count: deleteCount)
        noteDeletion(before: contextBefore, after: context)
        noteSpatialDeletion(before: contextBefore, after: context)
        suggestionState?.updateAsync(context: context)
    }

    /// Delete one word backwards (used during accelerated backspace repeat).
    ///
    /// WHY word-level: After holding backspace for ~10 characters, users expect faster
    /// deletion. Switching to word-level matches iOS native behavior where long backspace
    /// hold starts eating whole words.
    ///
    /// The algorithm: trim trailing spaces, find the previous word boundary (last space),
    /// delete everything from cursor back to that boundary.
    private func handleWordDelete() {
        TypingSessionLog.counters.backspaced()
        suggestionState?.pendingUndo = nil
        AdaptiveTouchSwitch.current?.forget()
        guard let proxy = controller?.textDocumentProxy,
              let before = proxy.documentContextBeforeInput, !before.isEmpty else {
            // Fallback: single character delete if no text context.
            // Armed like every other edit (#548). It can never actually raise
            // suspicion — the guard above only fails when the mirror is empty, so
            // `min(deleted, before)` is zero and the edit is consistent by
            // construction — but a site that reports nothing is a site that can hide
            // a desync later, and uniformity is cheaper than remembering why.
            let mirrorBefore = mirrorLength()
            controller?.textDocumentProxy.deleteBackward()
            observeMirror(before: mirrorBefore, deleted: 1)
            #if DEBUG
            MirrorProbe.shared.record(.deleteBackward)
            MirrorProbe.shared.probe(
                event: "word-delete-fallback",
                mirror: controller?.textDocumentProxy.documentContextBeforeInput
            )
            #endif
            return
        }

        // Trim trailing spaces
        var trimmed = before
        var trailingSpaces = 0
        while trimmed.hasSuffix(" ") {
            trimmed = String(trimmed.dropLast())
            trailingSpaces += 1
        }

        // Find word boundary (last space in trimmed text)
        let charsInWord: Int
        if let lastSpace = trimmed.lastIndex(of: " ") {
            charsInWord = trimmed.distance(from: trimmed.index(after: lastSpace), to: trimmed.endIndex)
        } else {
            charsInWord = trimmed.count
        }

        // Delete trailing spaces + word (at least 1 character)
        let total = trailingSpaces + charsInWord
        // #548: `before` is the mirror read at the top of this function and nothing
        // has yielded the run loop since, so it IS the pre-edit mirror length —
        // reusing it satisfies #530's bracketing rule and costs no extra IPC.
        let mirrorBefore = before.count
        for _ in 0..<max(1, total) {
            proxy.deleteBackward()
        }
        observeMirror(before: mirrorBefore, deleted: max(1, total))
        #if DEBUG
        MirrorProbe.shared.record(.replace(deleted: max(1, total), inserted: ""))
        MirrorProbe.shared.probe(
            event: "word-delete",
            mirror: proxy.documentContextBeforeInput
        )
        #endif
        secondToLastInsertedCharacter = nil
        lastInsertedCharacter = nil
        updateCapitalization()
        let context = controller?.textDocumentProxy.documentContextBeforeInput
        noteDeletion(before: before, after: context)
        suggestionState?.updateAsync(context: context)
    }

    /// Handle spacebar press with autocorrect and auto-full-stop detection.
    ///
    /// Autocorrect flow: Before inserting the space, check if the current word is
    /// misspelled. If so, replace it with the correction and store undo state so
    /// backspace can restore the original word.
    ///
    /// WHY autocorrect-on-space (not on every keystroke): This matches iOS native
    /// behavior -- corrections appear only when the user finishes the word (space/return).
    /// Correcting mid-word would be disorienting as the text changes while typing.
    private func handleSpace() {
        TypingSessionLog.counters.keyTyped()
        // #1104: what the space bar left, whichever path below writes the space.
        // #980: and the word it committed, for the next word's retroactive correction.
        spaceCommit = nil
        defer {
            noteContractionAnchor()
            noteRetroactivePrevious()
        }
        secondToLastInsertedCharacter = lastInsertedCharacter
        learnWordMovedPast()
        closeUndoWindowAtSpace()

        // Read the current word directly from the text field (synchronous, main thread).
        // WHY not use state.currentWord: it's updated by an async background queue.
        // If the user types fast and hits space before the async update completes,
        // state.currentWord can be stale (missing last characters). Using the stale
        // count for deleteBackward would leave orphan characters (first-letter duplication).
        // Empty when the context does not end with the word: after `cuisine,` the
        // comma already committed it (#872).
        let freshWord = AutocorrectRejectionMemory.wordAtCursor(
            context: controller?.textDocumentProxy.documentContextBeforeInput
        )?.word ?? ""

        // Guard: never autocorrect tokens containing digits (#74).
        // WHY CharacterSet.decimalDigits: covers all Unicode digits (0-9 plus other scripts).
        // Tokens like "test123", "h2o", "3pm" should be inserted as-is.
        // A text replacement shortcut with a digit (`adr1`) goes on to
        // `autocorrectBeforeCursor`, which expands it (#1022).
        let containsDigit = freshWord.unicodeScalars.contains {
            CharacterSet.decimalDigits.contains($0)
        }
        if containsDigit, suggestionState?.textReplacement(for: freshWord) == nil {
            // Skip autocorrect — insert space normally
            let mirrorBefore = mirrorLength()
            controller?.textDocumentProxy.insertText(" ")
            observeMirror(before: mirrorBefore, inserted: 1)
            mirrorSync.noteBoundaryInserted(reason: "space-digit-skip", atLength: mirrorLength())
            lastInsertedCharacter = " "
            #if DEBUG
            MirrorProbe.shared.record(.insert(" "))
            MirrorProbe.shared.probe(
                event: "space-digit-skip",
                mirror: controller?.textDocumentProxy.documentContextBeforeInput
            )
            #endif
            suggestionState?.clear()
            let ctx = controller?.textDocumentProxy.documentContextBeforeInput
            suggestionState?.updatePredictions(context: ctx)
            updateCapitalization()
            updateAccentKeyDisplay()
            return
        }

        // #530: counted per press, whatever the word. See `autocorrectBeforeCursor`.
        if mirrorSync.isSuspect {
            mirrorSync.noteSpaceWhileSuspect()
        }

        if autocorrectBeforeCursor(trailing: " ", committedBy: " ") {
            return
        }

        // Normal space handling with double-space period detection
        if !handleAutoFullStop() {
            let mirrorBefore = mirrorLength()
            controller?.textDocumentProxy.insertText(" ")
            observeMirror(before: mirrorBefore, inserted: 1)
            mirrorSync.noteBoundaryInserted(reason: "space", atLength: mirrorLength())
            lastInsertedCharacter = " "
            #if DEBUG
            MirrorProbe.shared.record(.insert(" "))
            #endif
        } else {
            // Auto-full-stop changed the text (". " instead of "  ").
            // Invalidate any pending autocorrect undo — the text no longer matches
            // what the undo expects, so backspace should not try to restore.
            suggestionState?.pendingUndo = nil
            lastInsertedCharacter = " "
        }
        #if DEBUG
        // #530 criterion 1 asks for a reading at every spacebar press, including the
        // ones that do not correct anything. `handleAutoFullStop` records its own
        // replacement, so by here the prediction is up to date on both branches.
        MirrorProbe.shared.probe(
            event: "space",
            mirror: controller?.textDocumentProxy.documentContextBeforeInput
        )
        #endif

        // After space, clear current word and trigger n-gram predictions.
        // WHY updatePredictions instead of updateAsync: After finishing a word,
        // the user wants to see predicted next words (n-gram), not completions
        // for a partial word (which doesn't exist yet after a space).
        suggestionState?.clear()
        let context = controller?.textDocumentProxy.documentContextBeforeInput
        suggestionState?.updatePredictions(context: context)

        // After space (or period+space), recheck autocap.
        updateCapitalization()
        updateAccentKeyDisplay()
    }

    /// Handle return/newline key.
    /// After inserting newline, recheck autocapitalization -- many apps use
    /// .sentences autocap which should capitalize after a newline.
    private func handleReturn() {
        learnWordMovedPast()
        suggestionState?.pendingUndo = nil
        // Return ends the word before it, like a punctuation mark (#872).
        autocorrectBeforeCursor(trailing: "", committedBy: "\n")
        let mirrorBefore = mirrorLength()
        controller?.textDocumentProxy.insertText("\n")
        observeMirror(before: mirrorBefore, inserted: 1)
        mirrorSync.noteBoundaryInserted(reason: "return", atLength: mirrorLength())
        #if DEBUG
        MirrorProbe.shared.record(.insert("\n"))
        MirrorProbe.shared.probe(
            event: "return",
            mirror: controller?.textDocumentProxy.documentContextBeforeInput
        )
        #endif
        secondToLastInsertedCharacter = lastInsertedCharacter
        lastInsertedCharacter = "\n"
        suggestionState?.clear()
        if suggestionState?.pendingUndo != nil {
            // A correction was just made: the bar shows its undo chip.
            suggestionState?.updatePredictions(
                context: controller?.textDocumentProxy.documentContextBeforeInput
            )
        }
        updateCapitalization()
        updateAccentKeyDisplay()
    }

    /// Insert a predicted word and trigger chained prediction.
    /// Called from KeyboardRootView when user taps a prediction in the suggestion bar.
    ///
    /// WHY separate from handleSpace: prediction tap must bypass autocorrect.
    /// The predicted word is already correct (it comes from the n-gram model).
    /// Going through handleSpace() would trigger autocorrect which might
    /// "correct" a perfectly valid prediction.
    func handlePredictionTap(word: String) {
        TypingSessionLog.counters.suggestionPicked()
        learnWordMovedPast()
        let proxy = controller?.textDocumentProxy
        // #548: the edit is reported before the trailing space settles the suspicion.
        // Order matters — settling first would discard whatever this insert revealed.
        let mirrorBefore = mirrorLength()
        proxy?.insertText(word + " ")
        observeMirror(before: mirrorBefore, inserted: (word + " ").count)
        mirrorSync.noteBoundaryInserted(reason: "prediction-tap-space", atLength: mirrorLength())
        lastInsertedCharacter = " "
        #if DEBUG
        MirrorProbe.shared.record(.insert(word + " "))
        MirrorProbe.shared.probe(event: "prediction-tap", mirror: proxy?.documentContextBeforeInput)
        #endif
        secondToLastInsertedCharacter = nil

        // Chain predictions: query n-gram engine for what comes after this word
        suggestionState?.pendingUndo = nil
        let context = proxy?.documentContextBeforeInput
        suggestionState?.updatePredictions(context: context)

        updateCapitalization()
        updateAccentKeyDisplay()
    }

    /// Handle the adaptive accent key tap.
    /// After a vowel: replaces the vowel with its most common French accent.
    /// After a consonant or other character: inserts an apostrophe.
    ///
    /// WHY replace instead of appending: French accented characters are single Unicode
    /// code points (e.g., e-acute = U+00E9), not base + combining mark. Replacing the
    /// previous character with the accented version is how iOS native French keyboards
    /// handle accent insertion as well.
    private func handleAdaptiveAccentKey() {
        TypingSessionLog.counters.keyTyped()
        let label = FrenchAdaptiveKey.label(
            afterTyping: lastInsertedCharacter,
            precedingChar: secondToLastInsertedCharacter
        )

        let replacesVowel = FrenchAdaptiveKey.shouldReplace(afterTyping: lastInsertedCharacter, precedingChar: secondToLastInsertedCharacter)
        if replacesVowel {
            // Replace previous vowel with accented version
            let mirrorBefore = mirrorLength()
            controller?.textDocumentProxy.deleteBackward()
            controller?.textDocumentProxy.insertText(label)
            observeMirror(before: mirrorBefore, deleted: 1, inserted: label.count)
            #if DEBUG
            MirrorProbe.shared.record(.replace(deleted: 1, inserted: label))
            #endif
        } else {
            // Insert apostrophe (or apostrophe after "qu" bigram)
            let mirrorBefore = mirrorLength()
            controller?.textDocumentProxy.insertText(label)
            observeMirror(before: mirrorBefore, inserted: label.count)
            #if DEBUG
            MirrorProbe.shared.record(.insert(label))
            #endif
        }
        #if DEBUG
        MirrorProbe.shared.probe(
            event: "accent-key",
            mirror: controller?.textDocumentProxy.documentContextBeforeInput
        )
        #endif

        secondToLastInsertedCharacter = lastInsertedCharacter
        lastInsertedCharacter = label

        // Auto-unshift after accent insertion (same as regular character)
        if let page = keyboardView?.page, page == .shifted {
            keyboardView?.page = .normal
            isManualShift = false
        }

        updateCapitalization()
        updateAccentKeyDisplay()
        let context = controller?.textDocumentProxy.documentContextBeforeInput
        noteSpatialTap(label, context: context, replacing: replacesVowel)
        suggestionState?.updateAsync(context: context)
    }

    /// Handle emoji button tap: triggers the emoji picker toggle.
    private func handleEmojiToggle() {
        HapticFeedback.keyTapped()
        onEmojiToggle?()
    }

    /// Update the accent key's displayed label based on lastInsertedCharacter.
    /// Called after every keystroke so the accent key always shows the correct symbol:
    /// an accent character after a vowel, or apostrophe otherwise.
    func updateAccentKeyDisplay() {
        let label = FrenchAdaptiveKey.label(
            afterTyping: lastInsertedCharacter,
            precedingChar: secondToLastInsertedCharacter
        )
        keyboardView?.updateAccentKeyLabel(label)
    }

    /// Handle single shift tap: cycle through normal -> shifted -> normal.
    /// Double-tap within 300ms activates caps lock.
    ///
    /// WHY we handle double-tap here AND in didTriggerDoubleTap:
    /// The GiellaKeyboardView fires didTriggerDoubleTap for keys with supportsDoubleTap,
    /// but we also detect it here as a fallback because the timing can differ between
    /// the gesture recognizer and our manual tracking. Both paths lead to .capslock.
    private func handleShift() {
        guard let kbView = keyboardView else { return }

        let now = Date.timeIntervalSinceReferenceDate

        // Check if this is a double-tap (within 300ms of last shift tap)
        if (now - lastShiftTapTime) < Self.doubleTapThreshold {
            // Double-tap -> caps lock
            kbView.page = .capslock
            lastShiftTapTime = 0
            isManualShift = false
            return
        }

        lastShiftTapTime = now

        // Single tap: toggle between normal and shifted
        switch kbView.page {
        case .normal:
            kbView.page = .shifted
            isManualShift = true
        case .shifted:
            kbView.page = .normal
            isManualShift = false
        case .capslock:
            kbView.page = .normal
            isManualShift = false
        default:
            // On symbols pages, shift doesn't do anything
            break
        }
    }

    /// Handle 123/ABC layer switch.
    /// Toggles between letter pages (normal/shifted/capslock) and symbols1.
    private func handleSymbolsToggle() {
        guard let kbView = keyboardView else { return }

        switch kbView.page {
        case .normal, .shifted, .capslock:
            capsLockBeforeSymbols = kbView.page == .capslock
            typedOnSymbols = false
            kbView.page = .symbols1
        case .symbols1, .symbols2:
            kbView.page = .normal
        }
    }

    /// A space that ends a run of symbols returns to letters, as on Apple's keyboard
    /// (#504). Called before the space is inserted, so that `handleSpace`'s
    /// autocapitalization check already sees the letters page and shifts it after ". ".
    private func returnToLettersAfterSymbols() {
        guard let kbView = keyboardView, typedOnSymbols,
              kbView.page == .symbols1 || kbView.page == .symbols2 else { return }
        typedOnSymbols = false
        kbView.page = capsLockBeforeSymbols ? .capslock : .normal
        isManualShift = false
    }

    /// The keyboard always opens on the letters (#889). Called on every appearance,
    /// before `updateCapitalization`, so a field that wants a capital still gets one.
    ///
    /// WHY on every appearance: the page lives in the key grid view, which iOS keeps
    /// or recreates as it pleases, so without this a keyboard hidden on 123 or #+=
    /// came back there only some of the time. The #504 state goes with the page: a
    /// space must not count characters typed on symbols before the keyboard was
    /// hidden, and caps lock is not given back, as on Android (#291).
    ///
    /// Also called when the keyboard, still up, moves to another text field (#1222,
    /// `KeyboardFieldSwitch`).
    func showLettersOnAppearance() {
        typedOnSymbols = false
        capsLockBeforeSymbols = false
        guard let kbView = keyboardView,
              kbView.page == .symbols1 || kbView.page == .symbols2 else { return }
        kbView.page = .normal
        isManualShift = false
    }

    /// Handle #+=/123 toggle on symbols pages.
    /// Toggles between symbols1 and symbols2.
    private func handleShiftSymbolsToggle() {
        guard let kbView = keyboardView else { return }

        switch kbView.page {
        case .symbols1:
            kbView.page = .symbols2
        case .symbols2:
            kbView.page = .symbols1
        default:
            break
        }
    }

    /// Commits the word in front of the cursor: corrects it, keeps it where the user
    /// refused a correction, or counts it toward learning. Returns true when the
    /// correction was written, followed by `trailing`.
    ///
    /// `trailing` is " " for the space bar. It is empty for a punctuation mark or a
    /// return (#872), whose caller inserts its own character afterwards. `key` is
    /// the key that commits the word.
    @discardableResult
    private func autocorrectBeforeCursor(trailing: String, committedBy key: String) -> Bool {
        // A swiped word is a word the decoder read in the dictionary, and the bar holds its
        // other readings: space and punctuation never correct it (#948).
        guard !isSwipedWordBeforeCursor() else { return false }
        guard let state = suggestionState, let memory = rejectionMemory,
              let context = controller?.textDocumentProxy.documentContextBeforeInput,
              let (prefix, freshWord) = AutocorrectRejectionMemory.wordAtCursor(context: context)
        else { return false }

        // #1014: the word ends here, corrected or not, and the one before it stood.
        var adaptiveEnd = AdaptiveWordEnd()
        // #980: kept as typed unless a branch below writes something else.
        spaceCommit = (freshWord, freshWord)
        defer { noteAdaptiveFinish(before: context, adaptiveEnd) }

        // The user's text replacement shortcut (#1022) is looked up first: on Apple's
        // keyboard it expands where autocorrect never would, `adr1` included.
        let shortcutPhrase = state.textReplacement(for: freshWord)

        // Guard: never autocorrect tokens containing digits (#74), a shortcut aside.
        // The space bar has its own branch for them; a punctuation mark just inserts itself.
        guard shortcutPhrase != nil
                || !freshWord.unicodeScalars.contains(where: { CharacterSet.decimalDigits.contains($0) })
        else { return false }
        // An address is left alone even when it ends with a shortcut (#919). Whether
        // Apple's keyboard does the same is still to be checked on a device (#1022, gap 5).
        guard !endsInAddress(context, word: freshWord, committedBy: key) else { return false }

        // Extract previous word for n-gram context boost
        let previousWord: String? = {
            var words: [String] = []
            context.enumerateSubstrings(in: context.startIndex..., options: .byWords) { sub, _, _, _ in
                if let s = sub { words.append(s) }
            }
            // Last word in context is freshWord; the one before is previousWord
            guard words.count >= 2 else { return nil }
            return words[words.count - 2]
        }()

        // Refresh the host-traits policy right before the apply decision (#200):
        // the proxy read is cheap and this is the freshest possible signal.
        refreshHostPolicy()

        // A shortcut expands in every field but a secure or password one, with
        // autocorrect on or off, as on Apple's keyboard (#1022). It is not an
        // autocorrection, so neither switch below gates it.
        let expansion = state.hostPolicy.textReplacementsAllowed ? shortcutPhrase : nil

        // Sentence position for the proper-noun guard (#199): an unknown
        // capitalized word mid-sentence is preserved; at sentence start the
        // capitalization is just autocap, so corrections stay enabled there.
        let atSentenceStart = ProperNounGuard.isAtSentenceStart(context: context, word: freshWord)

        // Whether the learning paths below may record this word. Learning means
        // "the pipeline evaluated the word and chose not to correct it" — NOT
        // "the word reached the space key". Words typed where autocorrect never
        // ran (search/URL fields, #200) or whose replacement was aborted by the
        // boundary check (possibly phantom words, #191) must not be learned:
        // a learned word bypasses autocorrect everywhere afterwards, which is
        // how test typing in Safari's search bar broke "lai"/"Cest" in Messages.
        //
        // The user's own autocorrect switch counts as such a case (#287 decision 8).
        // With autocorrect off `spellCheck` never runs, so nothing vets the word:
        // "bonjuor" typed twice would clear the trie filter below and become
        // permanently immune. Reading only the host policy here — as this line did
        // until #287 — made the comment above untrue in exactly that configuration.
        // The gate every correction feature sits behind, the seven always on in Release
        // included (`KeyboardFeatureSettings.autocorrectRuns`).
        let autocorrectRuns = state.autocorrectRuns
        var wordWasEvaluated = autocorrectRuns

        // #530: the mirror has been caught holding characters this keyboard's own
        // edits do not account for, so nothing may count characters off it until the
        // keyboard gets a fresh input context.
        //
        // Learning is blocked here rather than only in the `.refused` branch below: a
        // word the pipeline finds nothing wrong with never reaches that branch, and
        // it would be learned off a document we cannot read correctly. A learned word
        // bypasses autocorrect everywhere afterwards, which is far more expensive to
        // undo than a skipped correction.
        if mirrorSync.isSuspect {
            wordWasEvaluated = false
        }

        #if DEBUG
        // Everything the decision logs between here and the return is the word's (#1001).
        var journalFinal = freshWord
        var journalOffered = false
        beginJournalWord(freshWord, previous: previousWord, committedBy: key, bar: state)
        defer {
            TypingJournal.endWord(final: journalFinal, autocorrectRan: autocorrectRuns, offered: journalOffered)
        }
        #endif

        if autocorrectRuns, let previousWord,
           let elision = replaceElisionAcrossSpace(context: context, previousWord: previousWord,
                                                   word: freshWord, trailing: trailing) {
            #if DEBUG
            journalFinal = elision
            #endif
            adaptiveEnd = AdaptiveWordEnd(correction: elision, revisesPrevious: true)
            // #980: two words became one span; the next word revises neither.
            spaceCommit = nil
            return true
        }

        let decided = autocorrectRuns
            ? state.correctionProposal(
                freshWord, previousWord: previousWord, isAtSentenceStart: atSentenceStart,
                spatial: spatialInput(for: freshWord), context: context
            )
            : nil
        // #1104: the English context choice, on a word the engine keeps. Its switch off,
        // `decided` itself.
        let ranked = autocorrectRuns && ContractionChoice.isOn
            ? state.contractionChoice(applyingTo: decided, for: freshWord, context: context,
                                      isAtSentenceStart: atSentenceStart, hostAddsCapitals: hostAddsCapitals())
            : decided
        // #1264: where a correction was refused, another word is corrected without it.
        let checked = memory.withoutRefusals(ranked, prefix: prefix, word: freshWord)
        let proposal = expansion ?? checked?.autocorrection?.correction
        let offersCorrections = checked?.suggestionRow(typedWord: freshWord) != nil
        #if DEBUG
        journalOffered = offersCorrections
        if let expansion, !autocorrectRuns {
            // With autocorrect on, the engine's lexicon branch has logged it already.
            AutocorrectDebugLog.autocorrectDecision(
                original: freshWord, corrected: expansion, branch: "text-replacement", prevWord: previousWord
            )
        }
        #endif

        let decision = memory.commit(
            prefix: prefix, word: freshWord, proposedCorrection: proposal,
            offersCorrections: offersCorrections,
            countable: wordWasEvaluated,
            allowsCasingChange: state.allowsCasingChange(proposal, of: freshWord),
            isTextReplacement: expansion != nil
        )
        switch decision {
        case .correct:
            guard let correction = proposal else { return false }
            // Boundary-safe replacement (#191): re-read the LIVE context and
            // verify it still ends with the word we plan to replace, with a
            // proper boundary before it. Under proxy desync (rapid delete/retype
            // producing phantom words like "quee"), the captured freshWord can
            // disagree with the document — a blind count-based delete would eat
            // the preceding space ("pense quee" -> "penseque"). On failure we
            // skip the correction and fall through to a normal space.
            // The gate and the delete both live in AutocorrectCountingSite now
            // (#530), so the code that can destroy the user's text is reachable from
            // `swift test`. It corrects the delete count for whatever the mirror is
            // known to be over-reporting, and refuses only when it cannot.
            switch applyAutocorrect(
                state: state,
                freshWord: freshWord,
                correction: correction,
                trailing: trailing,
                previousWord: previousWord
            ) {
            case .applied:
                memory.correctionApplied(prefix: prefix, typed: freshWord, corrected: correction)
                TypingSessionLog.counters.correctionApplied(expansion == nil ? .autocorrection : .textReplacement)
                // #1031: a shortcut the user typed on purpose is no correction of a mistyped word.
                if expansion != nil {
                    adaptiveEnd.expansion = correction
                } else {
                    adaptiveEnd.correction = correction
                }
                // #1104: a shortcut's phrase is the user's own text; no revision after it.
                lastCommitWasTextReplacement = expansion != nil && trailing == " "
                // #980: the same for the retroactive correction.
                spaceCommit = expansion == nil ? (freshWord, correction) : nil
                #if DEBUG
                journalFinal = correction
                #endif
                return true

            case .refused(let reason):
                // Do NOT correct, do NOT delete. Fall through to the caller's own
                // insert so the user keeps their typed word. The word may be a
                // phantom ("quee") — don't learn it either.
                #if DEBUG
                AutocorrectDebugLog.replacementAborted(
                    word: freshWord,
                    reason: reason,
                    contextTail: Self.contextTail(
                        controller?.textDocumentProxy.documentContextBeforeInput
                    )
                )
                #endif
                return false
            }

        case .keepAndLearn, .keepInsisted:
            // The user refused the correction of this very word here (#872, #1264): keep
            // what they typed, and teach it as the refusal says.
            #if DEBUG
            AutocorrectDebugLog.autocorrectSkipped(word: freshWord, reason: "refused-here")
            #endif
            if wordWasEvaluated { UserDictionary.shared.noteInsistence(on: freshWord, decision) }
            return false

        case .keep(let countUsage):
            // Repetition learning: the pipeline evaluated the word and did NOT
            // correct it (user typed it as-is). Track usage — at the repetition
            // threshold, learn it. Skipped when autocorrect never ran (see
            // wordWasEvaluated above): those words were not vetted by the pipeline,
            // when this word was already counted at this place (#872), and when the
            // bar was offering corrections for it (#993): keeping a word past
            // `arrive | arrivé` says nothing, a tap on the typed word does.
            //
            // The dictionary check is the gate this site was missing (#287 decision 2).
            // Passive typing states nothing about intent, so the only word worth
            // recording here is one the base dictionary does not have: a word it does
            // have is never autocorrected anyway, so an entry for it protects nothing
            // while #288 would go on to feed it into speech recognition. Six ordinary
            // French phrases used to leave 22 entries behind, 20 of them trie words.
            //
            // The check belongs here rather than inside UserDictionary because the undo
            // site must NOT be subject to it — see `UserDictionary.recordUsage`.
            //
            // #1297: not counted because the bar offered corrections, a learned word is still
            // stamped as used (`UserDictionary.noteKept`).
            UserDictionary.shared.noteKept(
                freshWord, counted: countUsage && wordWasEvaluated && state.isUnknownToDictionary(freshWord),
                offered: !countUsage && offersCorrections
            )
            // #1104: the word stays, and it may decide the one before ("well see" ->
            // "we'll see"). Its switch off, nothing.
            if autocorrectRuns, ContractionChoice.isOn,
               reviseContractionBeforeCursor(context: context, word: freshWord, trailing: trailing) {
                return true
            }
            // #980: or correct the word before it (`une machine a laver` -> `à laver`), when
            // nothing else changed at this space. Its switch off, nothing.
            if autocorrectRuns, RetroactiveChoice.isOn, reviseRetroactively(word: freshWord, trailing: trailing) {
                return true
            }
            return false
        }
    }

    /// Applies a validated autocorrection: deletes the typed word, inserts the
    /// correction + `trailing`, stores undo state and, after a space, refreshes
    /// predictions. Without a trailing space the caller's insert does that.
    /// Only called after AutocorrectReplacement.check confirmed the live context
    /// ends with `freshWord` (#191) — `deleteCount` comes from that check.
    ///
    /// That check can be satisfied by a proxy that is lying, which is what #530
    /// measured and what destroys the user's text here. The delete below is still
    /// the blind loop, deliberately: #530's diagnostic round must not perturb what
    /// it measures. See `MirrorProbe` and `WordBoundaryDelete` for what has already
    /// been ruled out.
    private func applyAutocorrect(
        state: SuggestionState,
        freshWord: String,
        correction: String,
        trailing: String,
        previousWord: String?
    ) -> AutocorrectCountingSite.Outcome {
        // Decision and execution both live in DictusCore now (#530), so the code
        // that actually deletes the user's text is reachable from `swift test`.
        // What stays here is what the site does not need: undo state, the suggestion
        // bar, predictions and capitalisation.
        let outcome = AutocorrectCountingSite.apply(
            editor: documentEditor,
            word: freshWord,
            correction: correction,
            trailing: trailing,
            previousWord: previousWord,
            mirror: mirrorSync
        )
        guard case .applied = outcome else { return outcome }
        didReplaceBeforeCursor(state: state, original: freshWord, corrected: correction, trailing: trailing)
        return outcome
    }

    /// What follows a replacement the space bar wrote before the cursor: the undo chip, then,
    /// after a space, the bar's predictions, the shift and the accent key. Shared by
    /// `applyAutocorrect` and the retroactive correction (#980).
    private func didReplaceBeforeCursor(state: SuggestionState, original: String, corrected: String, trailing: String) {
        // Store undo state — user can tap suggestion bar to revert
        state.pendingUndo = AutocorrectState(
            originalWord: original,
            correctedWord: corrected,
            insertedSpace: !trailing.isEmpty
        )
        guard !trailing.isEmpty else { return }
        lastInsertedCharacter = " "
        // No haptic on autocorrect (#224): the spacebar touchDown tick already fired
        // ~100ms earlier, and stacking a second haptic reads as a keyboard glitch.
        // Feedback is visual instead — the suggestion bar pulses its undo chip
        // (SuggestionBarView). HapticFeedback.autocorrectApplied() is kept in
        // DictusCore so re-adding is a one-line change if dogfooding shows
        // silent correction hurts awareness.
        // Trigger n-gram predictions after autocorrection too.
        // The corrected word + space is now in the proxy — predict what comes next.
        state.clear()
        let correctedContext = controller?.textDocumentProxy.documentContextBeforeInput
        state.updatePredictions(context: correctedContext)
        updateCapitalization()
        updateAccentKeyDisplay()
    }

    // MARK: - Auto-full-stop

    /// Replaces double-space with ". " (period + space).
    /// This is the standard iOS auto-punctuation behavior:
    /// If the user types two spaces in a row after a word character,
    /// replace "  " with ". " to end the sentence.
    ///
    /// Returns `true` if the substitution was performed (". " was inserted),
    /// `false` if no substitution happened (caller should insert a normal space).
    ///
    /// WHY called BEFORE inserting the space: We need to check what's already
    /// in the text buffer. The caller checks the return value to decide whether
    /// to insert an additional space.
    @discardableResult
    private func handleAutoFullStop() -> Bool {
        // #530 damage site 2, now behind the same seam as autocorrect. The capture
        // caught it writing ". " over a space the document did not have, turning
        // "Ok je vais" into "Ok je vai." on a single press.
        AutoFullStopCountingSite.apply(editor: documentEditor, mirror: mirrorSync)
    }

    // MARK: - Autocapitalization

    /// Checks the textDocumentProxy's autocapitalization type and sets the keyboard
    /// page to .shifted when appropriate.
    ///
    /// This implements the standard iOS autocapitalization behavior:
    /// - `.sentences`: Capitalize at start of text field and after sentence-ending
    ///   punctuation (.!?) followed by a space or newline.
    /// - `.words`: Capitalize at start of text field and after each space.
    /// - `.allCharacters`: Always caps lock.
    /// - `.none`: Never autocapitalize.
    ///
    /// WHY guard against capslock: If the user has manually activated caps lock
    /// (via double-tap shift), autocapitalization must not interfere. The user
    /// explicitly wants ALL CAPS and tapping shift will deactivate it.
    func updateCapitalization() {
        // Every keystroke ends here, and a keystroke is what fills or empties the field
        // that turns the return key on or off (#1023).
        refreshReturnKey()
        guard let proxy = controller?.textDocumentProxy else { return }
        guard let kbView = keyboardView else { return }

        // Don't override user's caps lock
        guard kbView.page != .capslock else { return }
        // Only autocap on letter pages (not symbols)
        guard kbView.page == .normal || kbView.page == .shifted else { return }

        let autocapType = proxy.autocapitalizationType ?? .sentences

        switch autocapType {
        case .sentences:
            let beforeInput = proxy.documentContextBeforeInput ?? ""
            if beforeInput.isEmpty {
                // Beginning of text field -- capitalize first letter
                kbView.page = .shifted
                isManualShift = false
            } else {
                let trimmed = beforeInput.trimmingCharacters(in: .whitespaces)
                let lastChar = trimmed.last
                // Force unwrap: `&&` short-circuits, so the unwrap is only
                // evaluated once the `lastChar != nil` conjunct to its left has
                // already succeeded.
                // swiftlint:disable:next force_unwrapping
                let endsWithSentencePunctuation = lastChar != nil && ".!?".contains(lastChar!)
                let lastInputChar = beforeInput.last

                if endsWithSentencePunctuation && (lastInputChar == " " || lastInputChar == "\n") {
                    // After sentence-ending punctuation + space/newline -> capitalize
                    kbView.page = .shifted
                    isManualShift = false
                } else if lastInputChar == "\n" {
                    // After a newline (return key) -> capitalize for new paragraph
                    kbView.page = .shifted
                    isManualShift = false
                } else if kbView.page == .shifted && !isManualShift {
                    // Was shifted from autocap, now typing regular text -> return to normal
                    kbView.page = .normal
                }
            }

        case .words:
            let beforeInput = proxy.documentContextBeforeInput ?? ""
            if beforeInput.isEmpty || beforeInput.last == " " || beforeInput.last == "\n" {
                kbView.page = .shifted
                isManualShift = false
            } else if kbView.page == .shifted && !isManualShift {
                kbView.page = .normal
            }

        case .allCharacters:
            kbView.page = .capslock

        default: // .none
            break
        }
    }
}

// MARK: - Return key type (#1023)

extension DictusKeyboardBridge {

    /// Reads the field's `returnKeyType`, `enablesReturnKeyAutomatically` and `hasText`,
    /// and redraws the return key when they changed.
    ///
    /// Called from `refreshHostPolicy` (keyboard appearance, `textDidChange`,
    /// `selectionDidChange`: the focused field can change under the keyboard) and from
    /// `updateCapitalization` (after each keystroke, which can fill or empty the field).
    /// Three property reads on the proxy; the view redraws only on a change.
    @discardableResult
    func refreshReturnKey() -> ReturnKeyAppearance {
        guard let proxy = controller?.textDocumentProxy else { return .standard }
        let appearance = ReturnKeyAppearance(
            returnKeyTypeRawValue: proxy.returnKeyType?.rawValue,
            enablesReturnKeyAutomatically: proxy.enablesReturnKeyAutomatically,
            hasText: proxy.hasText
        )
        keyboardView?.updateReturnKey(appearance)
        return appearance
    }
}

// MARK: - Refused corrections (#872)

extension DictusKeyboardBridge {

    /// The refusal memory, pointed at the document being edited.
    var rejectionMemory: AutocorrectRejectionMemory? {
        guard let memory = suggestionState?.rejectionMemory else { return nil }
        let document = controller.flatMap {
            DictusTextProxyIdentity.documentIdentifier(of: $0.textDocumentProxy)?.uuidString
        }
        memory.enter(document: document)
        return memory
    }

    /// The host changed the text. When it left the document empty, as Messages does
    /// on sending without changing the documentIdentifier, nothing remembered is at
    /// any position any more. `hasText` answers for the whole document, so a caret
    /// at the start of a non-empty field does not count.
    func hostTextChanged() {
        guard let proxy = controller?.textDocumentProxy, !proxy.hasText else { return }
        rejectionMemory?.documentEmptied()
    }

    /// Learns a word restored by Undo once the user moves on past it unchanged.
    /// Called before anything is inserted after a word boundary.
    func learnWordMovedPast() {
        guard let state = suggestionState, let memory = rejectionMemory,
              let word = memory.movingOn(context: controller?.textDocumentProxy.documentContextBeforeInput)
        else { return }
        // Same gate as every other learning site: autocorrect ran, and the mirror
        // can be trusted (#287 decision 8, #530).
        guard state.autocorrectRuns, !mirrorSync.isSuspect
        else { return }
        UserDictionary.shared.learn(word)
    }

    /// Takes a backspace into a correction Dictus made as the user refusing it.
    private func noteDeletion(before: String?, after: String?) {
        guard let corrected = rejectionMemory?.textDeleted(before: before, after: after) else { return }
        #if DEBUG
        AutocorrectDebugLog.autocorrectRefused(corrected: corrected, by: "backspace")
        #endif
    }

    /// The space closes the undo window of the correction before it, except the
    /// space typed right after the punctuation mark that made a correction (#872):
    /// `cuisinr,` + space keeps `cuisine`'s undo chip until the next space.
    private func closeUndoWindowAtSpace() {
        guard let undo = suggestionState?.pendingUndo else { return }
        if !undo.insertedSpace,
           let context = controller?.textDocumentProxy.documentContextBeforeInput,
           let mark = context.last, AutocorrectTrigger.commitsWord(String(mark)),
           context.dropLast().hasSuffix(undo.correctedWord) {
            return
        }
        suggestionState?.pendingUndo = nil
    }
}

// MARK: - Addresses (#919)

extension DictusKeyboardBridge {

    /// Whether the word before the cursor, committed by `key`, is part of an e-mail
    /// address or a URL, which is never corrected whatever the field. The key counts:
    /// `www` followed by `.` is already an address.
    fileprivate func endsInAddress(_ context: String, word: String, committedBy key: String) -> Bool {
        guard AddressLikeToken.atCursor(context, followedBy: key) else { return false }
        #if DEBUG
        AutocorrectDebugLog.autocorrectSkipped(word: word, reason: "address")
        #endif
        return true
    }

    /// Puts back the word a punctuation mark just corrected when `character`, glued
    /// after the mark, shows the mark sat inside an address (#919): `helene.` became
    /// `Hélène.`, and the `b` restores `helene.` before it is written.
    fileprivate func revertCorrectionInsideAddress(before character: String) {
        guard let undo = suggestionState?.pendingUndo, !undo.insertedSpace,
              AddressCorrectionRevert.apply(
                  editor: documentEditor,
                  original: undo.originalWord,
                  corrected: undo.correctedWord,
                  next: character,
                  mirror: mirrorSync
              )
        else { return }
        suggestionState?.pendingUndo = nil
    }
}

extension DictusKeyboardBridge {

    /// `ce st` → `c'est`, `qu il` → `qu'il` (#1006): the space between the two words
    /// stood for an apostrophe, so both are replaced, with the usual undo chip.
    /// Returns the elision now in the text, which the typing journal records as the
    /// word's final text (#1001). Nil when nothing was replaced: refused here before,
    /// mirror suspect, or the context does not end with the two words. The caller then
    /// commits the word alone.
    fileprivate func replaceElisionAcrossSpace(
        context: String,
        previousWord: String,
        word: String,
        trailing: String
    ) -> String? {
        let span = "\(previousWord) \(word)"
        guard let state = suggestionState, let memory = rejectionMemory,
              let elision = state.elisionAcrossSpace(previousWord: previousWord, word: word),
              context.hasSuffix(span) else { return nil }
        let prefix = context.dropLast(span.count)
        // Not countable: the two words are never learned as one.
        guard case .correct = memory.commit(prefix: prefix, word: span, proposedCorrection: elision, countable: false)
        else { return nil }
        #if DEBUG
        // The branch the journal records for the word (#1001).
        AutocorrectDebugLog.autocorrectDecision(original: span, corrected: elision, branch: "elision-repair", prevWord: nil)
        #endif
        switch applyAutocorrect(state: state, freshWord: span, correction: elision, trailing: trailing, previousWord: nil) {
        case .applied:
            memory.correctionApplied(prefix: prefix, typed: span, corrected: elision)
            TypingSessionLog.counters.correctionApplied(.autocorrection)
            BilingualAutocorrect.current?.commitAcrossSpace(elision)
            return elision
        case .refused(let reason):
            #if DEBUG
            AutocorrectDebugLog.replacementAborted(
                word: span, reason: reason,
                contextTail: Self.contextTail(controller?.textDocumentProxy.documentContextBeforeInput)
            )
            #endif
            return nil
        }
    }

    /// `well see` -> `we'll see` (#1104): the word the space bar keeps decides the one before
    /// it, which is replaced with both, with the usual undo chip (it restores both words).
    /// The same guards as `replaceElisionAcrossSpace`: the context must end with the two
    /// words, the rejection memory must not hold a refusal at the word before, and the
    /// counting site re-reads the live document before it deletes. On top, the text before
    /// the word must still end as the last space left it (`contractionAnchor`): a caret moved
    /// or a host's edit leaves the word before alone. Returns whether the two were replaced.
    fileprivate func reviseContractionBeforeCursor(context: String, word: String, trailing: String) -> Bool {
        guard let state = suggestionState, let memory = rejectionMemory,
              let revision = state.contractionRevision(context: context, word: word, anchor: contractionAnchor,
                                                       hostAddsCapitals: hostAddsCapitals()),
              context.hasSuffix(revision.span) else { return false }
        let prefix = context.dropLast(revision.span.count)
        // Not countable: the two words are never learned as one.
        guard case .correct = memory.commit(prefix: prefix, word: revision.span,
                                            proposedCorrection: revision.replacement, countable: false)
        else { return false }
        #if DEBUG
        AutocorrectDebugLog.autocorrectDecision(original: revision.span, corrected: revision.replacement,
                                                branch: "context-revision", prevWord: nil)
        #endif
        switch applyAutocorrect(state: state, freshWord: revision.span, correction: revision.replacement,
                                trailing: trailing, previousWord: nil) {
        case .applied:
            memory.correctionApplied(prefix: prefix, typed: revision.span, corrected: revision.replacement)
            TypingSessionLog.counters.correctionApplied(.autocorrection)
            return true
        case .refused(let reason):
            #if DEBUG
            AutocorrectDebugLog.replacementAborted(
                word: revision.span, reason: reason,
                contextTail: Self.contextTail(controller?.textDocumentProxy.documentContextBeforeInput)
            )
            #endif
            return false
        }
    }

    /// `une machine a laver` -> `une machine à laver` (#980): the word the space bar keeps
    /// corrects the one the last space committed, both words rewritten, with the usual undo
    /// chip (it restores both). The rule, the anchor check, the mirror's refusals (suspect or
    /// dormant surplus) and the rejection memory are all `RetroactiveCountingSite.revise`'s.
    /// Called only where this press changed nothing else: one visible change per space.
    /// Returns whether the two were replaced.
    fileprivate func reviseRetroactively(word: String, trailing: String) -> Bool {
        guard let state = suggestionState, let memory = rejectionMemory, let previous = retroactivePrevious
        else { return false }
        guard let revision = RetroactiveCountingSite.revise(
            editor: documentEditor,
            at: .init(word: word, previous: previous, rules: state.retroactiveRules(previous: previous.typed, word: word),
                      changedText: false, trailing: trailing),
            memory: memory, mirror: mirrorSync
        ) else { return false }
        TypingSessionLog.counters.correctionApplied(.retroRevision)
        didReplaceBeforeCursor(state: state, original: revision.span, corrected: revision.replacement, trailing: trailing)
        return true
    }

    /// Records the word the space bar committed and the text it left, for the next word's
    /// retroactive correction (#980). Nothing while the switch is off.
    fileprivate func noteRetroactivePrevious() {
        let commit = spaceCommit
        spaceCommit = nil
        guard RetroactiveChoice.isOn, let commit,
              let context = controller?.textDocumentProxy.documentContextBeforeInput else {
            retroactivePrevious = nil
            return
        }
        retroactivePrevious = RetroactiveCorrection.CommittedWord(
            anchor: context, typed: commit.typed, written: commit.written
        )
    }

    /// Records what the space bar left before the cursor, for the next word's revision
    /// (#1104). Nothing while the switch is off.
    /// No anchor after a space that wrote a text replacement's phrase: the word before the
    /// next one is then the user's shortcut output, which no revision may change.
    fileprivate func noteContractionAnchor() {
        let afterShortcut = lastCommitWasTextReplacement
        lastCommitWasTextReplacement = false
        contractionAnchor = ContractionChoice.isOn && !afterShortcut
            ? controller?.textDocumentProxy.documentContextBeforeInput : nil
    }

    /// Whether the focused field capitalises, by the English capital I's own rule
    /// (`SuggestionState.addsCapitals`, #1103), read now. Where it does not, the context choice
    /// writes `i'd`, not `I'd` (#1104, Hex's `withoutAddedCapitals`), as the capital I leaves
    /// `i'd` there: the two switches agree on every field.
    fileprivate func hostAddsCapitals() -> Bool {
        guard let proxy = controller?.textDocumentProxy else { return true }
        return SuggestionState.addsCapitals(proxy)
    }

    /// Last ~30 characters of a context string, for DEBUG replacement logs.
    /// Keeps log lines short while showing the text around the replacement site.
    static func contextTail(_ context: String?) -> String {
        guard let context = context else { return "<nil>" }
        return String(context.suffix(30))
    }
}

#if DEBUG
// MARK: - Typing journal (#1001)

extension DictusKeyboardBridge {
    /// Opens the journal's record of the word being committed, with the bar as it
    /// stands before the commit clears it.
    func beginJournalWord(_ word: String, previous: String?, committedBy key: String, bar state: SuggestionState) {
        TypingJournal.beginWord(
            typed: word, previous: previous, committedBy: key,
            bar: TypingJournalBar(mode: "\(state.mode)", words: state.suggestions)
        )
    }
}
#endif

// MARK: - Delete swipe (#609)

/// Press backspace and slide left to delete word by word, slide back right to get the words
/// back, lift to keep what is deleted (`DeleteWordSwipe`, ported from Hex). The keyboard view
/// reports the finger; this side owns the edits and keeps the suggestion bar, the shift and
/// the undo chip in step with them.
///
/// The tap is untouched: backspace still deletes one character on touch-down and repeats on
/// a stationary hold at the cadence #419 measured. The slide takes over only once the finger
/// is a letter key's width left of where it went down, and the view stops the repeat then.
extension DictusKeyboardBridge {

    /// Backspace went down at `x`, after its touch-down deletion. `step` is a letter key's
    /// width: one word per key width, as in Hex.
    ///
    /// Starts nothing when "Effacer en glissant" is off in the app's Keyboard settings: the
    /// moves then delete nothing and leave the repeat running, so backspace is a plain held
    /// key; the view still keeps the finger on it, so no other key is typed on lift. Read
    /// here, at each touch-down, so a change in the app holds from the next press.
    func deleteSwipeBegan(atX x: CGFloat, step: CGFloat) {
        deleteSwipe = DeleteWordSwipe.begin(
            .forKeyboard(),
            editor: documentEditor,
            mirror: mirrorSync,
            startX: Double(x),
            step: Double(step),
            touchDownDeletion: lastBackspaceDeletion,
            touchDownWord: lastBackspaceSwipedWord
        )
        lastBackspaceDeletion = nil
        lastBackspaceSwipedWord = nil
    }

    /// The backspace finger moved. True once the slide owns the touch, which is the view's
    /// cue to stop the repeat.
    func deleteSwipeMoved(toX x: CGFloat) -> Bool {
        guard let swipe = deleteSwipe else { return false }
        let wasActive = swipe.isActive
        guard let change = swipe.move(toX: Double(x)) else { return false }
        if !wasActive {
            // The chip offers to undo a correction this slide may be about to delete, and
            // a word typed back is plain text, not that correction any more. The held word
            // delete drops it for the same reason.
            suggestionState?.pendingUndo = nil
        }
        // One tick per word, deleted or typed back, as Hex gives it. No click: Hex gives none,
        // and a click per word at a finger's speed is a rattle. `keyTapped` honours the
        // haptics setting.
        for _ in 0..<change.steps {
            HapticFeedback.keyTapped()
        }
        if change.steps > 0 { deleteSwipeEdited() }
        return true
    }

    /// The backspace finger lifted, or its touch ended any other way (a second finger, the
    /// keyboard torn down mid-slide, #390): what is deleted stays deleted.
    func deleteSwipeEnded() {
        guard let swipe = deleteSwipe else { return }
        deleteSwipe = nil
        let words = swipe.deletedWordCount
        swipe.finish()
        guard swipe.isActive else { return }
        PersistentLog.log(.deleteSwipeEnded(words: words, frozen: swipe.isFrozen))
        // Taken as one deletion from where the slide began to where it ended, as the held
        // word delete is: a correction it erased counts as refused, and the rejection
        // memory forgets positions past the cursor.
        noteDeletion(before: swipe.contextAtActivation, after: controller?.textDocumentProxy.documentContextBeforeInput)
        deleteSwipeEdited()
    }

    /// The text before the cursor changed under the slide: what reads it is refreshed, as
    /// after any deletion.
    private func deleteSwipeEdited() {
        secondToLastInsertedCharacter = nil
        lastInsertedCharacter = nil
        updateCapitalization()
        updateAccentKeyDisplay()
        // `updateAsync` keeps the undo chip on screen while the text ends in a space, and
        // the slide has dropped the correction that chip offers to undo: left alone, the
        // bar would show "↶ bonjoru" with nothing behind it (seen in the simulator).
        if let state = suggestionState, state.pendingUndo == nil, state.mode == .undoAvailable {
            state.clear()
        }
        let context = controller?.textDocumentProxy.documentContextBeforeInput
        noteSpatialSlideEdit(after: context)
        suggestionState?.updateAsync(context: context)
    }
}
