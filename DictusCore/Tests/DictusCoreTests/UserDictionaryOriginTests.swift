// DictusCore/Tests/DictusCoreTests/UserDictionaryOriginTests.swift
// Where a learned word comes from, and how many times its correction was picked (#1297).
import XCTest
@testable import DictusCore

/// WHY through the shared store and App Group UserDefaults, as `UserDictionaryTests`:
/// the keyboard and the app are two processes that only meet on disk, and a build
/// without #1297 reads the same keys. What is stored is the behaviour under test as much
/// as what the store answers.
final class UserDictionaryOriginTests: XCTestCase {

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
        let defaults = AppGroup.defaults
        defaults.removeObject(forKey: UserDictionary.prunedTrieDuplicatesKey)
        defaults.removeObject(forKey: UserDictionary.originKey)
        defaults.removeObject(forKey: UserDictionary.correctionPicksKey)
        UserDictionary.shared.reload()
    }

    private var store: UserDictionary { .shared }

    private func learnByRepetition(_ word: String) {
        for _ in 0..<UserDictionary.repetitionThreshold { store.recordUsage(word) }
    }

    private func stored<Value>(_ key: String, as _: Value.Type) -> [String: Value]? {
        AppGroup.defaults.dictionary(forKey: key) as? [String: Value]
    }

    private var storedOrigins: [String: String] { stored(UserDictionary.originKey, as: String.self) ?? [:] }
    private var storedPicks: [String: Int] { stored(UserDictionary.correctionPicksKey, as: Int.self) ?? [:] }

    private static var now: Int { Int(Date().timeIntervalSince1970) }

    /// Writes a store as a given build left it, then loads it the way the keyboard does
    /// at each appearance.
    private func seed(
        words: [String: Int],
        lastUsed: [String: Int]? = nil,
        casings: [String: String]? = nil,
        pending: [String: Int]? = nil,
        origins: [String: String]? = nil,
        picks: [String: Int]? = nil
    ) {
        let defaults = AppGroup.defaults
        defaults.set(words, forKey: UserDictionary.storageKey)
        let values: [(String, Any?)] = [
            (UserDictionary.lastUsedKey, lastUsed ?? words.mapValues { _ in Self.now }),
            (UserDictionary.casingKey, casings),
            (UserDictionary.pendingKey, pending),
            (UserDictionary.originKey, origins),
            (UserDictionary.correctionPicksKey, picks)
        ]
        for (key, value) in values {
            if let value { defaults.set(value, forKey: key) } else { defaults.removeObject(forKey: key) }
        }
        store.reload()
    }

    // MARK: - Where a word comes from

    func testAWordLearnedByRepetitionIsRecordedAsSuch() {
        learnByRepetition("bonjuor")

        XCTAssertTrue(store.isLearned("bonjuor"))
        XCTAssertEqual(store.origin(of: "bonjuor"), .repetition)
        XCTAssertTrue(store.isLearnedByRepetitionOnly("Bonjuor"))
        XCTAssertEqual(store.wordsLearnedByRepetitionOnly, ["bonjuor"])
        XCTAssertEqual(storedOrigins, ["bonjuor": "repetition"])
    }

    func testAWordTypedOnceIsNotLearnedAndHasNoOrigin() {
        store.recordUsage("bonjuor")

        XCTAssertNil(store.origin(of: "bonjuor"))
        XCTAssertFalse(store.isLearnedByRepetitionOnly("bonjuor"))
        XCTAssertEqual(storedOrigins, [:])
    }

    /// Undo, and the typed word tapped in the bar, both go through `learn()`.
    func testAWordKeptWithUndoOrTappedInTheBarIsProtected() {
        store.learn("bonjuor")

        XCTAssertEqual(store.origin(of: "bonjuor"), .choice)
        XCTAssertFalse(store.isLearnedByRepetitionOnly("bonjuor"))
        XCTAssertEqual(store.wordsLearnedByRepetitionOnly, [])
    }

    func testAnExplicitChoiceAfterRepetitionProtectsTheWordAndDropsItsPicks() {
        learnByRepetition("bonjuor")
        XCTAssertFalse(store.notePickedCorrection(for: "bonjuor"))
        XCTAssertEqual(store.correctionPicks(of: "bonjuor"), 1)

        store.learn("bonjuor")

        XCTAssertEqual(store.origin(of: "bonjuor"), .choice)
        XCTAssertEqual(store.correctionPicks(of: "bonjuor"), 0)
        XCTAssertEqual(storedPicks, [:])
        XCTAssertFalse(store.notePickedCorrection(for: "bonjuor"))
        XCTAssertFalse(store.notePickedCorrection(for: "bonjuor"))
        XCTAssertTrue(store.isLearned("bonjuor"), "a protected word is never forgotten by picks")
    }

    /// #1264: the word typed again where its correction was erased counts one use. It
    /// is a refusal, so the word it teaches is protected as with Undo.
    func testAWordTypedAgainAfterItsCorrectionWasErasedIsProtected() {
        store.recordUsage("bonjuor")
        store.noteInsistence(on: "bonjuor", .keepInsisted(countUsage: true))

        XCTAssertTrue(store.isLearned("bonjuor"))
        XCTAssertEqual(store.origin(of: "bonjuor"), .choice)
    }

    /// The refusal comes first, while the word is still pending: it is remembered, across
    /// a reload too, and the word is learned protected on its next plain use.
    func testARefusalWhileTheWordIsPendingStillProtectsItOnceLearned() {
        store.noteInsistence(on: "bonjuor", .keepInsisted(countUsage: true))
        XCTAssertFalse(store.isLearned("bonjuor"))
        XCTAssertEqual(storedOrigins, ["bonjuor": "choice"])

        store.reload()
        store.recordUsage("bonjuor")

        XCTAssertTrue(store.isLearned("bonjuor"))
        XCTAssertEqual(store.origin(of: "bonjuor"), .choice)
    }

    func testARefusalOnAWordLearnedByRepetitionProtectsIt() {
        learnByRepetition("bonjuor")
        store.noteInsistence(on: "bonjuor", .keepInsisted(countUsage: true))

        XCTAssertEqual(store.origin(of: "bonjuor"), .choice)
    }

    func testAWordLearnedBeforeOriginsWereKeptIsProtected() {
        seed(words: ["bonjuor": 5])

        XCTAssertNil(store.origin(of: "bonjuor"))
        XCTAssertFalse(store.isLearnedByRepetitionOnly("bonjuor"))
        XCTAssertFalse(store.notePickedCorrection(for: "bonjuor"))
        XCTAssertFalse(store.notePickedCorrection(for: "bonjuor"))
        XCTAssertTrue(store.isLearned("bonjuor"))
    }

    // MARK: - Picking the correction

    func testPickingTheCorrectionOnceKeepsTheWord() {
        learnByRepetition("bonjuor")

        XCTAssertFalse(store.notePickedCorrection(for: "bonjuor"))

        XCTAssertTrue(store.isLearned("bonjuor"))
        XCTAssertEqual(store.correctionPicks(of: "bonjuor"), 1)
        XCTAssertEqual(storedPicks, ["bonjuor": 1])
        store.reload()
        XCTAssertEqual(store.correctionPicks(of: "bonjuor"), 1, "kept in the App Group")
    }

    func testPickingTheCorrectionTwiceForgetsTheWordAndEveryKeyItHad() {
        learnByRepetition("Bonjuor")
        store.learn("grokbot")

        XCTAssertFalse(store.notePickedCorrection(for: "bonjuor"))
        XCTAssertTrue(store.notePickedCorrection(for: "BONJUOR"))

        XCTAssertFalse(store.isLearned("bonjuor"))
        XCTAssertNil(store.origin(of: "bonjuor"))
        XCTAssertNil(store.casing(of: "bonjuor"))
        XCTAssertEqual(store.correctionPicks(of: "bonjuor"), 0)
        XCTAssertEqual(stored(UserDictionary.storageKey, as: Int.self), ["grokbot": 1])
        XCTAssertEqual(Set((stored(UserDictionary.lastUsedKey, as: Int.self) ?? [:]).keys), ["grokbot"])
        XCTAssertEqual(stored(UserDictionary.casingKey, as: String.self), ["grokbot": "grokbot"])
        XCTAssertEqual(storedOrigins, ["grokbot": "choice"])
        XCTAssertEqual(storedPicks, [:])

        // Forgotten for good: typed once more, it is a first use again.
        XCTAssertFalse(store.recordUsage("bonjuor"))
        XCTAssertFalse(store.isLearned("bonjuor"))
    }

    // MARK: - Last use

    /// The bar offering a correction means a space does not count the word (#993). A
    /// word that is only ever kept that way must not age out for it.
    func testRefreshingTheLastUseKeepsTheCount() {
        let old = Self.now - 200 * 86_400
        seed(words: ["bonjuor": 2], lastUsed: ["bonjuor": old], origins: ["bonjuor": "repetition"])

        store.refreshLastUse(of: "Bonjuor")

        XCTAssertEqual(store.allLearnedWords, ["bonjuor": 2])
        XCTAssertGreaterThan(store.learnedWordsByLastUsed["bonjuor"] ?? 0, Self.now - 60)
        XCTAssertGreaterThan(stored(UserDictionary.lastUsedKey, as: Int.self)?["bonjuor"] ?? 0, Self.now - 60)

        store.refreshLastUse(of: "zorglub")
        XCTAssertNil(store.learnedWordsByLastUsed["zorglub"], "an unknown word is not stamped")
    }

    // MARK: - Data written before #1297

    func testAStoreWrittenBeforeOriginsReadsBackIdentically() {
        let words = ["kubernetes": 3, "grokbot": 2]
        let stamps = ["kubernetes": Self.now - 86_400, "grokbot": Self.now - 2 * 86_400]
        seed(words: words, lastUsed: stamps, casings: ["kubernetes": "Kubernetes"], pending: ["zorglub": 1])

        XCTAssertEqual(store.allLearnedWords, words)
        XCTAssertEqual(store.learnedWordsByLastUsed, stamps)
        XCTAssertEqual(store.casing(of: "kubernetes"), "Kubernetes")
        XCTAssertEqual(stored(UserDictionary.storageKey, as: Int.self), words, "the main key keeps its shape")
        XCTAssertEqual(stored(UserDictionary.pendingKey, as: Int.self), ["zorglub": 1])
        XCTAssertNil(AppGroup.defaults.object(forKey: UserDictionary.originKey), "a load alone writes no origin")
        XCTAssertNil(AppGroup.defaults.object(forKey: UserDictionary.correctionPicksKey))

        // Learning by repetition and a pick later, the main key is still word → count.
        store.recordUsage("zorglub")
        XCTAssertFalse(store.notePickedCorrection(for: "zorglub"))
        XCTAssertEqual(stored(UserDictionary.storageKey, as: Int.self), ["kubernetes": 3, "grokbot": 2, "zorglub": 2])
        XCTAssertEqual(storedOrigins, ["zorglub": "repetition"])
        XCTAssertEqual(storedPicks, ["zorglub": 1])
    }

    // MARK: - Every path that removes a word cleans the new keys

    func testForgetCleansTheNewKeys() {
        learnByRepetition("bonjuor")
        store.notePickedCorrection(for: "bonjuor")
        store.noteInsistence(on: "zorglub", .keepInsisted(countUsage: true))

        store.forget("bonjuor")
        store.forget("zorglub")

        XCTAssertEqual(storedOrigins, [:])
        XCTAssertEqual(storedPicks, [:])
    }

    func testResetCleansTheNewKeys() {
        learnByRepetition("bonjuor")
        store.notePickedCorrection(for: "bonjuor")
        store.noteInsistence(on: "zorglub", .keepInsisted(countUsage: true))

        store.resetAll()

        XCTAssertNil(store.origin(of: "bonjuor"))
        XCTAssertEqual(storedOrigins, [:])
        XCTAssertEqual(storedPicks, [:])
    }

    func testThePruneCleansTheNewKeys() {
        learnByRepetition("chat")
        store.notePickedCorrection(for: "chat")
        store.noteInsistence(on: "pomme", .keepInsisted(countUsage: true))
        learnByRepetition("bonjuor")

        store.pruneTrieDuplicatesIfNeeded(using: MockFrequencyProvider(frequencies: ["chat": 900, "pomme": 400]))

        XCTAssertFalse(store.isLearned("chat"))
        XCTAssertEqual(storedOrigins, ["bonjuor": "repetition"])
        XCTAssertEqual(storedPicks, [:])
    }

    func testEvictionCleansTheNewKeys() {
        var words: [String: Int] = [:]
        for index in 0..<(UserDictionary.maxLearnedWords - 1) { words["filler\(index)"] = 2 }
        words["bonjuor"] = 2
        var stamps = words.mapValues { _ in Self.now - 10 * 86_400 }
        stamps["bonjuor"] = Self.now - 200 * 86_400
        seed(words: words, lastUsed: stamps, origins: ["bonjuor": "repetition"], picks: ["bonjuor": 1])
        XCTAssertEqual(storedPicks, ["bonjuor": 1], "precondition: the load keeps a valid pick")

        store.learn("nouveau")

        XCTAssertFalse(store.isLearned("bonjuor"), "the least recently used goes")
        XCTAssertEqual(storedOrigins, ["nouveau": "choice"])
        XCTAssertEqual(storedPicks, [:])
    }

    func testTheStaleDiscardCleansTheNewKeys() {
        seed(
            words: ["bonjuor": 2, "grokbot": 2],
            lastUsed: ["bonjuor": Self.now - 301 * 86_400, "grokbot": Self.now],
            origins: ["bonjuor": "repetition", "grokbot": "repetition"],
            picks: ["bonjuor": 1]
        )

        XCTAssertFalse(store.isLearned("bonjuor"))
        XCTAssertEqual(storedOrigins, ["grokbot": "repetition"])
        XCTAssertEqual(storedPicks, [:])
    }

    /// An older build of the other process removes words without knowing these keys,
    /// and a later one may store what this one does not read.
    func testLoadingRepairsWhatAnOlderBuildLeftBehind() {
        seed(
            words: ["kubernetes": 2, "grokbot": 1],
            pending: ["zorglub": 1, "pendingrep": 1],
            origins: ["kubernetes": "repetition", "grokbot": "choice", "zorglub": "choice",
                      "gone": "repetition", "weird": "banana", "pendingrep": "repetition"],
            picks: ["kubernetes": 1, "grokbot": 1, "gone": 1, "zero": 0]
        )

        XCTAssertEqual(storedOrigins, ["kubernetes": "repetition", "grokbot": "choice", "zorglub": "choice"])
        XCTAssertEqual(storedPicks, ["kubernetes": 1])
        XCTAssertEqual(store.allLearnedWords, ["kubernetes": 2, "grokbot": 1], "the words themselves are untouched")
    }

    func testEmptyingThePendingPadDropsTheOriginsOfItsWords() {
        store.noteInsistence(on: "bonjuor", .keepInsisted(countUsage: true))
        XCTAssertEqual(storedOrigins, ["bonjuor": "choice"])

        for index in 0...UserDictionary.maxPendingWords { store.recordUsage("pending\(index)") }

        XCTAssertEqual(storedOrigins, [:])
    }
}
