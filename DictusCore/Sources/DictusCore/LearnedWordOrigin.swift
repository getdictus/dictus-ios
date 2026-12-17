// DictusCore/Sources/DictusCore/LearnedWordOrigin.swift
// Where a learned word comes from, as far as the store knows (#1297).
import Foundation

/// What taught `UserDictionary` a word, stored beside it under
/// `UserDictionary.originKey`.
///
/// WHY it matters: a word learned by plain repetition may be a typo the corrector had no
/// answer for, typed twice (`bonjuor`). Such a word, when it sits near a common word, is
/// no longer untouchable: the bar offers the correction, and picking it twice forgets the
/// word (`LearnedWordDoubts`). A word the user chose is never questioned.
///
/// A learned word with no origin was learned before origins were kept. Nothing says how,
/// so it is treated as chosen: protected, as every learned word was before #1297.
public enum LearnedWordOrigin: String, Sendable {
    /// Learned on its second plain use (`UserDictionary.recordUsage`), and nothing else
    /// said about it since.
    case repetition
    /// The user said they mean the word: Undo, the typed word tapped in the bar
    /// (`UserDictionary.learn`), or the word typed again where its correction was erased
    /// (`UserDictionary.insistedWordOrigin`). On a word still pending, it is remembered so
    /// the word is learned protected when it reaches its second use.
    case choice
}
