// DictusCore/Tests/DictusCoreTests/UserDictionaryReloadCostTests.swift
// What a full re-read of the store before every word-boundary write would cost (#1293).
import os
import XCTest
@testable import DictusCore

/// WHY this exists (#1293): closing the two-writer gap means every write reads the latest
/// store first. `recordUsage` runs at every word boundary, sometimes on the main thread,
/// under the dictionary's `os_unfair_lock`. This measures the price of that re-read on a
/// full store (1,000 learned words, 500 in probation), next to today's write, and the
/// price of the cross-process locks a fix would take around it.
///
/// WHY it asserts nothing about time: as `UserDictionaryWriteCostTests`, timings depend on
/// the machine. It prints them. It runs on whatever runs `swift test`, a Mac, not an
/// iPhone, and in one process: a read after another process's write may cost more, since
/// this process's UserDefaults cache is then refetched from cfprefsd.
///
///     cd DictusCore && swift test --filter UserDictionaryReloadCostTests
final class UserDictionaryReloadCostTests: XCTestCase {

    private let iterations = 300
    private let lockURL = FileManager.default.temporaryDirectory
        .appendingPathComponent("dictus-1293-reload-cost.lock")

    override func setUp() {
        super.setUp()
        clearStore()
        seedFullStore()
    }

    override func tearDown() {
        clearStore()
        try? FileManager.default.removeItem(at: lockURL)
        super.tearDown()
    }

    private func clearStore() {
        let defaults = AppGroup.defaults
        for key in [
            UserDictionary.storageKey, UserDictionary.lastUsedKey, UserDictionary.casingKey,
            UserDictionary.pendingKey, UserDictionary.prunedTrieDuplicatesKey
        ] {
            defaults.removeObject(forKey: key)
        }
    }

    /// The store at both caps, every learned word with a stamp and a casing.
    private func seedFullStore() {
        let now = Int(Date().timeIntervalSince1970)
        var words: [String: Int] = [:]
        var stamps: [String: Int] = [:]
        var casings: [String: String] = [:]
        for index in 0..<UserDictionary.maxLearnedWords {
            words["perfword\(index)"] = 2 + index % 7
            stamps["perfword\(index)"] = now - index * 60
            casings["perfword\(index)"] = "Perfword\(index)"
        }
        var pending: [String: Int] = [:]
        for index in 0..<UserDictionary.maxPendingWords {
            pending["pendingword\(index)"] = 1
        }
        let defaults = AppGroup.defaults
        defaults.set(words, forKey: UserDictionary.storageKey)
        defaults.set(stamps, forKey: UserDictionary.lastUsedKey)
        defaults.set(casings, forKey: UserDictionary.casingKey)
        defaults.set(pending, forKey: UserDictionary.pendingKey)
    }

    private func measure(_ label: String, runs: Int? = nil, prepare: () -> Void = {}, _ body: () -> Void) {
        let iterations = runs ?? iterations
        var samples: [Double] = []
        samples.reserveCapacity(iterations)
        for _ in 0..<iterations {
            prepare()
            let start = DispatchTime.now().uptimeNanoseconds
            body()
            samples.append(Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000)
        }
        samples.sort()
        let median = samples[samples.count / 2]
        let p99 = samples[samples.count * 99 / 100]
        let mean = samples.reduce(0, +) / Double(samples.count)
        print(String(
            format: "MEASURE-1293 %@: median %.3f ms, mean %.3f ms, p99 %.3f ms, max %.3f ms (%d runs, Mac)",
            label, median, mean, p99, samples.last ?? 0, iterations
        ))
    }

    func testCostOfAFullReReadBeforeEveryWrite() throws {
        // No lock file: the write exactly as before #1293.
        let dictionary = UserDictionary(lockURL: nil)
        XCTAssertEqual(dictionary.count, UserDictionary.maxLearnedWords)

        // A learned word typed again: the steady-state write at every word boundary.
        measure("today: recordUsage") { dictionary.recordUsage("perfword0") }
        measure("reload() alone") { dictionary.reload() }
        measure("reload() + recordUsage") {
            dictionary.reload()
            dictionary.recordUsage("perfword0")
        }

        // flock(2) on a file, around the same read-modify-write.
        FileManager.default.createFile(atPath: lockURL.path, contents: nil)
        let descriptor = open(lockURL.path, O_RDWR)
        XCTAssertGreaterThanOrEqual(descriptor, 0)
        defer { close(descriptor) }
        measure("flock + reload() + recordUsage") {
            flock(descriptor, LOCK_EX)
            dictionary.reload()
            dictionary.recordUsage("perfword0")
            flock(descriptor, LOCK_UN)
        }
        measure("open + flock + close, alone") {
            let fd = open(lockURL.path, O_RDWR)
            flock(fd, LOCK_EX)
            flock(fd, LOCK_UN)
            close(fd)
        }

        // NSFileCoordinator, the same way: one coordinated write per word.
        let coordinator = NSFileCoordinator(filePresenter: nil)
        measure("NSFileCoordinator write, alone") {
            var error: NSError?
            coordinator.coordinate(writingItemAt: lockURL, options: [], error: &error) { _ in }
        }
        measure("NSFileCoordinator + reload() + recordUsage") {
            var error: NSError?
            coordinator.coordinate(writingItemAt: lockURL, options: [], error: &error) { _ in
                dictionary.reload()
                dictionary.recordUsage("perfword0")
            }
        }

        // The store is still full: the measure ran on the size it claims.
        XCTAssertEqual(dictionary.count, UserDictionary.maxLearnedWords)
        XCTAssertEqual(
            (AppGroup.defaults.dictionary(forKey: UserDictionary.pendingKey) ?? [:]).count,
            UserDictionary.maxPendingWords
        )
    }

    /// The write as #1293 makes it, on the same full store: a transaction under the lock
    /// file. Two cases: the common one, where nobody else committed since (the generation
    /// did not move, nothing is read back), and the one where the other process did, so
    /// the store is read again, checked against the digest, and only then written. In the
    /// second, the other process's commit runs before each timed write, outside the timing.
    func testCostOfATransactionalWrite() throws {
        let lockURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("dictus-1293-transaction-cost.lock")
        try? FileManager.default.removeItem(at: lockURL)
        defer { try? FileManager.default.removeItem(at: lockURL) }

        let keyboard = UserDictionary(lockURL: lockURL)
        let app = UserDictionary(lockURL: lockURL)
        XCTAssertEqual(keyboard.count, UserDictionary.maxLearnedWords)

        measure("#1293 recordUsage, generation unchanged") { keyboard.recordUsage("perfword0") }
        measure("#1293 recordUsage, re-read after the other commit", prepare: {
            app.recordUsage("perfword1")
        }, {
            keyboard.recordUsage("perfword0")
        })

        // The worst case: a full queue of uses and 100 learned words, on a store the other
        // process just moved. They are replayed in memory, then written once.
        // Refused background time defers a change at once, where a held lock costs 5 ms each.
        let refuse = OSAllocatedUnfairLock(initialState: false)
        keyboard.useBackgroundAssertion { _ in
            guard !refuse.withLock({ $0 }) else { return nil }
            return {}
        }
        measure("#1293 recordUsage, full queue replayed", runs: 20, prepare: {
            refuse.withLock { $0 = true }
            for _ in 0..<UserDictionary.maxDeferredUses { keyboard.recordUsage("perfword2") }
            for index in 0..<100 { keyboard.learn("perfword\(index + 10)") }
            refuse.withLock { $0 = false }
            app.recordUsage("perfword1")
        }, {
            keyboard.recordUsage("perfword3")
        })

        // Both processes' uses all reached the store.
        let stored = AppGroup.defaults.dictionary(forKey: UserDictionary.storageKey) as? [String: Int] ?? [:]
        XCTAssertEqual(stored["perfword0"], 2 + 2 * iterations)
        XCTAssertEqual(stored["perfword1"], 3 + iterations + 20)
        XCTAssertEqual(stored["perfword2"], 4 + 20 * UserDictionary.maxDeferredUses)
        XCTAssertEqual(stored.count, UserDictionary.maxLearnedWords)
        XCTAssertEqual(
            (AppGroup.defaults.dictionary(forKey: UserDictionary.pendingKey) ?? [:]).count,
            UserDictionary.maxPendingWords
        )
    }
}
