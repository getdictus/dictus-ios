// DictusCore/Tests/DictusCoreTests/LearnedWordDeletionTests.swift
// Deleting one learned word from the « Mots appris » screen (#820).
import XCTest
@testable import DictusCore

/// WHY through the shared store and App Group UserDefaults, as `UserDictionaryTests`
/// does: the deletion is only right if what is on disk afterwards is right, and the
/// keyboard is another process that only ever sees the disk.
final class LearnedWordDeletionTests: XCTestCase {

    override func setUp() {
        super.setUp()
        clearStore()
    }

    override func tearDown() {
        clearStore()
        super.tearDown()
    }

    private func clearStore() {
        UserDictionary.shared.resetAll()
        AppGroup.defaults.removeObject(forKey: UserDictionary.prunedTrieDuplicatesKey)
    }

    private var storedWords: [String: Int] {
        AppGroup.defaults.dictionary(forKey: UserDictionary.storageKey) as? [String: Int] ?? [:]
    }

    func testTheWordGoesAndTheOthersKeepTheirUsesAndCasing() {
        UserDictionary.shared.learn("maeche")
        for _ in 0..<3 { UserDictionary.shared.learn("WisprFlow") }
        UserDictionary.shared.learn("grokbot")
        UserDictionary.shared.learn("grokbot")

        LearnedWordDeletion.forget("maeche")

        XCTAssertFalse(UserDictionary.shared.isLearned("maeche"))
        XCTAssertEqual(UserDictionary.shared.allLearnedWords, ["wisprflow": 3, "grokbot": 2])
        XCTAssertEqual(UserDictionary.shared.casing(of: "wisprflow"), "WisprFlow")
        XCTAssertEqual(UserDictionary.shared.casing(of: "grokbot"), "grokbot")
        XCTAssertNil(UserDictionary.shared.casing(of: "maeche"))

        // A second read of the store, as the keyboard does on its next appearance.
        UserDictionary.shared.reload()
        XCTAssertEqual(UserDictionary.shared.allLearnedWords, ["wisprflow": 3, "grokbot": 2])
        XCTAssertEqual(UserDictionary.shared.casing(of: "wisprflow"), "WisprFlow")
        XCTAssertEqual(storedWords, ["wisprflow": 3, "grokbot": 2])
        XCTAssertNil((AppGroup.defaults.dictionary(forKey: UserDictionary.lastUsedKey) ?? [:])["maeche"])
    }

    /// The keyboard learned « kubernetes » while the screen was open: it is on disk, not
    /// in the app's copy. Deleting « maeche » must not write the app's stale copy over it.
    func testAWordTheKeyboardLearnedMeanwhileIsKept() {
        UserDictionary.shared.learn("maeche")
        UserDictionary.shared.learn("grokbot")

        // What the keyboard process writes: the whole map, with its new word.
        let stamp = Int(Date().timeIntervalSince1970)
        AppGroup.defaults.set(["maeche": 1, "grokbot": 1, "kubernetes": 2], forKey: UserDictionary.storageKey)
        AppGroup.defaults.set(["maeche": stamp, "grokbot": stamp, "kubernetes": stamp], forKey: UserDictionary.lastUsedKey)
        XCTAssertFalse(UserDictionary.shared.isLearned("kubernetes"), "Precondition: the app's copy is stale")

        LearnedWordDeletion.forget("maeche")

        XCTAssertEqual(storedWords, ["grokbot": 1, "kubernetes": 2])
        UserDictionary.shared.reload()
        XCTAssertEqual(UserDictionary.shared.allLearnedWords, ["grokbot": 1, "kubernetes": 2])
    }

    func testForgettingAWordThatIsNoLongerThereChangesNothing() {
        UserDictionary.shared.learn("grokbot")

        LearnedWordDeletion.forget("maeche")

        XCTAssertEqual(storedWords, ["grokbot": 1])
    }
}
