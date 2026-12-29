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

    // MARK: - A save in the middle of a read

    /// The app saves while the keyboard is reading the maps: the keyboard's copy may be half
    /// old. It reads again at its next change, even after its own save.
    func testAReadOverlappingASaveIsDoneAgain() throws {
        let store = try XCTUnwrap(FlakyDefaults(suiteName: AppGroup.identifier))
        let app = UserDictionary()
        // `load` asks for the counter, then the words, then the probation: the save lands
        // between the last two.
        store.beforeReading = (UserDictionary.pendingKey, { app.learn("Kubernetes") })
        let keyboard = UserDictionary(defaults: { store })
        XCTAssertFalse(keyboard.isLearned("kubernetes"), "Precondition: the words were read before the save")

        keyboard.recordUsage("grokbot")

        XCTAssertEqual(storedWords, ["maeche": 1, "grokbot": 2, "kubernetes": 1])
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
    var beforeReading: (key: String, run: () -> Void)?
    var beforeWriting: (key: String, run: () -> Void)?

    override func set(_ value: Any?, forKey key: String) {
        runOnce(&beforeWriting, key)
        if !refusesWrites { super.set(value, forKey: key) }
    }

    override func set(_ value: Int, forKey key: String) {
        runOnce(&beforeWriting, key)
        if !refusesWrites { super.set(value, forKey: key) }
    }

    override func dictionary(forKey key: String) -> [String: Any]? {
        runOnce(&beforeReading, key)
        return readsNothing ? nil : super.dictionary(forKey: key)
    }

    override func integer(forKey key: String) -> Int {
        readsNothing ? 0 : super.integer(forKey: key)
    }

    private func runOnce(_ hook: inout (key: String, run: () -> Void)?, _ key: String) {
        guard let current = hook, current.key == key else { return }
        hook = nil
        current.run()
    }
}
