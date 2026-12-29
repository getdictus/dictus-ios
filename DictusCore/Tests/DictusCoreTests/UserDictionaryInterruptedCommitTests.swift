// DictusCore/Tests/DictusCoreTests/UserDictionaryInterruptedCommitTests.swift
// Commits that are cut short, late, or waiting in number, across two processes (#1293).
import XCTest
@testable import DictusCore

/// WHY this exists (#1293, review of PR #1446): learned words are saved data, so a commit has
/// to survive what `UserDictionaryLockTests` leaves out: a process killed between its
/// UserDefaults writes and its stamp, a read that stays late, a long queue of changes, a
/// keyboard closed while a retry is writing. Each test here names the word or the flag that
/// was lost before.
final class UserDictionaryInterruptedCommitTests: XCTestCase {

    private let lockURL = FileManager.default.temporaryDirectory
        .appendingPathComponent("dictus-1293-interrupted-tests.lock")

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
        for key in [
            UserDictionary.storageKey, UserDictionary.lastUsedKey, UserDictionary.casingKey,
            UserDictionary.pendingKey, UserDictionary.prunedTrieDuplicatesKey
        ] {
            AppGroup.defaults.removeObject(forKey: key)
        }
    }

    private func process() -> UserDictionary { UserDictionary(lockURL: lockURL) }

    private var storedWords: [String: Int] {
        AppGroup.defaults.dictionary(forKey: UserDictionary.storageKey) as? [String: Int] ?? [:]
    }

    // MARK: - A read that stays late

    /// The app committed, and this process's UserDefaults do not show it yet. However many
    /// words are typed meanwhile, and whichever commit it is late on, nothing is written
    /// from the late copy.
    func testALateReadIsNotWrittenHoweverManyTimesItIsTried() throws {
        let keyboard = process()
        let file = try XCTUnwrap(UserDictionaryLockFile(url: lockURL))
        let before = storedWords

        for commit in 1...3 {
            XCTAssertTrue(file.writeStamp(.init(generation: UInt64(commit), digest: UInt64(commit))))
            for _ in 0..<4 { keyboard.recordUsage("grokbot") }
        }

        XCTAssertEqual(storedWords, before, "A late copy was written over the other process's commit")
        XCTAssertEqual(keyboard.allLearnedWords["grokbot"], 13, "The uses are kept in memory")
    }

    /// An older build wrote the store with no stamp (the user went back to it, then updated).
    /// The keyboard lives four seconds at a time: each new process goes on with the count the
    /// last one left, and the store is written again after `lateReadLimit` in all.
    func testAStoreWrittenWithNoStampIsTakenEvenByShortLivedKeyboards() {
        process().learn("WisprFlow")
        UserDictionary(lockURL: nil).learn("Rayan")
        let opened = Date()
        let keyboard = { (seconds: TimeInterval) in
            UserDictionary(lockURL: self.lockURL, now: { opened + seconds })
        }

        for seconds in [0, 4, 8, UserDictionary.lateReadLimit - 0.1] {
            let short = keyboard(seconds)
            XCTAssertTrue(short.isLearned("rayan"), "The words are known at once, in memory")
            short.learn("Zorgo")
            XCTAssertNil(storedWords["zorgo"], "Written \(seconds) s after the first late read")
        }

        let last = keyboard(UserDictionary.lateReadLimit)
        last.learn("Zorgo")
        let expected = ["maeche": 1, "grokbot": 1, "wisprflow": 1, "rayan": 1, "zorgo": 1]
        XCTAssertEqual(storedWords, expected)

        // Stamped again: the next process waits for nothing.
        process().learn("Kubernetes")
        XCTAssertEqual(storedWords["kubernetes"], 1)
    }

    /// The count is for one same content: another one means writes are still arriving.
    func testTheCountStartsAgainWhenTheLateContentsChange() {
        process().learn("WisprFlow")
        UserDictionary(lockURL: nil).learn("Rayan")
        let opened = Date()
        var date = opened
        let keyboard = UserDictionary(lockURL: lockURL, now: { date })

        date = opened + UserDictionary.lateReadLimit - 1
        UserDictionary(lockURL: nil).learn("Zorgo")
        keyboard.learn("Kubernetes")
        date = opened + UserDictionary.lateReadLimit + 1
        keyboard.reload()
        XCTAssertNil(storedWords["kubernetes"], "The new contents have been seen for 2 s only")

        date = opened + 2 * UserDictionary.lateReadLimit
        keyboard.reload()
        XCTAssertEqual(storedWords["kubernetes"], 1)
        XCTAssertEqual(storedWords["zorgo"], 1)
    }

    /// A word deleted while the late read is being waited out, and nothing touched after: past
    /// its 2 s of retries, the deletion is tried once more when the wait ends.
    func testADeletionMadeDuringTheWaitIsCommittedWhenItEnds() {
        process().learn("WisprFlow")
        UserDictionary(lockURL: nil).learn("Rayan")
        let start = Date()
        _ = UserDictionary(lockURL: lockURL, now: { start - UserDictionary.lateReadLimit + 1.5 })
        let app = UserDictionary(lockURL: lockURL, retryInterval: .milliseconds(5))

        app.forget("maeche")
        XCTAssertNotNil(storedWords["maeche"], "Precondition: the wait is not over")
        let written = expectation(for: NSPredicate { _, _ in self.storedWords["maeche"] == nil }, evaluatedWith: nil)
        wait(for: [written], timeout: 10)
        XCTAssertEqual(storedWords, ["grokbot": 1, "wisprflow": 1, "rayan": 1])
    }

    // MARK: - A commit cut short

    /// The app deletes « maeche » and dies after its UserDefaults writes, before its stamp.
    /// The keyboard already knew the last generation: it must read again all the same.
    func testACommitKilledBeforeItsStampIsNotOverwritten() throws {
        let app = process()
        let keyboard = process()
        app.recordUsage("grokbot")
        keyboard.reload()

        try cutShortBeforeTheStamp { app.forget("maeche") }
        XCTAssertNil(storedWords["maeche"], "Precondition: the deletion reached UserDefaults")

        keyboard.recordUsage("grokbot")
        XCTAssertEqual(storedWords, ["grokbot": 3], "The keyboard wrote the deleted word back")
    }

    /// Killed between two of its UserDefaults writes, whichever they are: the next process
    /// finds words with dates, no date or casing left alone, and every other word.
    func testACommitKilledBetweenTwoWritesLeavesAStoreThatRepairsItself() throws {
        let changes: [(name: String, word: String, run: (UserDictionary) -> Void)] = [
            ("learn", "kubernetes", { $0.learn("Kubernetes") }),
            ("forget", "wisprflow", { $0.forget("wisprflow") }),
            ("reset", "", { $0.resetAll() })
        ]
        for change in changes {
            for write in 1...4 {
                setUp()
                let app = process()
                app.learn("WisprFlow")
                let keyboard = process()
                let words = storedWords
                try cutShort(afterWrite: write) { change.run(app) }

                keyboard.recordUsage("grokbot")
                let label = "\(change.name) killed after write \(write)"
                let stored = storedWords
                let dates = AppGroup.defaults.dictionary(forKey: UserDictionary.lastUsedKey) ?? [:]
                let casings = AppGroup.defaults.dictionary(forKey: UserDictionary.casingKey) ?? [:]
                XCTAssertEqual(Set(dates.keys), Set(stored.keys), "\(label): one date per word")
                XCTAssertTrue(Set(casings.keys).isSubset(of: stored.keys), "\(label): a casing with no word")
                XCTAssertEqual(keyboard.allLearnedWords, stored, label)
                guard change.name != "reset" else { continue }
                for word in words.keys where word != change.word {
                    XCTAssertNotNil(stored[word], "\(label): lost \(word)")
                }
                XCTAssertEqual(stored[change.word] != nil, change.name == "learn", label)
            }
        }
    }

    /// `synchronize()` reports a failure: the commit is not stamped as done, and the change is
    /// neither lost nor counted twice.
    func testACommitThatCannotBeConfirmedIsReadAgainAndCountedOnce() throws {
        var works = false
        let app = UserDictionary(lockURL: lockURL, synchronize: { works && AppGroup.defaults.synchronize() })
        let file = try XCTUnwrap(UserDictionaryLockFile(url: lockURL))
        app.recordUsage("grokbot")
        XCTAssertTrue(file.readStamp().isWriting, "The mark must stay")

        works = true
        app.recordUsage("grokbot")
        XCTAssertFalse(file.readStamp().isWriting)
        XCTAssertEqual(storedWords["grokbot"], 3)
    }

    /// The lock file refuses every write (its descriptor is made read-only here): with no
    /// mark, UserDefaults is not touched. When only the final stamp is refused, the next
    /// process recovers.
    func testAStampThatCannotBeWrittenIsNotTakenForACommit() throws {
        let app = process()
        try makeDescriptorsReadOnly()
        app.learn("Kubernetes")
        XCTAssertNil(storedWords["kubernetes"], "Written with no mark left")
        XCTAssertTrue(app.isLearned("kubernetes"))

        var refuse = false
        let keyboard = UserDictionary(lockURL: lockURL, synchronize: {
            if refuse { try? self.makeDescriptorsReadOnly() }
            return AppGroup.defaults.synchronize()
        })
        refuse = true
        keyboard.learn("WisprFlow")
        XCTAssertEqual(storedWords["wisprflow"], 1)
        let next = process()
        XCTAssertFalse(try XCTUnwrap(UserDictionaryLockFile(url: lockURL)).readStamp().isWriting)
        next.recordUsage("grokbot")
        XCTAssertEqual(storedWords, ["maeche": 1, "grokbot": 2, "wisprflow": 1])
    }

    /// A lock file as the first version of this branch left it: 24 bytes, no mark.
    func testALockFileOf24BytesIsReadAsAStampWithNoMark() throws {
        let store = process()
        store.learn("WisprFlow")
        let stamped = try Data(contentsOf: lockURL)
        let handle = try FileHandle(forWritingTo: lockURL)
        try handle.truncate(atOffset: 24)
        try handle.close()

        let file = try XCTUnwrap(UserDictionaryLockFile(url: lockURL))
        let stamp = file.readStamp()
        XCTAssertEqual(stamp.generation, 1)
        XCTAssertNotNil(stamp.digest)
        XCTAssertFalse(stamp.isWriting)
        XCTAssertNil(stamp.lateRead)

        process().learn("Kubernetes")
        XCTAssertEqual(storedWords["kubernetes"], 1, "Its stamp is good: nothing to wait for")
        XCTAssertEqual(file.readStamp().generation, 2)
        XCTAssertEqual(try Data(contentsOf: lockURL).count, stamped.count)
    }

    // MARK: - A long queue of changes

    /// « Kubernetes » is learned while the lock is away, then 256 uses follow. The app
    /// commits a deletion before the keyboard can write: the learned word survives.
    func testAWordLearnedBeforeALongQueueOfUsesSurvivesTheOtherCommit() throws {
        let app = process()
        let keyboard = process()
        let elsewhere = try XCTUnwrap(UserDictionaryLockFile(url: lockURL))

        XCTAssertTrue(elsewhere.tryLock(attempts: 1))
        keyboard.learn("Kubernetes")
        for _ in 0..<256 { keyboard.recordUsage("grokbot") }
        elsewhere.unlock()
        app.forget("maeche")
        keyboard.recordUsage("grokbot")

        XCTAssertEqual(storedWords["kubernetes"], 1, "The learned word fell out of the queue")
        XCTAssertNil(storedWords["maeche"])
    }

    /// 200 changes wait. The other process commits. The next write replays them all and
    /// writes each map once.
    func testAQueueOfChangesIsWrittenOnce() throws {
        let app = process()
        let keyboard = process()
        let elsewhere = try XCTUnwrap(UserDictionaryLockFile(url: lockURL))

        XCTAssertTrue(elsewhere.tryLock(attempts: 1))
        for index in 0..<200 { keyboard.learn("Nouveau\(index)") }
        elsewhere.unlock()
        app.forget("maeche")

        let writes = Counter()
        let observer = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification, object: nil, queue: nil
        ) { _ in writes.add() }
        keyboard.recordUsage("grokbot")
        NotificationCenter.default.removeObserver(observer)

        XCTAssertEqual(storedWords.count, 201)
        XCTAssertLessThanOrEqual(writes.value, 4, "One write per map: words, dates, probation, casings")
    }

    /// A reset made without the lock clears the one-shot prune flag when it is committed,
    /// even if no other process wrote meanwhile.
    func testAResetMadeWithoutTheLockClearsThePruneFlag() throws {
        AppGroup.defaults.set(true, forKey: UserDictionary.prunedTrieDuplicatesKey)
        let app = process()
        let elsewhere = try XCTUnwrap(UserDictionaryLockFile(url: lockURL))

        XCTAssertTrue(elsewhere.tryLock(attempts: 1))
        app.resetAll()
        XCTAssertTrue(
            AppGroup.defaults.bool(forKey: UserDictionary.prunedTrieDuplicatesKey),
            "Precondition: nothing is written without the lock"
        )
        elsewhere.unlock()
        app.recordUsage("zorgo")

        XCTAssertEqual(storedWords, [:])
        XCTAssertFalse(
            AppGroup.defaults.bool(forKey: UserDictionary.prunedTrieDuplicatesKey), "The flag outlived the reset"
        )
    }

    // MARK: - The keyboard closes during a retry

    /// The last controller leaves while a retry is writing. The main thread does not wait
    /// for it, and the activity ends once the file lock is released, not before.
    func testClosingDuringARetryEndsTheActivityOnlyOnceTheFileIsReleased() throws {
        let elsewhere = try XCTUnwrap(UserDictionaryLockFile(url: lockURL))
        let activity = WatchedActivity(lockIsFree: {
            let free = elsewhere.tryLock(attempts: 1)
            if free { elsewhere.unlock() }
            return free
        })
        let keyboard = UserDictionary(
            lockURL: lockURL,
            retryInterval: .milliseconds(10),
            persistenceGuard: UserDictionaryPersistenceGuard(startActivity: activity.start)
        )
        keyboard.beginPersistenceSession(owner: self)
        XCTAssertTrue(elsewhere.tryLock(attempts: 1))
        keyboard.learn("Kubernetes")

        let pause = Pause()
        defer { pause.stop() }
        elsewhere.unlock()
        XCTAssertTrue(pause.waitUntilPaused(), "Precondition: a retry is writing, file lock held")

        let start = Date()
        keyboard.endPersistenceSession(owner: self)
        XCTAssertLessThan(Date().timeIntervalSince(start), 0.5, "The main thread waited for the retry")
        XCTAssertEqual(activity.endedWithLockFree, [], "The activity ended during the commit")

        pause.resume()
        let ended = expectation(for: NSPredicate { _, _ in !activity.endedWithLockFree.isEmpty }, evaluatedWith: nil)
        wait(for: [ended], timeout: 5)
        XCTAssertEqual(activity.endedWithLockFree, [true], "The activity must end once, with the file released")
        XCTAssertEqual(storedWords["kubernetes"], 1)
    }

    /// The keyboard is back before the retry is done with closing it: its session stays open.
    func testAKeyboardReopenedDuringTheClosingKeepsItsSession() throws {
        let elsewhere = try XCTUnwrap(UserDictionaryLockFile(url: lockURL))
        let keyboard = UserDictionary(lockURL: lockURL, retryInterval: .milliseconds(10))
        keyboard.beginPersistenceSession(owner: self)
        XCTAssertTrue(elsewhere.tryLock(attempts: 1))
        keyboard.learn("Kubernetes")
        let pause = Pause()
        defer { pause.stop() }
        elsewhere.unlock()
        XCTAssertTrue(pause.waitUntilPaused(), "Precondition: a retry is writing, file lock held")

        keyboard.endPersistenceSession(owner: self)
        keyboard.beginPersistenceSession(owner: self)
        pause.resume()

        keyboard.learn("WisprFlow")
        XCTAssertEqual(storedWords["wisprflow"], 1, "The session of the keyboard on screen was closed")
        keyboard.endPersistenceSession(owner: self)
        keyboard.learn("Zorgo")
        XCTAssertNil(storedWords["zorgo"], "Off screen, nothing is written")
    }

    // MARK: - Helpers

    /// Runs `commit`, then puts the store and the lock file back as they were right after its
    /// `write`-th UserDefaults write: what a process killed there leaves.
    private func cutShort(afterWrite write: Int, _ commit: () -> Void) throws {
        let keys = [
            UserDictionary.storageKey, UserDictionary.lastUsedKey, UserDictionary.casingKey,
            UserDictionary.pendingKey, UserDictionary.prunedTrieDuplicatesKey
        ]
        var writes = 0
        var left: [String: Any?] = [:]
        try cutShortBeforeTheStamp {
            let observer = NotificationCenter.default.addObserver(
                forName: UserDefaults.didChangeNotification, object: nil, queue: nil
            ) { _ in
                writes += 1
                if writes <= write { for key in keys { left[key] = AppGroup.defaults.object(forKey: key) } }
            }
            commit()
            NotificationCenter.default.removeObserver(observer)
        }
        for (key, value) in left {
            if let value { AppGroup.defaults.set(value, forKey: key) } else { AppGroup.defaults.removeObject(forKey: key) }
        }
    }

    /// Replaces this process's descriptors on the lock file by read-only ones.
    private func makeDescriptorsReadOnly() throws {
        let path = try XCTUnwrap(lockURL.resolvingSymlinksInPath().path)
        let readOnly = open(path, O_RDONLY)
        defer { close(readOnly) }
        var target = stat()
        fstat(readOnly, &target)
        for descriptor in 0..<Int32(256) where descriptor != readOnly {
            var info = stat()
            if fstat(descriptor, &info) == 0, info.st_ino == target.st_ino, info.st_dev == target.st_dev {
                dup2(readOnly, descriptor)
            }
        }
    }

    /// Runs `commit`, then puts the lock file back as it was at the commit's first
    /// UserDefaults write: what a process killed before its stamp leaves.
    private func cutShortBeforeTheStamp(_ commit: () -> Void) throws {
        var atFirstWrite: Data?
        let observer = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification, object: nil, queue: nil
        ) { [lockURL] _ in
            if atFirstWrite == nil { atFirstWrite = try? Data(contentsOf: lockURL) }
        }
        commit()
        NotificationCenter.default.removeObserver(observer)
        // In place: another file at this path would not be the one both processes lock.
        let handle = try FileHandle(forWritingTo: lockURL)
        try handle.truncate(atOffset: 0)
        try handle.write(contentsOf: XCTUnwrap(atFirstWrite))
        try handle.close()
    }
}

private final class Counter: @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0
    var value: Int { lock.withLock { count } }
    func add() { lock.withLock { count += 1 } }
}

/// Holds the first commit written off the main thread, from inside its first UserDefaults
/// write, until `resume()` (3 s at most).
private final class Pause: @unchecked Sendable {
    private let paused = DispatchSemaphore(value: 0)
    private let resumed = DispatchSemaphore(value: 0)
    private let lock = NSLock()
    private var used = false
    private var observer: NSObjectProtocol?

    init() {
        observer = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification, object: nil, queue: nil
        ) { [weak self] _ in
            guard let self, !Thread.isMainThread, self.lock.withLock({
                defer { self.used = true }
                return !self.used
            }) else { return }
            self.paused.signal()
            _ = self.resumed.wait(timeout: .now() + 3)
        }
    }

    func waitUntilPaused() -> Bool { paused.wait(timeout: .now() + 5) == .success }
    func resume() { resumed.signal() }
    func stop() {
        resume()
        if let observer { NotificationCenter.default.removeObserver(observer) }
    }
}

/// Stands in for `performExpiringActivity`, and notes at each end whether the file lock was
/// free.
private final class WatchedActivity: @unchecked Sendable {
    private let lock = NSLock()
    private let lockIsFree: () -> Bool
    private var ends: [Bool] = []

    init(lockIsFree: @escaping () -> Bool) { self.lockIsFree = lockIsFree }

    var endedWithLockFree: [Bool] { lock.withLock { ends } }

    @Sendable func start(
        granted: @escaping @Sendable () -> Void, expired: @escaping @Sendable () -> Void
    ) -> @Sendable () -> Void {
        granted()
        return {
            let free = self.lockIsFree()
            self.lock.withLock { self.ends.append(free) }
        }
    }
}
