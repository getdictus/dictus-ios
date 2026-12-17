// DictusCore/Sources/DictusCore/TextCorrection/LearnedWordsList.swift
// What the « Mots appris » screen shows, refreshed and deleted from (#820).
import Combine
import Foundation

/// The « Mots appris » screen's list: read from the store, sorted by `LearnedWordReview`,
/// and shortened when the user deletes a word.
///
/// WHY in DictusCore and not in the view: a refresh reads the store, then sorts off the
/// main thread, and two refreshes can overlap (one on coming back to the foreground, one
/// after a delete). Which one may publish is the part that can go wrong, and here it is
/// tested without a simulator (`LearnedWordsListTests`).
@MainActor
public final class LearnedWordsList: ObservableObject {

    /// Sorts the words read from the store (`LearnedWordReview.entries`, off the main
    /// thread in the app): the learned words with their uses, and their casings.
    public typealias Sort = @Sendable (_ learned: [String: Int], _ casings: [String: String]) async -> [LearnedWordReview.Entry]

    /// Nil until the first refresh publishes, so the screen never shows its empty state
    /// before the list.
    @Published public private(set) var entries: [LearnedWordReview.Entry]?

    private let dictionary: UserDictionary

    /// Which refresh may publish: each refresh takes the next number, and a delete moves
    /// past every number taken. A refresh publishes only if its number is still the last.
    ///
    /// WHY: a refresh that read the store before a delete, or before a later refresh, may
    /// end its sort after them. Publishing it would show a deleted word again, or an older
    /// list, until the next refresh.
    private var generation = 0

    public init(dictionary: UserDictionary = .shared) {
        self.dictionary = dictionary
    }

    /// Reloads the store, so what the keyboard learned since is shown, then sorts.
    /// Publishes nothing if a delete or a later refresh came first, or if the task was
    /// cancelled (the screen left, or the keyboard language changed).
    public func refresh(sortedBy sort: Sort) async {
        generation += 1
        let mine = generation
        dictionary.reload()
        let learned = dictionary.allLearnedWords
        let casings = learned.keys.reduce(into: [String: String]()) { casings, word in
            casings[word] = dictionary.casing(of: word)
        }
        let sorted = await sort(learned, casings)
        guard mine == generation, !Task.isCancelled else { return }
        entries = sorted
    }

    /// Forgets `words` (keys of `UserDictionary.allLearnedWords`) and drops their rows.
    public func delete(_ words: [String]) {
        // Before the store changes: a refresh still sorting read it before this delete.
        generation += 1
        for word in words {
            LearnedWordDeletion.forget(word, in: dictionary)
        }
        entries?.removeAll { words.contains($0.word) }
    }
}
