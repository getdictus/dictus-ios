// DictusCore/Sources/DictusCore/TextCorrection/RetroactiveCorrection.swift
// The next word corrects the word before it (#980): `une machine a laver` -> `à laver`.
import Foundation

/// Corrects the word committed one space ago, once the word after it shows what it is.
///
/// WHY at the next space and not at the first one: at the space after `a` in
/// `une machine a`, nothing on the left says `à` (#971 left it alone on purpose, since `le
/// chien a` is the verb). `laver` does: the verb `a` is never followed by an infinitive.
/// Apple's keyboard does the same in the other direction, taking back an `à` it wrote at the
/// space once a participle follows (`la boulangerie à` -> `a fermé`, PR #979).
///
/// What the keyboard keeps between two spaces is a `CommittedWord`: the text before the cursor
/// right after the space, and the word as typed and as written. Only that is trusted. The
/// revision is refused unless the text before the word being committed is still that text, so
/// a caret moved, a host edit or a paste leaves the word before alone.
///
/// The edit itself is `RetroactiveCountingSite`: it reaches behind a boundary the keyboard
/// wrote, which no other counting site does, so it is the one site that also refuses on a
/// dormant mirror surplus (#530).
public enum RetroactiveCorrection {

    /// A word the space bar committed, as the keyboard knows it at the next space.
    public struct CommittedWord: Equatable, Sendable {
        /// The text before the cursor right after the space that committed the word.
        public let anchor: String
        /// The word as the user typed it.
        public let typed: String
        /// The word as the space bar wrote it: `typed`, or its correction.
        public let written: String

        public init(anchor: String, typed: String, written: String) {
            self.anchor = anchor
            self.typed = typed
            self.written = written
        }
    }

    /// The two words as they are, and what replaces them.
    public struct Revision: Equatable, Sendable {
        /// The text the space bar replaces: the word before, its space, the word committed.
        public let span: String
        /// What it writes instead: the revised word, the same space, the same word.
        public let replacement: String
        /// The word before, as the document held it.
        public let original: String
        /// The word before, revised.
        public let revised: String
    }

    /// The revision of the word before `word`, or nil to leave it.
    ///
    /// - Parameters:
    ///   - context: the text before the cursor, ending with `word`.
    ///   - word: the word being committed, which the space bar keeps as typed.
    ///   - previous: the word the last space committed; nil when the keyboard holds none.
    ///   - rules: the language's `retroactiveHomographs`; empty outside French.
    public static func revision(
        context: String,
        word: String,
        previous: CommittedWord?,
        rules: [ContextualHomograph]
    ) -> Revision? {
        guard let previous, !rules.isEmpty, !word.isEmpty, !previous.written.isEmpty,
              context.hasSuffix(word) else { return nil }
        let before = context.dropLast(word.count)
        guard anchorHolds(before: before, anchor: previous.anchor) else { return nil }
        // The word before, then exactly one space: a full stop, a comma or a second space
        // between them is a boundary the word after does not reach across.
        let gap = previous.written + " "
        guard before.hasSuffix(gap) else { return nil }
        let head = before.dropLast(gap.count)
        if let glued = head.last, glued.isLetter || glued.isNumber || glued == "'" || glued == "\u{2019}" {
            return nil
        }
        guard let revised = rules.lazy.compactMap({
            $0.retroactiveForm(typed: previous.typed, written: previous.written, next: word, before: String(head))
        }).first, revised != previous.written else { return nil }
        return Revision(span: gap + word, replacement: revised + " " + word,
                        original: previous.written, revised: revised)
    }

    /// Characters of the anchor the text before the word must end with: as many as the
    /// rejection memory's position key reads, as the English revision checks it (#1104).
    public static let anchorLength = AutocorrectRejectionMemory.keyLength

    /// Whether `before` is still the text the last space left. Two long readings may be windows
    /// that start at different places, so their last `anchorLength` characters must agree; a
    /// short one is the whole text before the caret and must be equal outright. The same rule
    /// as `EnglishContextChoice.revision`.
    static func anchorHolds(before: Substring, anchor: String) -> Bool {
        if anchor.count < anchorLength || before.count < anchorLength {
            return before == Substring(anchor)
        }
        return before.suffix(anchorLength) == anchor.suffix(anchorLength)
    }
}

/// Writes a `RetroactiveCorrection.Revision`: deletes the two words, inserts them revised.
public enum RetroactiveCountingSite {

    /// The refusal while a surplus lies dormant behind the last boundary.
    public static let dormantReason = "mirror-dormant-surplus"
    /// The refusal where the user refused a correction at the word before.
    public static let refusedHereReason = "refused-here"

    /// What one space bar press tells the retroactive correction (#980).
    public struct Space {
        /// The word the space commits, kept as typed.
        public let word: String
        /// What the last space committed.
        public let previous: RetroactiveCorrection.CommittedWord?
        /// The language's `retroactiveHomographs`; empty outside French.
        public let rules: [ContextualHomograph]
        /// True when this press already rewrote something: the word's own correction, an elision
        /// across the space, the English revision of #1104.
        public let changedText: Bool
        /// Written after the two words: a space, or nothing when a punctuation mark or a return
        /// commits the word and inserts itself afterwards.
        public let trailing: String

        public init(word: String, previous: RetroactiveCorrection.CommittedWord?, rules: [ContextualHomograph],
                    changedText: Bool, trailing: String = " ") {
            self.word = word
            self.previous = previous
            self.rules = rules
            self.changedText = changedText
            self.trailing = trailing
        }
    }

    /// The space bar's step, as the keyboard and the bench run it: asks the rules about the
    /// word before `space.word`, then applies the revision. Returns it when the text changed.
    ///
    /// At most one visible change per space: when `space.changedText`, nothing is asked. The
    /// undo chip holds one change.
    @discardableResult
    public static func revise(
        editor: TextDocumentEditing,
        at space: Space,
        memory: AutocorrectRejectionMemory,
        mirror: MirrorSyncState
    ) -> RetroactiveCorrection.Revision? {
        guard !space.changedText, let context = editor.contextBeforeInput,
              let revision = RetroactiveCorrection.revision(context: context, word: space.word, previous: space.previous,
                                                            rules: space.rules),
              case .applied = apply(editor: editor, revision: revision, trailing: space.trailing, memory: memory,
                                    mirror: mirror)
        else { return nil }
        return revision
    }

    /// Decides and performs the revision, or touches nothing.
    ///
    /// Refuses, in this order:
    /// - while the mirror is suspect, or holds a surplus a boundary put to sleep. Every other
    ///   site counts only the current word, which begins after the last boundary, so a dormant
    ///   surplus is behind it; this one counts back across that boundary into the word before,
    ///   where the surplus may sit (`MirrorSyncState.noteBoundaryInserted`);
    /// - when the live context does not end with the span;
    /// - when the user refused a correction at the word before (`AutocorrectRejectionMemory`):
    ///   an undo of an earlier revision there sticks.
    ///
    /// The edit is `AutocorrectCountingSite.apply` on the two-word span: the live suffix check,
    /// the delete, the insert, the trailing space, the mirror's accounting and its boundary.
    /// The revision is then recorded at the word before's position, so the undo chip's
    /// `correctionUndone` lands there.
    @discardableResult
    public static func apply(
        editor: TextDocumentEditing,
        revision: RetroactiveCorrection.Revision,
        trailing: String = " ",
        memory: AutocorrectRejectionMemory,
        mirror: MirrorSyncState
    ) -> AutocorrectCountingSite.Outcome {
        if mirror.isSuspect || mirror.hasDormantSurplus {
            mirror.noteSuppressedCorrection()
            let reason = mirror.isSuspect ? MirrorGatedReplacement.suspectReason : dormantReason
            #if DEBUG
            AutocorrectDebugLog.mirrorSuppressed(site: "retroactive", word: revision.span, reason: reason)
            #endif
            return .refused(reason: reason)
        }
        guard let context = editor.contextBeforeInput, context.hasSuffix(revision.span) else {
            return .refused(reason: "suffix-mismatch")
        }
        let prefix = context.dropLast(revision.span.count)
        // Not countable: the two words are never learned as one.
        guard memory.commit(prefix: prefix, word: revision.span, proposedCorrection: revision.replacement,
                            countable: false) == .correct else {
            return .refused(reason: refusedHereReason)
        }
        let outcome = AutocorrectCountingSite.apply(
            editor: editor, word: revision.span, correction: revision.replacement,
            trailing: trailing, previousWord: nil, mirror: mirror
        )
        if case .applied = outcome {
            memory.correctionApplied(prefix: prefix, typed: revision.span, corrected: revision.replacement)
            #if DEBUG
            AutocorrectDebugLog.autocorrectDecision(
                original: revision.span, corrected: revision.replacement, branch: "retroactive", prevWord: nil
            )
            #endif
        }
        return outcome
    }
}
