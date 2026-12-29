// DictusCore/Tests/DictusCoreTests/UserDictionaryTwoWritersTests.swift
// Two processes writing the learned-words store at once (#1293).
import XCTest
@testable import DictusCore

/// WHY this exists (#1293): DictusApp and the keyboard each hold the learned-words
/// dictionary in memory and write all of it to the App Group on every change. With a
/// keyboard on screen beside the app (iPad split view or Slide Over), one process's save
/// can write its stale copy over the other's change: a deleted word comes back, a word
/// just learned is lost, a reset is undone.
///
/// HOW the two processes are stood in for: two `UserDictionary` instances on the same
/// App Group defaults, `app` and `keyboard`, sharing one lock file. A Mac test host has no
/// App Group container (`AppGroup.containerURL` is nil there), so the lock file is a
/// temporary one: each instance opens it itself, and a `flock` belongs to the open file,
/// so the two instances exclude each other on it as two processes would. Both read the
/// store before either writes, as two running processes would. Every scenario runs in both
/// write orders. The expected state is the one a serialised transaction (read the latest
/// store, apply the change, commit) leaves behind, whichever side commits first.
///
/// WHAT a single process cannot show: both instances share this process's UserDefaults
/// cache, so a write by one is visible to the other's next read at once. Between two real
/// processes that read goes through cfprefsd, and nothing documents when the reader's
/// cache sees the writer's change: the digest in the lock file is what catches a read that
/// has not caught up (`UserDictionaryLockTests` forces one). These tests hold the
/// read-modify-write logic; they do not prove a cross-process read is fresh.
final class UserDictionaryTwoWritersTests: XCTestCase {

    /// Ten days old: recent enough to survive the stale discard on load, old enough that
    /// a refreshed stamp is told apart from a regressed one.
    private let oldStamp = Int(Date().timeIntervalSince1970) - 10 * 86_400

    /// The lock file both "processes" share, new for each test.
    private let lockURL = FileManager.default.temporaryDirectory
        .appendingPathComponent("dictus-1293-two-writers.lock")

    override func setUp() {
        super.setUp()
        clearStore()
        seedStore()
    }

    override func tearDown() {
        clearStore()
        super.tearDown()
    }

    /// One process's dictionary: its own instance, opening the shared lock file itself.
    private func process() -> UserDictionary {
        UserDictionary(lockURL: lockURL)
    }

    private func clearStore() {
        try? FileManager.default.removeItem(at: lockURL)
        let defaults = AppGroup.defaults
        for key in [
            UserDictionary.storageKey, UserDictionary.lastUsedKey, UserDictionary.casingKey,
            UserDictionary.pendingKey, UserDictionary.prunedTrieDuplicatesKey
        ] {
            defaults.removeObject(forKey: key)
        }
    }

    /// The store both processes find: three learned words and one in probation.
    private func seedStore() {
        let defaults = AppGroup.defaults
        defaults.set(["maeche": 1, "grokbot": 1, "rayan": 3], forKey: UserDictionary.storageKey)
        defaults.set(
            ["maeche": oldStamp, "grokbot": oldStamp, "rayan": oldStamp],
            forKey: UserDictionary.lastUsedKey
        )
        defaults.set(
            ["maeche": "maeche", "grokbot": "grokbot", "rayan": "Rayan"],
            forKey: UserDictionary.casingKey
        )
        defaults.set(["zorgo": 1], forKey: UserDictionary.pendingKey)
    }

    // MARK: - What is on disk

    private var storedWords: [String: Int] {
        AppGroup.defaults.dictionary(forKey: UserDictionary.storageKey) as? [String: Int] ?? [:]
    }

    private var storedLastUsed: [String: Int] {
        AppGroup.defaults.dictionary(forKey: UserDictionary.lastUsedKey) as? [String: Int] ?? [:]
    }

    private var storedCasings: [String: String] {
        AppGroup.defaults.dictionary(forKey: UserDictionary.casingKey) as? [String: String] ?? [:]
    }

    private var storedPending: [String: Int] {
        AppGroup.defaults.dictionary(forKey: UserDictionary.pendingKey) as? [String: Int] ?? [:]
    }

    /// `word` is in none of the four maps, and a process opening the store now does not
    /// know it.
    private func assertGone(_ word: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertNil(storedWords[word], "« \(word) » was deleted but is back in the stored words", file: file, line: line)
        XCTAssertNil(storedLastUsed[word], "« \(word) » was deleted but its last-used stamp is back", file: file, line: line)
        XCTAssertNil(storedCasings[word], "« \(word) » was deleted but its casing is back", file: file, line: line)
        XCTAssertFalse(process().isLearned(word), "A process opening the store now learns « \(word) » again", file: file, line: line)
    }

    // MARK: - 1. A deleted word stays deleted

    /// The app deletes « maeche » (`LearnedWordDeletion`: `reload()` then `forget`). The
    /// keyboard beside it still holds the copy it read before, and its next write, a use
    /// of « grokbot », lands after the delete.
    func testADeletedWordStaysGoneWhenTheOtherSideSavesAfterTheDelete() {
        let app = process()
        let keyboard = process()

        LearnedWordDeletion.forget("maeche", in: app)
        keyboard.recordUsage("grokbot")

        assertGone("maeche")
        XCTAssertEqual(storedWords["grokbot"], 2, "The keyboard's use of « grokbot » must be counted")
    }

    /// Same two writes, the other order: the keyboard's use of « grokbot » lands between
    /// the app's `reload()` and its `forget`. The deleted word stays gone, and the use is
    /// not undone by the app's save: its count and its fresh stamp stay.
    func testADeletedWordStaysGoneWhenTheOtherSideSavesBeforeTheDelete() {
        let app = process()
        let keyboard = process()

        app.reload()
        keyboard.recordUsage("grokbot")
        let keyboardStamp = keyboard.learnedWordsByLastUsed["grokbot"]
        app.forget("maeche")

        assertGone("maeche")
        XCTAssertEqual(
            storedWords["grokbot"], 2,
            "The keyboard's use of « grokbot » was undone by the app's save of its older copy"
        )
        XCTAssertEqual(
            storedLastUsed["grokbot"], keyboardStamp,
            "The last-used stamp of « grokbot » went back to the app's older copy (\(oldStamp))"
        )
    }

    // MARK: - 2. A word learned meanwhile survives, with its date and casing

    /// The keyboard learns « WisprFlow » between the app's `reload()` and its `forget`.
    func testAWordLearnedBetweenTheReloadAndTheForgetSurvivesWithItsDateAndCasing() {
        let app = process()
        let keyboard = process()

        app.reload()
        keyboard.learn("WisprFlow")
        let keyboardStamp = keyboard.learnedWordsByLastUsed["wisprflow"]
        app.forget("maeche")

        assertLearnedByTheKeyboard("wisprflow", stamp: keyboardStamp, casing: "WisprFlow")
        assertGone("maeche")
    }

    /// The other order: the keyboard learns « WisprFlow » from its stale copy after the
    /// app's delete has landed.
    func testAWordLearnedAfterTheForgetSurvivesWithItsDateAndCasing() {
        let app = process()
        let keyboard = process()

        LearnedWordDeletion.forget("maeche", in: app)
        keyboard.learn("WisprFlow")
        let keyboardStamp = keyboard.learnedWordsByLastUsed["wisprflow"]

        assertLearnedByTheKeyboard("wisprflow", stamp: keyboardStamp, casing: "WisprFlow")
        assertGone("maeche")
    }

    private func assertLearnedByTheKeyboard(
        _ word: String, stamp: Int?, casing: String,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertNotNil(stamp, "Precondition: the keyboard stamped « \(word) »", file: file, line: line)
        XCTAssertEqual(storedWords[word], 1, "« \(word) », learned by the keyboard, was lost", file: file, line: line)
        XCTAssertEqual(storedLastUsed[word], stamp, "The last-used stamp of « \(word) » was lost", file: file, line: line)
        XCTAssertEqual(storedCasings[word], casing, "The casing of « \(word) » was lost", file: file, line: line)
        XCTAssertTrue(process().isLearned(word), "A process opening the store now does not know « \(word) »", file: file, line: line)
    }

    // MARK: - 3. A reset stays a reset

    /// The app resets (`KeyboardSettingsView`: `reload()`, then `resetAll()` on confirm).
    /// The keyboard, still on its copy from before, then learns « Kubernetes ». Only that
    /// word may be in the store: nothing from before the reset.
    func testNothingOldComesBackWhenTheOtherSideSavesAfterAReset() {
        let app = process()
        let keyboard = process()

        app.reload()
        app.resetAll()
        keyboard.learn("Kubernetes")

        XCTAssertEqual(storedWords, ["kubernetes": 1], "Words from before the reset are back in the store")
        XCTAssertEqual(Set(storedLastUsed.keys), ["kubernetes"], "Stamps from before the reset are back")
        XCTAssertEqual(storedCasings, ["kubernetes": "Kubernetes"], "Casings from before the reset are back")
        XCTAssertEqual(storedPending, [:], "The probation pad from before the reset is back")
    }

    /// The other order: the keyboard learns « Kubernetes » between the app's `reload()` and
    /// its `resetAll()`, so the reset takes it too. The keyboard's next write, a use of
    /// « Rayan », comes after the reset: « rayan » is no longer learned, so that use only
    /// puts it in probation, and nothing from before the reset may come back.
    ///
    /// Without that next write this order holds today: the reset lands last and wins. The
    /// loss comes from the keyboard's copy, which the reset never reaches.
    func testNothingOldComesBackWhenTheOtherSideSavedJustBeforeAReset() {
        let app = process()
        let keyboard = process()

        app.reload()
        keyboard.learn("Kubernetes")
        app.resetAll()
        keyboard.recordUsage("Rayan")

        XCTAssertEqual(storedWords, [:], "Words from before the reset are back in the store")
        XCTAssertEqual(storedLastUsed, [:], "Stamps from before the reset are back")
        XCTAssertEqual(storedCasings, [:], "Casings from before the reset are back")
        XCTAssertEqual(storedPending, ["rayan": 1], "After a reset, typing « Rayan » once only puts it in probation")
    }
}
