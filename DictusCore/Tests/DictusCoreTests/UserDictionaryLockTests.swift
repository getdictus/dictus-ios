// DictusCore/Tests/DictusCoreTests/UserDictionaryLockTests.swift
// The paths of the cross-process transaction that the two-writer tests do not reach (#1293).
import XCTest
@testable import DictusCore

/// WHY this exists (#1293): `UserDictionaryTwoWritersTests` holds the outcome when both
/// "processes" get the lock. These hold what happens when one does not: the lock is held
/// elsewhere, the read has not caught up with the other process's commit, the keyboard is
/// off screen, the app has no background time left. In every case the change must stay in
/// memory, reach the disk with the next commit that can make it, and lose nothing the
/// other process committed meanwhile. They also hold that the stored format did not move.
///
/// The lock file is a temporary one, as in `UserDictionaryTwoWritersTests`: a Mac test host
/// has no App Group container.
final class UserDictionaryLockTests: XCTestCase {

    private let lockURL = FileManager.default.temporaryDirectory
        .appendingPathComponent("dictus-1293-lock-tests.lock")

    override func setUp() {
        super.setUp()
        clearStore()
        AppGroup.defaults.set(["maeche": 1, "grokbot": 1], forKey: UserDictionary.storageKey)
        let now = Int(Date().timeIntervalSince1970)
        AppGroup.defaults.set(["maeche": now, "grokbot": now], forKey: UserDictionary.lastUsedKey)
    }

    override func tearDown() {
        clearStore()
        super.tearDown()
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

    private func process() -> UserDictionary {
        UserDictionary(lockURL: lockURL)
    }

    private var storedWords: [String: Int] {
        AppGroup.defaults.dictionary(forKey: UserDictionary.storageKey) as? [String: Int] ?? [:]
    }

    // MARK: - The lock is held elsewhere

    /// The other process holds the lock (here, a third opening of the file, which a `flock`
    /// excludes like another process): the keyboard learns « Kubernetes » in memory only.
    /// Once the lock is free, the app deletes « maeche ». The keyboard's next write reads
    /// that commit, replays « Kubernetes » on it, and commits both.
    func testAChangeMadeWhileTheLockIsHeldElsewhereIsReplayedOnTheOtherProcessCommit() throws {
        let app = process()
        let keyboard = process()
        let elsewhere = try XCTUnwrap(UserDictionaryLockFile(url: lockURL))

        XCTAssertTrue(elsewhere.tryLock(attempts: 1))
        keyboard.learn("Kubernetes")
        XCTAssertTrue(keyboard.isLearned("kubernetes"), "The keyboard knows the word at once, in memory")
        XCTAssertNil(storedWords["kubernetes"], "Nothing is written without the lock")
        elsewhere.unlock()

        app.forget("maeche")
        keyboard.recordUsage("grokbot")

        XCTAssertEqual(storedWords, ["grokbot": 2, "kubernetes": 1])
        XCTAssertEqual(
            AppGroup.defaults.dictionary(forKey: UserDictionary.casingKey) as? [String: String],
            ["kubernetes": "Kubernetes", "grokbot": "grokbot"],
            "The casing learned in memory reaches the disk with the word"
        )
    }

    /// `reload()` while the lock is held elsewhere reads what is there, and keeps this
    /// process's pending change on top of it.
    func testAReloadWithoutTheLockKeepsTheChangesStillWaiting() throws {
        let keyboard = process()
        let elsewhere = try XCTUnwrap(UserDictionaryLockFile(url: lockURL))

        XCTAssertTrue(elsewhere.tryLock(attempts: 1))
        keyboard.learn("Kubernetes")
        keyboard.reload()
        XCTAssertTrue(keyboard.isLearned("kubernetes"), "A reload does not drop a change still waiting for the lock")
        elsewhere.unlock()

        keyboard.reload()
        XCTAssertEqual(storedWords["kubernetes"], 1, "The first commit with the lock writes it")
    }

    // MARK: - The read has not caught up

    /// The lock file says another commit happened, but UserDefaults do not show it (its
    /// digest does not match): nothing is written from that read, which would lose the
    /// commit. The change waits in memory. Once the read matches, it is committed.
    func testAReadThatHasNotCaughtUpWithTheOtherCommitWritesNothing() throws {
        let keyboard = process()
        let file = try XCTUnwrap(UserDictionaryLockFile(url: lockURL))
        let before = file.readStamp()
        let disk = diskDigest()

        // Another commit, whose writes this process has not seen yet.
        file.writeStamp(.init(generation: before.generation + 1, digest: disk &+ 1))
        keyboard.learn("Kubernetes")
        XCTAssertNil(storedWords["kubernetes"], "A stale read must not be written over")
        XCTAssertTrue(keyboard.isLearned("kubernetes"))

        // The other commit's writes arrive.
        file.writeStamp(.init(generation: before.generation + 1, digest: disk))
        keyboard.recordUsage("grokbot")
        XCTAssertEqual(storedWords, ["maeche": 1, "grokbot": 2, "kubernetes": 1])
    }

    /// A digest that never matches is not lag but a write around the lock file. After a few
    /// refusals the read is taken as it is, so changes do not stay in memory for good.
    func testADigestThatNeverMatchesStopsBlockingAfterAFewTries() throws {
        let keyboard = process()
        let file = try XCTUnwrap(UserDictionaryLockFile(url: lockURL))
        let generation = file.readStamp().generation + 1
        file.writeStamp(.init(generation: generation, digest: 42))

        for _ in 0..<UserDictionary.staleReadLimit {
            keyboard.recordUsage("grokbot")
        }

        XCTAssertEqual(storedWords["grokbot"], 1 + UserDictionary.staleReadLimit)
    }

    // MARK: - The process must not take the lock

    /// Off screen (session closed), the keyboard takes no file lock: iOS may suspend it any
    /// moment. Its change waits for the next appearance.
    func testTheKeyboardOffScreenCommitsNothingUntilItAppearsAgain() {
        let keyboard = process()
        keyboard.beginPersistenceSession()
        keyboard.endPersistenceSession()

        keyboard.learn("Kubernetes")
        XCTAssertNil(storedWords["kubernetes"])

        keyboard.beginPersistenceSession()
        keyboard.reload()
        XCTAssertEqual(storedWords["kubernetes"], 1)
        keyboard.endPersistenceSession()
    }

    /// Leaving the screen gives the changes still waiting one more try, while the session
    /// still covers it.
    func testLeavingTheScreenCommitsWhatWasWaiting() throws {
        let keyboard = process()
        let elsewhere = try XCTUnwrap(UserDictionaryLockFile(url: lockURL))
        keyboard.beginPersistenceSession()

        XCTAssertTrue(elsewhere.tryLock(attempts: 1))
        keyboard.learn("Kubernetes")
        elsewhere.unlock()
        keyboard.endPersistenceSession()

        XCTAssertEqual(storedWords["kubernetes"], 1)
    }

    /// The app's background task covers each commit, begun before the lock and ended after.
    /// With no background time left, the change waits in memory.
    func testTheAppBackgroundTaskCoversEachCommitAndItsAbsenceDefersIt() {
        let app = process()
        let counter = AssertionCounter()
        app.useBackgroundAssertion { _ in
            guard counter.begin() else { return nil }
            return { counter.end() }
        }

        app.forget("maeche")
        XCTAssertEqual(counter.counts, .init(begun: 1, ended: 1))
        XCTAssertNil(storedWords["maeche"])

        counter.refuse = true
        app.forget("grokbot")
        XCTAssertEqual(storedWords["grokbot"], 1, "No background time: nothing is written")
        XCTAssertFalse(app.isLearned("grokbot"))

        counter.refuse = false
        app.reload()
        XCTAssertNil(storedWords["grokbot"], "The next covered commit writes it")
    }

    // MARK: - The format

    /// Same keys, same value shapes: the generation and the digest are in the lock file.
    func testTheStoredFormatIsUnchanged() {
        let keyboard = process()
        keyboard.learn("WisprFlow")
        keyboard.recordUsage("zorgo")
        keyboard.forget("maeche")

        let defaults = AppGroup.defaults
        let keys = Set(defaults.dictionaryRepresentation().keys.filter { $0.hasPrefix("dictus.userDictionary") })
        XCTAssertTrue(keys.isSubset(of: [
            UserDictionary.storageKey, UserDictionary.lastUsedKey, UserDictionary.casingKey,
            UserDictionary.pendingKey, UserDictionary.prunedTrieDuplicatesKey
        ]), "Unexpected keys: \(keys)")
        XCTAssertNotNil(defaults.dictionary(forKey: UserDictionary.storageKey) as? [String: Int])
        XCTAssertNotNil(defaults.dictionary(forKey: UserDictionary.lastUsedKey) as? [String: Int])
        XCTAssertNotNil(defaults.dictionary(forKey: UserDictionary.casingKey) as? [String: String])
        XCTAssertNotNil(defaults.dictionary(forKey: UserDictionary.pendingKey) as? [String: Int])
    }

    /// The digest ignores the order a map was built in and moves with any entry.
    func testTheDigestDependsOnTheEntriesOnly() {
        let forward = Dictionary(uniqueKeysWithValues: (0..<200).map { ("word\($0)", $0) })
        let backward = Dictionary(uniqueKeysWithValues: (0..<200).reversed().map { ("word\($0)", $0) })
        let digest = { (words: [String: Int]) in
            UserDictionaryDigest.digest(words: words, lastUsed: words, pending: [:], casings: ["a": "A"])
        }
        XCTAssertEqual(digest(forward), digest(backward))

        var changed = forward
        changed["word7"] = 8
        XCTAssertNotEqual(digest(forward), digest(changed))
        changed = forward
        changed["word200"] = 1
        XCTAssertNotEqual(digest(forward), digest(changed))
        XCTAssertNotEqual(
            UserDictionaryDigest.digest(words: ["ab": 1], lastUsed: [:], pending: [:], casings: [:]),
            UserDictionaryDigest.digest(words: [:], lastUsed: ["ab": 1], pending: [:], casings: [:]),
            "The same entry in another map is another store"
        )
    }

    // MARK: - Helpers

    /// The digest of what UserDefaults hold now, as a commit would stamp it.
    private func diskDigest() -> UInt64 {
        let defaults = AppGroup.defaults
        return UserDictionaryDigest.digest(
            words: defaults.dictionary(forKey: UserDictionary.storageKey) as? [String: Int] ?? [:],
            lastUsed: defaults.dictionary(forKey: UserDictionary.lastUsedKey) as? [String: Int] ?? [:],
            pending: defaults.dictionary(forKey: UserDictionary.pendingKey) as? [String: Int] ?? [:],
            casings: defaults.dictionary(forKey: UserDictionary.casingKey) as? [String: String] ?? [:]
        )
    }
}

/// Counts the background assertions a dictionary asks for, and can refuse them.
private final class AssertionCounter: @unchecked Sendable {
    struct Counts: Equatable {
        var begun = 0
        var ended = 0
    }

    private let lock = NSLock()
    private var state = Counts()
    private var refusing = false

    var refuse: Bool {
        get { lock.withLock { refusing } }
        set { lock.withLock { refusing = newValue } }
    }

    var counts: Counts { lock.withLock { state } }

    func begin() -> Bool {
        lock.withLock {
            guard !refusing else { return false }
            state.begun += 1
            return true
        }
    }

    func end() {
        lock.withLock { state.ended += 1 }
    }
}
