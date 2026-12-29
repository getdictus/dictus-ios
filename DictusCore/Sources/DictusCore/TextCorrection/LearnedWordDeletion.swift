// DictusCore/Sources/DictusCore/TextCorrection/LearnedWordDeletion.swift
// Deleting one learned word from the app's « Mots appris » screen (#820).
import Foundation

/// One learned word deleted from the app, without losing what the keyboard learned since
/// the screen was opened.
///
/// WHY the store is read again first: the app and the keyboard each hold the dictionary
/// in memory and write all of it on every change (`UserDictionary`). A word the keyboard
/// learned while the screen was open is on disk but not in the app's copy, and forgetting
/// from that copy would write it over and drop the new word. `reload()` first makes the
/// app's copy the disk's. The keyboard picks the deletion up the same way, with the
/// `reload()` it runs on every appearance (`KeyboardViewController.viewWillAppear`).
///
/// A keyboard on screen at the same time as the app (iPad split view or Slide Over) reads
/// this save before its own next one, and `forget(_:)` reads that keyboard's last (#1293).
/// Its own copy keeps the deleted word until then.
public enum LearnedWordDeletion {

    /// Forgets `word` (a key of `UserDictionary.allLearnedWords`) and nothing else.
    public static func forget(_ word: String, in dictionary: UserDictionary = .shared) {
        dictionary.reload()
        dictionary.forget(word)
    }
}
