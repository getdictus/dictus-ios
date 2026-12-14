// DictusCore/Tests/DictusCoreTests/UserDictionaryConcurrencyTests.swift
// Holds the thread-safety contract of UserDictionary (#364).
import XCTest
@testable import DictusCore

/// WHY this exists (#364): the keyboard writes `UserDictionary.shared` on the main
/// thread (`learn` at the undo site, `recordUsage` at every word boundary, `reload`
/// on every appearance, the one-shot prune) and reads it from the suggestion queue
/// (`isLearned` inside `spellCheck`, `learnedWordsByLastUsed` for the completions
/// and the corrections row). Swift `Dictionary` is not safe against concurrent
/// access, so an unsynchronised read overlapping a write is undefined behaviour,
/// whose failure mode is a keyboard crash rather than a wrong suggestion.
///
/// WHY it runs readers and writers from several queues at once rather than
/// reproducing the keyboard's exact two threads: the contract is that *any*
/// caller on *any* thread is safe, because #103 (iCloud KVS) will add a writer
/// that arrives from outside the process on its own queue. A test of only today's
/// pair would pass a fix that #103 then breaks.
///
/// WHY a pass without the sanitizer proves little: an unsynchronised race usually
/// does not crash in a few hundred iterations. Run it under Thread Sanitizer, which
/// reports the race on the first overlapping access:
///
///     cd DictusCore && swift test --sanitize=thread --filter UserDictionaryConcurrencyTests
final class UserDictionaryConcurrencyTests: XCTestCase {

    /// Enough overlap for TSan to see every accessor collide with a write, small
    /// enough that a write-per-iteration test stays well under a second.
    private let writes = 300
    private let readerCount = 4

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

    /// Today's shape, the one #364 is about: every public reader, from several
    /// background queues as the suggestion queue does, while the main thread runs
    /// every writer the keyboard runs there.
    func testReadersOnOtherQueuesDoNotRaceTheMainThreadWriters() {
        let stop = StopFlag()
        let done = startReaders(until: stop)

        let trie = MockFrequencyProvider(frequencies: ["racer3": 100])
        for index in 0..<writes {
            UserDictionary.shared.learn("Racer\(index % 50)")
            UserDictionary.shared.recordUsage("racer\(index % 70)")
            if index % 60 == 0 { UserDictionary.shared.forget("racer\(index % 50)") }
            if index % 40 == 0 { UserDictionary.shared.reload() }
            if index == writes / 2 { UserDictionary.shared.pruneTrieDuplicatesIfNeeded(using: trie) }
        }
        stop.set()

        XCTAssertEqual(done.wait(timeout: .now() + 30), .success, "A reader never finished")
        assertTheMapsAgree()
        XCTAssertTrue(UserDictionary.shared.isLearned("racer49"))
    }

    /// The shape #103 (iCloud KVS) will add: a second writer on its own queue and
    /// schedule, beside the main thread's, with the readers still running. It goes
    /// through the same public API, so it must need no synchronisation of its own.
    func testASecondWriterOnItsOwnQueueDoesNotRaceTheFirst() {
        let stop = StopFlag()
        let done = startReaders(until: stop)

        DispatchQueue.global(qos: .utility).async(group: done) {
            var index = 0
            while !stop.isSet {
                UserDictionary.shared.recordUsage("Remote\(index % 40)")
                if index % 25 == 0 { UserDictionary.shared.reload() }
                index += 1
            }
        }

        for index in 0..<writes {
            UserDictionary.shared.learn("Racer\(index % 50)")
            UserDictionary.shared.recordUsage("racer\(index % 70)")
        }
        stop.set()

        XCTAssertEqual(done.wait(timeout: .now() + 30), .success, "A reader or the second writer never finished")
        assertTheMapsAgree()
        XCTAssertTrue(UserDictionary.shared.isLearned("racer49"))
    }

    // MARK: - Helpers

    /// Starts `readerCount` loops calling every public reader until `stop` is set.
    /// Returns the group they run in.
    private func startReaders(until stop: StopFlag) -> DispatchGroup {
        let done = DispatchGroup()
        for _ in 0..<readerCount {
            DispatchQueue.global(qos: .userInitiated).async(group: done) {
                var reads = 0
                while !stop.isSet {
                    let word = "racer\(reads % 50)"
                    _ = UserDictionary.shared.isLearned(word)
                    // The two snapshots the suggestion queue takes on every keystroke.
                    let byLastUsed = UserDictionary.shared.learnedWordsByLastUsed
                    let byCount = UserDictionary.shared.allLearnedWords
                    _ = UserDictionary.shared.count
                    _ = UserDictionary.shared.casing(of: word)
                    _ = UserDictionary.shared.hasPrunedTrieDuplicates
                    // A snapshot is a value: it must stay readable whatever a writer
                    // does after it was taken.
                    _ = byLastUsed.keys.count + byCount.values.reduce(0, +)
                    reads += 1
                }
            }
        }
        return done
    }

    /// The two maps describe the same words: no write is left half-visible once
    /// the writers are done.
    private func assertTheMapsAgree(file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(
            Set(UserDictionary.shared.allLearnedWords.keys),
            Set(UserDictionary.shared.learnedWordsByLastUsed.keys),
            file: file,
            line: line
        )
    }
}

/// A flag the test thread sets once and the background loops poll. Locked so the
/// test itself is not the race Thread Sanitizer reports.
private final class StopFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var value = false

    var isSet: Bool { lock.withLock { value } }

    func set() { lock.withLock { value = true } }
}
