// DictusCore/Tests/DictusCoreTests/UserDictionaryRealPathsTests.swift
// The app's and the keyboard's real write paths, run against each other (#1293).
import XCTest
@testable import DictusCore

/// WHY next to `UserDictionaryTwoWritersTests`: that file interleaves bare `reload()`,
/// `forget` and `learn` calls. This one goes through what the screens and the keyboard
/// really call: `LearnedWordDeletion` and `LearnedWordsList` (#820), the 300-day discard a
/// refresh runs, and the one-shot duplicate prune. Same stand-in for the two processes: two
/// instances on one store and one lock file, with the same limits.
///
/// HOW a write is placed in the middle of a call that cannot be paused: UserDefaults posts
/// `didChangeNotification` synchronously on every `set` (see `UserDictionary`'s header), so
/// an observer runs the other side's write between two writes of the call under test.
@MainActor
final class UserDictionaryRealPathsTests: XCTestCase {

    private let now = Int(Date().timeIntervalSince1970)
    private var expired: Int { now - (UserDictionary.staleAfterDays + 1) * 86_400 }

    nonisolated private var lockURL: URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("dictus-1293-real-paths.lock")
    }

    override func setUp() async throws {
        try await super.setUp()
        clearStore()
    }

    override func tearDown() async throws {
        clearStore()
        try await super.tearDown()
    }

    nonisolated private func clearStore() {
        try? FileManager.default.removeItem(at: lockURL)
        for key in [
            UserDictionary.storageKey, UserDictionary.lastUsedKey, UserDictionary.casingKey,
            UserDictionary.pendingKey, UserDictionary.prunedTrieDuplicatesKey
        ] {
            AppGroup.defaults.removeObject(forKey: key)
        }
    }

    private func process() -> UserDictionary { UserDictionary(lockURL: lockURL) }

    private func seed(_ words: [String: Int], lastUsed: [String: Int]) {
        AppGroup.defaults.set(words, forKey: UserDictionary.storageKey)
        AppGroup.defaults.set(lastUsed, forKey: UserDictionary.lastUsedKey)
    }

    private var storedWords: [String: Int] {
        AppGroup.defaults.dictionary(forKey: UserDictionary.storageKey) as? [String: Int] ?? [:]
    }

    /// Runs `write` once, at the first UserDefaults write `body` makes.
    private func interleave(_ write: @escaping () -> Void, during body: () async -> Void) async {
        var pending: (() -> Void)? = write
        let observer = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification, object: nil, queue: nil
        ) { _ in
            let run = pending
            pending = nil
            run?()
        }
        await body()
        NotificationCenter.default.removeObserver(observer)
        XCTAssertNil(pending, "Precondition: the other side wrote during the call")
    }

    // MARK: - Deleting from « Mots appris » (#820)

    /// The user swipes « maeche » away in the list. The keyboard beside the app then types
    /// « grokbot » from the copy it read before.
    func testAWordDeletedFromTheListDoesNotComeBackThroughTheKeyboard() async {
        seed(["maeche": 1, "grokbot": 1], lastUsed: ["maeche": now, "grokbot": now])
        let app = process()
        let keyboard = process()
        let list = LearnedWordsList(dictionary: app)

        await list.refresh { learned, casings in Self.entries(learned, casings) }
        list.delete(["maeche"])
        keyboard.recordUsage("grokbot")

        XCTAssertNil(storedWords["maeche"], "« maeche », deleted in the app, came back through the keyboard")
        XCTAssertEqual(storedWords["grokbot"], 2)
        await list.refresh { learned, casings in Self.entries(learned, casings) }
        XCTAssertEqual(list.entries?.map(\.word), ["grokbot"], "The list shows the deleted word again")
    }

    /// The keyboard learns « kubernetes » inside `LearnedWordDeletion.forget`, after its
    /// `reload()` read the store. « legacy » has no stamp, so that reload writes one: that
    /// write is where the keyboard's lands.
    func testAWordLearnedDuringADeletionIsNotLost() async {
        seed(["maeche": 1, "legacy": 1], lastUsed: ["maeche": now, "legacy": now])
        let keyboard = process()
        let app = process()
        seed(["maeche": 1, "legacy": 1], lastUsed: ["maeche": now])

        await interleave({ keyboard.learn("Kubernetes") }, during: {
            LearnedWordDeletion.forget("maeche", in: app)
        })
        // The keyboard's next appearance (`viewWillAppear`).
        keyboard.reload()

        XCTAssertEqual(storedWords["kubernetes"], 1, "« kubernetes », learned by the keyboard, was lost by the app's delete")
        XCTAssertNil(storedWords["maeche"], "« maeche » came back")
    }

    // MARK: - Opening the list, with a word unused for 300 days

    /// Opening the list discards « ancien » (300 days unused) and writes. The keyboard,
    /// whose copy still holds it, then types another word.
    func testAWordDiscardedByOpeningTheListDoesNotComeBackThroughTheKeyboard() async {
        // The keyboard read the store the day before « ancien » reached its 300 days.
        seed(["ancien": 1, "grokbot": 1], lastUsed: ["ancien": now, "grokbot": now])
        let keyboard = process()
        let app = process()
        seed(["ancien": 1, "grokbot": 1], lastUsed: ["ancien": expired, "grokbot": now])

        await LearnedWordsList(dictionary: app).refresh { learned, casings in Self.entries(learned, casings) }
        XCTAssertNil(storedWords["ancien"], "Precondition: opening the list discards it")
        keyboard.recordUsage("grokbot")

        XCTAssertNil(storedWords["ancien"], "« ancien », discarded by opening the list, came back through the keyboard")
        XCTAssertEqual(storedWords["grokbot"], 2)
    }

    /// The keyboard learns « kubernetes » while opening the list rewrites the store.
    func testAWordLearnedWhileOpeningTheListIsNotLost() async {
        let words = ["ancien": 1, "legacy": 1, "grokbot": 1]
        seed(words, lastUsed: ["ancien": now, "legacy": now, "grokbot": now])
        let keyboard = process()
        let app = process()
        seed(words, lastUsed: ["ancien": expired, "grokbot": now])

        await interleave({ keyboard.learn("Kubernetes") }, during: {
            await LearnedWordsList(dictionary: app).refresh { learned, casings in Self.entries(learned, casings) }
        })
        keyboard.reload()

        XCTAssertEqual(storedWords["kubernetes"], 1, "« kubernetes », learned by the keyboard, was lost by opening the list")
        XCTAssertNil(storedWords["ancien"])
    }

    // MARK: - The one-shot duplicate prune (#287)

    /// The app deletes « maeche », then the keyboard runs its prune from the copy it read
    /// before, which writes the whole dictionary.
    func testThePruneDoesNotBringBackAWordDeletedInTheApp() {
        seed(["maeche": 1, "maison": 1, "grokbot": 1], lastUsed: ["maeche": now, "maison": now, "grokbot": now])
        let app = process()
        let keyboard = process()

        LearnedWordDeletion.forget("maeche", in: app)
        keyboard.pruneTrieDuplicatesIfNeeded(using: TrieStub(known: ["maison"]))

        XCTAssertEqual(storedWords, ["grokbot": 1], "The prune wrote its older copy over the app's delete")
    }

    /// Same, with the delete landing while the prune asks the trie, between its snapshot
    /// and its commit.
    func testADeletionDuringThePruneLookupsHolds() {
        seed(["maeche": 1, "maison": 1, "grokbot": 1], lastUsed: ["maeche": now, "maison": now, "grokbot": now])
        let app = process()
        let keyboard = process()
        var deleted = false
        let trie = TrieStub(known: ["maison"]) {
            guard !deleted else { return }
            deleted = true
            LearnedWordDeletion.forget("maeche", in: app)
        }

        keyboard.pruneTrieDuplicatesIfNeeded(using: trie)

        XCTAssertTrue(deleted, "Precondition: the prune asked the trie, and the delete ran then")
        XCTAssertEqual(storedWords, ["grokbot": 1], "The prune wrote its older copy over the app's delete")
        XCTAssertTrue(keyboard.hasPrunedTrieDuplicates)
    }

    /// The other direction: the app, still on its copy from before the prune, deletes
    /// one word through a bare `forget` (the last step of every delete).
    func testAPrunedDuplicateDoesNotComeBackThroughTheApp() {
        seed(["maeche": 1, "maison": 1, "grokbot": 1], lastUsed: ["maeche": now, "maison": now, "grokbot": now])
        let app = process()
        let keyboard = process()

        app.reload()
        keyboard.pruneTrieDuplicatesIfNeeded(using: TrieStub(known: ["maison"]))
        app.forget("maeche")

        XCTAssertEqual(storedWords, ["grokbot": 1], "« maison », pruned once and for all, came back through the app")
    }

    // MARK: - Both sides at full speed

    /// The app deletes 40 words while the keyboard learns 40 others, on two threads. Every
    /// deleted word is gone and every learned word is there, whatever the interleaving.
    func testDeletionsAndLearningAtTheSameTimeLoseNothing() {
        let old = (0..<40).map { "vieux\($0)" }
        let new = (0..<40).map { "nouveau\($0)" }
        seed(
            Dictionary(uniqueKeysWithValues: old.map { ($0, 1) }),
            lastUsed: Dictionary(uniqueKeysWithValues: old.map { ($0, now) })
        )
        let app = process()
        let keyboard = process()

        DispatchQueue.concurrentPerform(iterations: 2) { side in
            if side == 0 {
                for word in old { LearnedWordDeletion.forget(word, in: app) }
            } else {
                for word in new { keyboard.learn(word) }
            }
        }
        app.reload()
        keyboard.reload()

        let lost = new.filter { storedWords[$0] == nil }.count
        let back = old.filter { storedWords[$0] != nil }.count
        XCTAssertEqual(lost, 0, "\(lost) of 40 words learned by the keyboard were lost")
        XCTAssertEqual(back, 0, "\(back) of 40 words deleted in the app came back")
    }

    // MARK: - Helpers

    nonisolated private static func entries(
        _ learned: [String: Int], _ casings: [String: String]
    ) -> [LearnedWordReview.Entry] {
        LearnedWordReview.entries(learned: learned, casing: { casings[$0] }, lexicon: nil)
    }
}

/// A base dictionary that knows `known`, and calls `onLookup` before each answer.
private final class TrieStub: FrequencyProvider {
    private let known: Set<String>
    private let onLookup: () -> Void

    init(known: Set<String>, onLookup: @escaping () -> Void = {}) {
        self.known = known
        self.onLookup = onLookup
    }

    var isReady: Bool { true }
    let frequencyScale = FrequencyScale.corpusCount
    func frequency(of word: String) -> UInt16 { known.contains(word) ? 1 : 0 }
    func wordExists(_ word: String) -> Bool {
        onLookup()
        return known.contains(word)
    }
}
