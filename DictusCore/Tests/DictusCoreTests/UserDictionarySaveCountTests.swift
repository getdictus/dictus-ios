// DictusCore/Tests/DictusCoreTests/UserDictionarySaveCountTests.swift
// The save counter must never make the learned words worse off than without it (#1293).
import XCTest
@testable import DictusCore

/// WHY next to `UserDictionaryTwoWritersTests`: that file holds what the counter brings.
/// This one holds what it must not break: a store that refuses writes or reads back empty,
/// a build that does not know the counter, a save that lands in the middle of a read, a
/// reset. As there, two instances stand for the two processes.
final class UserDictionarySaveCountTests: XCTestCase {

    private let now = Int(Date().timeIntervalSince1970)
    private static let keys = [
        UserDictionary.storageKey, UserDictionary.lastUsedKey, UserDictionary.casingKey,
        UserDictionary.pendingKey, UserDictionary.prunedTrieDuplicatesKey, UserDictionary.saveCountKey
    ]

    override func setUp() {
        super.setUp()
        clearStore()
        AppGroup.defaults.set(["maeche": 1, "grokbot": 1], forKey: UserDictionary.storageKey)
        AppGroup.defaults.set(["maeche": now, "grokbot": now], forKey: UserDictionary.lastUsedKey)
    }

    override func tearDown() {
        clearStore()
        super.tearDown()
    }

    private func clearStore() {
        for key in Self.keys { AppGroup.defaults.removeObject(forKey: key) }
    }

    private var storedWords: [String: Int] {
        AppGroup.defaults.dictionary(forKey: UserDictionary.storageKey) as? [String: Int] ?? [:]
    }

    private var storedDates: [String: Int] {
        AppGroup.defaults.dictionary(forKey: UserDictionary.lastUsedKey) as? [String: Int] ?? [:]
    }

    private var storedCasings: [String: String] {
        AppGroup.defaults.dictionary(forKey: UserDictionary.casingKey) as? [String: String] ?? [:]
    }

    private var saveCount: Int { AppGroup.defaults.integer(forKey: UserDictionary.saveCountKey) }

    // MARK: - A store that refuses writes, or reads back empty

    /// A keyboard whose saves are refused keeps the words of its session, whatever the app
    /// saves meanwhile, until its next `reload()`.
    func testAKeyboardWhoseSavesAreRefusedKeepsItsWords() throws {
        let store = try XCTUnwrap(FlakyDefaults(suiteName: AppGroup.identifier))
        let keyboard = UserDictionary(defaults: { store })
        let app = UserDictionary()
        store.refusesWrites = true

        keyboard.learn("Kubernetes")
        for _ in 0..<5 { app.recordUsage("grokbot") }
        keyboard.learn("WisprFlow")

        XCTAssertTrue(keyboard.isLearned("kubernetes"), "The app's saves emptied the session's words")
        XCTAssertTrue(keyboard.isLearned("wisprflow"))
        XCTAssertNil(storedWords["kubernetes"], "Precondition: the save was refused")
        keyboard.reload()
        XCTAssertEqual(keyboard.allLearnedWords, ["maeche": 1, "grokbot": 6], "reload() takes the store, as before")
    }

    /// The store reads back empty for a while: the copy in memory stays, and the next save
    /// writes the whole dictionary, not one word over nothing.
    func testAStoreThatReadsBackEmptyDoesNotEraseTheList() throws {
        let store = try XCTUnwrap(FlakyDefaults(suiteName: AppGroup.identifier))
        let keyboard = UserDictionary(defaults: { store })
        keyboard.recordUsage("grokbot")

        store.readsNothing = true
        keyboard.learn("Kubernetes")
        store.readsNothing = false
        keyboard.learn("WisprFlow")

        XCTAssertEqual(storedWords, ["maeche": 1, "grokbot": 2, "kubernetes": 1, "wisprflow": 1])
    }

    // MARK: - A list that cannot be read while the counter can

    /// The next change reads again because the app saved, and the list does not come: the copy
    /// in memory stays, and the change that follows a good read finds the app's word.
    func testAnUnreadableListIsNotTakenForAnEmptyOne() throws {
        let store = try XCTUnwrap(FlakyDefaults(suiteName: AppGroup.identifier))
        let keyboard = UserDictionary(defaults: { store })
        UserDictionary().recordUsage("grokbot")

        store.unreadableKey = UserDictionary.storageKey
        keyboard.learn("Kubernetes")
        XCTAssertEqual(storedWords, ["maeche": 1, "grokbot": 1, "kubernetes": 1], "The list shrank")

        UserDictionary().learn("WisprFlow")
        keyboard.recordUsage("zorgo")
        store.unreadableKey = nil
        keyboard.recordUsage("grokbot")
        XCTAssertEqual(storedWords, ["maeche": 1, "grokbot": 2, "kubernetes": 1, "wisprflow": 1])
    }

    /// Same with `reload()`, which repairs nothing from what it could not read.
    func testAReloadThatCannotReadTheListKeepsTheCopy() throws {
        let store = try XCTUnwrap(FlakyDefaults(suiteName: AppGroup.identifier))
        let keyboard = UserDictionary(defaults: { store })
        keyboard.learn("WisprFlow")

        store.unreadableKey = UserDictionary.storageKey
        XCTAssertEqual(posts { keyboard.reload() }, 0, "A repair was written")
        XCTAssertEqual(keyboard.allLearnedWords, ["maeche": 1, "grokbot": 1, "wisprflow": 1])
        keyboard.learn("Kubernetes")

        XCTAssertEqual(storedWords, ["maeche": 1, "grokbot": 1, "wisprflow": 1, "kubernetes": 1])
        XCTAssertEqual(UserDictionary().casing(of: "wisprflow"), "WisprFlow")
    }

    /// Everything reads back empty, counter included, at a `reload()`: the copy has dates, so
    /// the store had words. The copy stays and nothing is written.
    func testAReloadThatReadsNothingWritesNothing() throws {
        let store = try XCTUnwrap(FlakyDefaults(suiteName: AppGroup.identifier))
        let keyboard = UserDictionary(defaults: { store })
        keyboard.learn("WisprFlow")

        store.readsNothing = true
        XCTAssertEqual(posts { keyboard.reload() }, 0, "A repair was written")
        XCTAssertEqual(keyboard.allLearnedWords, ["maeche": 1, "grokbot": 1, "wisprflow": 1])
        XCTAssertEqual(storedWords, ["maeche": 1, "grokbot": 1, "wisprflow": 1])
    }

    // MARK: - A list that cannot be read just after the update, the counter still at 0

    /// Both processes hold their copy, and nothing was saved since the update. The list does
    /// not come while the app deletes « maeche »: the app must not save an empty list, which
    /// the keyboard would then take.
    func testADeletionWithAnUnreadableListJustAfterTheUpdateKeepsTheOtherWords() throws {
        let words = ["maeche": 1, "grokbot": 3, "kubernetes": 2]
        let dates = ["maeche": now - 900, "grokbot": now - 800, "kubernetes": now - 700]
        AppGroup.defaults.set(words, forKey: UserDictionary.storageKey)
        AppGroup.defaults.set(dates, forKey: UserDictionary.lastUsedKey)
        AppGroup.defaults.set(["grokbot": "GrokBot", "maeche": "Maeche"], forKey: UserDictionary.casingKey)
        let store = try XCTUnwrap(FlakyDefaults(suiteName: AppGroup.identifier))
        let app = UserDictionary(defaults: { store })
        let keyboard = UserDictionary()
        XCTAssertEqual(saveCount, 0, "Precondition: the counter is still at 0")

        store.unreadableKey = UserDictionary.storageKey
        LearnedWordDeletion.forget("maeche", in: app)
        store.unreadableKey = nil
        XCTAssertEqual(storedWords, ["grokbot": 3, "kubernetes": 2])
        keyboard.learn("WisprFlow")

        XCTAssertEqual(storedWords, ["grokbot": 3, "kubernetes": 2, "wisprflow": 1])
        XCTAssertEqual(storedDates.filter { $0.key != "wisprflow" }, ["grokbot": now - 800, "kubernetes": now - 700])
        XCTAssertEqual(storedCasings, ["grokbot": "GrokBot", "wisprflow": "WisprFlow"])
        app.recordUsage("grokbot")
        XCTAssertEqual(storedWords, ["grokbot": 4, "kubernetes": 2, "wisprflow": 1])
    }

    /// The first start after the update cannot read the list. Nothing is repaired, a prune
    /// waits, and the next change reads the list although the counter has not moved.
    func testAnUnreadableFirstStartAfterTheUpdateReadsAgain() throws {
        let dates = ["maeche": now - 900, "grokbot": now - 800]
        AppGroup.defaults.set(dates, forKey: UserDictionary.lastUsedKey)
        let store = try XCTUnwrap(FlakyDefaults(suiteName: AppGroup.identifier))

        store.unreadableKey = UserDictionary.storageKey
        let keyboard = UserDictionary(defaults: { store })
        keyboard.pruneTrieDuplicatesIfNeeded(using: NoWords())
        XCTAssertEqual(storedDates, dates, "A repair was written")
        XCTAssertEqual(storedWords, ["maeche": 1, "grokbot": 1])
        XCTAssertFalse(keyboard.hasPrunedTrieDuplicates)
        XCTAssertEqual(saveCount, 0)
        store.unreadableKey = nil
        keyboard.learn("Kubernetes")

        XCTAssertEqual(storedWords, ["maeche": 1, "grokbot": 1, "kubernetes": 1])
        XCTAssertEqual(storedDates.filter { $0.key != "kubernetes" }, dates)
    }

    /// Control: a real first install, no list and no date, learns its first word.
    func testAFirstInstallLearnsItsFirstWord() {
        clearStore()
        let keyboard = UserDictionary()
        keyboard.learn("Kubernetes")
        XCTAssertEqual(storedWords, ["kubernetes": 1])
        XCTAssertEqual(saveCount, 1)
        XCTAssertEqual(UserDictionary().casing(of: "kubernetes"), "Kubernetes")
    }

    // MARK: - Dates, casings or probation that cannot be read while the list can

    /// The dates do not come: the keyboard keeps its own, and dates no word again.
    func testUnreadableDatesAreKeptFromTheCopy() throws {
        let dates = ["maeche": now - 1000, "grokbot": now - 500]
        AppGroup.defaults.set(dates, forKey: UserDictionary.lastUsedKey)
        let store = try XCTUnwrap(FlakyDefaults(suiteName: AppGroup.identifier))
        let keyboard = UserDictionary(defaults: { store })
        UserDictionary().learn("WisprFlow")
        // A date the repair would not write by itself.
        AppGroup.defaults.set(dates.merging(["wisprflow": now - 60]) { $1 }, forKey: UserDictionary.lastUsedKey)

        store.unreadableKey = UserDictionary.lastUsedKey
        XCTAssertEqual(posts { keyboard.reload() }, 0, "A repair was written over the app's date")
        store.unreadableKey = nil
        keyboard.recordUsage("zorgo")
        XCTAssertEqual(keyboard.learnedWordsByLastUsed["wisprflow"], now - 60, "The dates were not read again")

        UserDictionary().recordUsage("wisprflow")
        store.unreadableKey = UserDictionary.lastUsedKey
        keyboard.learn("Kubernetes")
        XCTAssertEqual(storedDates["maeche"], now - 1000)
        XCTAssertEqual(storedDates["grokbot"], now - 500)
    }

    /// The casings do not come: a new word's casing does not erase the others, and no repair
    /// writes the keyboard's casings over the app's.
    func testUnreadableCasingsAreKeptFromTheCopy() throws {
        AppGroup.defaults.set(["maeche": "Maeche", "grokbot": "GrokBot"], forKey: UserDictionary.casingKey)
        let store = try XCTUnwrap(FlakyDefaults(suiteName: AppGroup.identifier))
        let app = UserDictionary()
        let keyboard = UserDictionary(defaults: { store })
        app.recordUsage("GrokBot")

        store.unreadableKey = UserDictionary.casingKey
        keyboard.learn("WisprFlow")
        XCTAssertEqual(storedCasings, ["maeche": "Maeche", "grokbot": "GrokBot", "wisprflow": "WisprFlow"])

        app.learn("Kubernetes")
        app.forget("maeche")
        XCTAssertEqual(posts { keyboard.reload() }, 0, "A repair was written over the app's casing")
        store.unreadableKey = nil
        keyboard.learn("McCarthy")
        XCTAssertEqual(storedCasings, [
            "grokbot": "GrokBot", "wisprflow": "WisprFlow", "kubernetes": "Kubernetes", "mccarthy": "McCarthy"
        ])
    }

    /// The probation does not come: a word seen once is still learned at its second use.
    func testAnUnreadableProbationIsKeptFromTheCopy() throws {
        let store = try XCTUnwrap(FlakyDefaults(suiteName: AppGroup.identifier))
        let keyboard = UserDictionary(defaults: { store })
        keyboard.recordUsage("zorgo")
        UserDictionary().recordUsage("grokbot")

        store.unreadableKey = UserDictionary.pendingKey
        XCTAssertTrue(keyboard.recordUsage("zorgo"), "The first use was forgotten")
    }

    /// A reset writes four empty maps, so the keyboard keeps nothing of its own copy.
    func testAResetLeavesNothingOldInTheOtherProcess() {
        AppGroup.defaults.set(["maeche": "Maeche"], forKey: UserDictionary.casingKey)
        AppGroup.defaults.set(["zorgo": 1], forKey: UserDictionary.pendingKey)
        let keyboard = UserDictionary()
        UserDictionary().resetAll()
        for key in [UserDictionary.storageKey, UserDictionary.lastUsedKey, UserDictionary.casingKey, UserDictionary.pendingKey] {
            XCTAssertEqual(AppGroup.defaults.dictionary(forKey: key)?.count, 0, "\(key) is not an empty map")
        }

        XCTAssertFalse(keyboard.recordUsage("zorgo"), "The probation outlived the reset")
        keyboard.learn("Kubernetes")
        XCTAssertEqual(storedWords, ["kubernetes": 1])
        XCTAssertEqual(Set(storedDates.keys), ["kubernetes"])
        XCTAssertEqual(storedCasings, ["kubernetes": "Kubernetes"])
        XCTAssertEqual(AppGroup.defaults.dictionary(forKey: UserDictionary.pendingKey) as? [String: Int], ["zorgo": 1])
    }

    // MARK: - A list that cannot be read at the start

    /// The list cannot be read when the process starts: the first change after it can be reads
    /// it, instead of saving one word over everything. A prune waits.
    func testAnUnreadableStartReadsAgainAtTheNextChange() throws {
        let store = try XCTUnwrap(FlakyDefaults(suiteName: AppGroup.identifier))
        UserDictionary().recordUsage("grokbot")

        store.unreadableKey = UserDictionary.storageKey
        let keyboard = UserDictionary(defaults: { store })
        XCTAssertEqual(keyboard.count, 0, "Precondition: nothing could be read")
        keyboard.pruneTrieDuplicatesIfNeeded(using: NoWords())
        XCTAssertEqual(storedWords, ["maeche": 1, "grokbot": 2], "The prune saved an empty list")
        store.unreadableKey = nil
        keyboard.learn("Kubernetes")

        XCTAssertEqual(storedWords, ["maeche": 1, "grokbot": 2, "kubernetes": 1])
    }

    /// An empty list written by a reset is a list: the other process takes it.
    func testAnEmptyListLeftByAResetIsTaken() {
        let keyboard = UserDictionary()
        UserDictionary().resetAll()
        XCTAssertNotNil(AppGroup.defaults.dictionary(forKey: UserDictionary.storageKey), "Precondition: an empty list")

        keyboard.recordUsage("zorgo")
        XCTAssertEqual(keyboard.count, 0)
        keyboard.learn("Kubernetes")
        XCTAssertEqual(storedWords, ["kubernetes": 1])
    }

    /// On a new install, a word seen once raises the counter and no list exists yet. That is
    /// not an unreadable list: the next keyboard finds the probation, and learns the word.
    func testAWordSeenOnceBeforeAnyListExistsIsStillCounted() {
        clearStore()
        UserDictionary().recordUsage("zorgo")
        XCTAssertNil(AppGroup.defaults.object(forKey: UserDictionary.storageKey), "Precondition: no list yet")

        UserDictionary().recordUsage("maeche")
        XCTAssertTrue(UserDictionary().recordUsage("zorgo"), "The first use was forgotten")
        XCTAssertTrue(UserDictionary().recordUsage("maeche"))
        XCTAssertEqual(storedWords, ["zorgo": 2, "maeche": 2])
    }

    // MARK: - A save in the middle of a read

    /// The app learns « Kubernetes » while the keyboard is reading the maps: the keyboard reads
    /// them again, and does not drop the new word's date and casing as orphans.
    func testAReadOverlappingASaveIsDoneAgain() throws {
        let store = try XCTUnwrap(FlakyDefaults(suiteName: AppGroup.identifier))
        let app = UserDictionary()
        var stamps: [String: Int]?
        store.beforeReading = (UserDictionary.pendingKey, {
            app.learn("Kubernetes")
            // A date the repair would not write by itself.
            stamps = ["maeche": self.now, "grokbot": self.now, "kubernetes": self.now - 60]
            AppGroup.defaults.set(stamps, forKey: UserDictionary.lastUsedKey)
        })
        let keyboard = UserDictionary(defaults: { store })
        XCTAssertNotNil(stamps, "Precondition: the save landed during the read")

        XCTAssertEqual(AppGroup.defaults.dictionary(forKey: UserDictionary.lastUsedKey) as? [String: Int], stamps)
        XCTAssertEqual(storedCasings["kubernetes"], "Kubernetes")
        keyboard.recordUsage("grokbot")
        XCTAssertEqual(storedWords, ["maeche": 1, "grokbot": 2, "kubernetes": 1])
        XCTAssertEqual(storedCasings["kubernetes"], "Kubernetes")
    }

    /// The app's save is still under way, its counter not raised yet: nothing tells the
    /// keyboard to read again, and the new word's casing is not dropped all the same.
    func testAReadDuringASaveNotCountedYetKeepsTheCasing() throws {
        let store = try XCTUnwrap(FlakyDefaults(suiteName: AppGroup.identifier))
        store.beforeReading = (UserDictionary.pendingKey, {
            let words = ["maeche": 1, "grokbot": 1, "kubernetes": 1]
            AppGroup.defaults.set(words, forKey: UserDictionary.storageKey)
            AppGroup.defaults.set(words.mapValues { _ in self.now }, forKey: UserDictionary.lastUsedKey)
            AppGroup.defaults.set(["kubernetes": "Kubernetes"], forKey: UserDictionary.casingKey)
        })
        let keyboard = UserDictionary(defaults: { store })

        XCTAssertTrue(keyboard.isLearned("kubernetes"))
        XCTAssertEqual(storedCasings["kubernetes"], "Kubernetes")
    }

    /// The app saves during every try. The keyboard stops after three, repairs nothing, and
    /// reads again at its next change.
    func testAReadThatIsNeverWholeRepairsNothingAndIsDoneAgain() throws {
        let store = try XCTUnwrap(FlakyDefaults(suiteName: AppGroup.identifier))
        let app = UserDictionary()
        var tries = 0
        func saveAtEachTry() {
            tries += 1
            app.learn("Mot\(tries)")
            store.beforeReading = (UserDictionary.storageKey, saveAtEachTry)
        }
        store.beforeReading = (UserDictionary.storageKey, saveAtEachTry)
        let keyboard = UserDictionary(defaults: { store })
        XCTAssertEqual(tries, 3)
        XCTAssertNil(keyboard.learnedWordsByLastUsed["mot3"], "Precondition: a word with no date in memory")
        XCTAssertTrue(keyboard.isLearned("mot3"))
        XCTAssertEqual(saveCount, 3, "A repair was written")

        store.beforeReading = nil
        app.forget("mot1")
        keyboard.learn("Kubernetes")

        let words = ["maeche": 1, "grokbot": 1, "mot2": 1, "mot3": 1, "kubernetes": 1]
        XCTAssertEqual(storedWords, words)
        XCTAssertEqual(Set(keyboard.learnedWordsByLastUsed.keys), Set(words.keys))
        XCTAssertEqual(storedCasings["mot3"], "Mot3")
    }

    /// The app deletes « maeche » in the middle of the keyboard's save. One of the two changes
    /// is lost, as before (the use of « grokbot »), but the keyboard does not take the app's
    /// count for its own: its next change starts from the app's list, and the deletion holds.
    func testACountMovedDuringASaveIsReadAgain() throws {
        let store = try XCTUnwrap(FlakyDefaults(suiteName: AppGroup.identifier))
        let app = UserDictionary()
        let keyboard = UserDictionary(defaults: { store })
        store.beforeWriting = (UserDictionary.pendingKey, { app.forget("maeche") })

        keyboard.recordUsage("grokbot")
        keyboard.learn("Kubernetes")

        XCTAssertEqual(storedWords, ["grokbot": 1, "kubernetes": 1])
    }

    // MARK: - An older build

    /// An older build saves without touching the counter: `reload()` picks its words up, as
    /// it always did.
    func testAnOlderBuildsSaveIsPickedUpByReload() {
        let keyboard = UserDictionary()
        keyboard.recordUsage("grokbot")
        AppGroup.defaults.set(["grokbot": 2, "rayan": 1], forKey: UserDictionary.storageKey)
        AppGroup.defaults.set(["grokbot": now, "rayan": now], forKey: UserDictionary.lastUsedKey)

        keyboard.reload()
        keyboard.recordUsage("grokbot")

        XCTAssertEqual(storedWords, ["grokbot": 3, "rayan": 1])
    }

    // MARK: - What is saved

    /// A read saves nothing when there is nothing to repair, and a change saves its maps and
    /// the counter once.
    func testAReadSavesNothingAndAChangeSavesOnce() {
        let app = UserDictionary()
        let keyboard = UserDictionary()
        XCTAssertEqual(posts { keyboard.recordUsage("grokbot") }, 5, "Words, dates, probation, casing, counter")
        XCTAssertEqual(saveCount, 1)

        XCTAssertEqual(posts { app.reload() }, 0, "reload() saved something")
        XCTAssertEqual(posts { app.recordUsage("grokbot") }, 4, "Same casing: not saved again")
        XCTAssertEqual(posts { keyboard.recordUsage("grokbot") }, 4, "Reading the app's save first adds no save")
        XCTAssertEqual(saveCount, 3)
    }

    /// The counter goes on after a reset: started again, it would hide the reset.
    func testAResetDoesNotRestartTheCounter() {
        let app = UserDictionary()
        let keyboard = UserDictionary()
        for _ in 0..<3 { keyboard.recordUsage("grokbot") }
        app.resetAll()
        XCTAssertEqual(saveCount, 4)

        keyboard.learn("Kubernetes")
        XCTAssertEqual(storedWords, ["kubernetes": 1])
    }

    /// Same keys and same value shapes for the four maps, and one integer beside them.
    func testTheStoredFormatOnlyGainsTheCounter() {
        let keyboard = UserDictionary()
        keyboard.learn("WisprFlow")
        keyboard.recordUsage("zorgo")

        let stored = AppGroup.defaults.dictionaryRepresentation().filter { $0.key.hasPrefix("dictus.userDictionary") }
        XCTAssertEqual(Set(stored.keys), Set(Self.keys).subtracting([UserDictionary.prunedTrieDuplicatesKey]))
        XCTAssertNotNil(stored[UserDictionary.storageKey] as? [String: Int])
        XCTAssertNotNil(stored[UserDictionary.lastUsedKey] as? [String: Int])
        XCTAssertNotNil(stored[UserDictionary.pendingKey] as? [String: Int])
        XCTAssertNotNil(stored[UserDictionary.casingKey] as? [String: String])
        XCTAssertEqual(stored[UserDictionary.saveCountKey] as? Int, 2)
    }

    /// UserDefaults writes made by `body`: each one posts its notification on the spot.
    private func posts(_ body: () -> Void) -> Int {
        var count = 0
        let observer = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification, object: nil, queue: nil
        ) { _ in count += 1 }
        body()
        NotificationCenter.default.removeObserver(observer)
        return count
    }
}

/// The App Group store as a process may find it: refusing writes, reading back empty, or
/// saved by the other process at a chosen moment (once).
private final class FlakyDefaults: UserDefaults {
    var refusesWrites = false
    var readsNothing = false
    var unreadableKey: String?
    var beforeReading: (key: String, run: () -> Void)?
    var beforeWriting: (key: String, run: () -> Void)?

    override func set(_ value: Any?, forKey key: String) {
        runOnce(\.beforeWriting, key)
        if !refusesWrites { super.set(value, forKey: key) }
    }

    override func set(_ value: Int, forKey key: String) {
        runOnce(\.beforeWriting, key)
        if !refusesWrites { super.set(value, forKey: key) }
    }

    override func dictionary(forKey key: String) -> [String: Any]? {
        runOnce(\.beforeReading, key)
        return readsNothing || key == unreadableKey ? nil : super.dictionary(forKey: key)
    }

    override func integer(forKey key: String) -> Int {
        readsNothing ? 0 : super.integer(forKey: key)
    }

    /// A key path and not `inout`: the hook may set itself again.
    private func runOnce(_ hook: ReferenceWritableKeyPath<FlakyDefaults, (key: String, run: () -> Void)?>, _ key: String) {
        guard let current = self[keyPath: hook], current.key == key else { return }
        self[keyPath: hook] = nil
        current.run()
    }
}

/// A loaded base dictionary that knows no word.
private struct NoWords: FrequencyProvider {
    let isReady = true
    let frequencyScale = FrequencyScale.corpusCount
    func frequency(of word: String) -> UInt16 { 0 }
    func wordExists(_ word: String) -> Bool { false }
}
