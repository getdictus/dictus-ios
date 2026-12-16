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
        let gate = StartGate()
        let done = startReaders(until: stop, gate: gate)
        openWhenEveryParticipantIsReady(gate)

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
        let gate = StartGate()
        let done = startReaders(until: stop, gate: gate)

        gate.enroll()
        DispatchQueue.global(qos: .utility).async(group: done) {
            gate.arriveAndWait()
            var index = 0
            repeat {
                UserDictionary.shared.recordUsage("Remote\(index % 40)")
                if index % 25 == 0 { UserDictionary.shared.reload() }
                index += 1
            } while !stop.isSet
        }
        openWhenEveryParticipantIsReady(gate)

        for index in 0..<writes {
            UserDictionary.shared.learn("Racer\(index % 50)")
            UserDictionary.shared.recordUsage("racer\(index % 70)")
        }
        stop.set()

        XCTAssertEqual(done.wait(timeout: .now() + 30), .success, "A reader or the second writer never finished")
        assertTheMapsAgree()
        XCTAssertTrue(UserDictionary.shared.isLearned("racer49"))
    }

    // MARK: - The prune against a concurrent writer

    /// The prune asks the trie outside the lock, so a write can land between its
    /// snapshot and its commit. Here the write lands *during* the lookups, from
    /// inside them, which makes the interleaving deterministic: "pomme" is promoted
    /// from the probation pad to the dictionary, and "kubernetes" is learned.
    ///
    /// An atomic prune would drop "pomme" (the base dictionary knows it) and keep
    /// "kubernetes" (it does not). Committing the stale snapshot did neither half
    /// right for "pomme": it was looked for in the pad, where it no longer was, and
    /// the one-shot flag was set over a learned trie duplicate no later prune
    /// could reach.
    func testAWordPromotedDuringThePruneIsJudgedOnWhatTheStoreHoldsAtCommit() {
        UserDictionary.shared.learn("zorglub")
        UserDictionary.shared.recordUsage("pomme")
        XCTAssertFalse(UserDictionary.shared.isLearned("pomme"), "Precondition: one use leaves it in the pad")

        let trie = InterleavingProvider(knownWords: ["pomme", "chat"]) {
            UserDictionary.shared.recordUsage("pomme")
            UserDictionary.shared.learn("kubernetes")
        }
        UserDictionary.shared.pruneTrieDuplicatesIfNeeded(using: trie)

        XCTAssertTrue(trie.didInterleave)
        XCTAssertFalse(UserDictionary.shared.isLearned("pomme"), "A trie word promoted mid-prune must still be pruned")
        XCTAssertTrue(UserDictionary.shared.isLearned("zorglub"))
        XCTAssertTrue(UserDictionary.shared.isLearned("kubernetes"), "A word learned mid-prune must stay")
        XCTAssertTrue(UserDictionary.shared.hasPrunedTrieDuplicates)
        assertTheMapsAgree()
    }

    /// A refused commit is not a write: it must leave the revision where it was. If
    /// it moved it, two prunes working at once would invalidate each other's fresh
    /// snapshots with commits that changed nothing, and could both run out of
    /// attempts on a store that had stopped changing.
    ///
    /// Counted exactly: one real write during the lookups ("kubernetes"), one
    /// refused commit, one commit that runs. Two revisions, not three.
    func testARefusedPruneCommitLeavesTheRevisionWhereItWas() {
        UserDictionary.shared.learn("pomme")
        let trie = InterleavingProvider(knownWords: ["pomme"]) {
            UserDictionary.shared.learn("kubernetes")
        }
        let before = UserDictionary.shared.revision

        XCTAssertEqual(UserDictionary.shared.pruneTrieDuplicatesIfNeeded(using: trie), 1)

        XCTAssertEqual(UserDictionary.shared.revision - before, 2, "The refused commit must not count as a write")
        XCTAssertFalse(UserDictionary.shared.isLearned("pomme"))
        XCTAssertTrue(UserDictionary.shared.isLearned("kubernetes"))
    }

    /// Two prunes at once, on two queues, over a store that no longer changes:
    /// one does the work and the other finds it done. Neither gives up.
    func testTwoConcurrentPrunesOverAQuietStoreBothFinish() {
        UserDictionary.shared.learn("pomme")
        UserDictionary.shared.learn("zorglub")
        let trie = MockFrequencyProvider(frequencies: ["pomme": 1])
        let results = ResultBox()
        let done = DispatchGroup()
        for _ in 0..<2 {
            DispatchQueue.global(qos: .userInitiated).async(group: done) {
                results.append(UserDictionary.shared.pruneTrieDuplicatesIfNeeded(using: trie))
            }
        }

        XCTAssertEqual(done.wait(timeout: .now() + 30), .success)
        XCTAssertEqual(results.values.sorted(), [0, 1])
        XCTAssertTrue(UserDictionary.shared.hasPrunedTrieDuplicates)
        XCTAssertFalse(UserDictionary.shared.isLearned("pomme"))
        XCTAssertTrue(UserDictionary.shared.isLearned("zorglub"))
    }

    /// A store that keeps changing under the prune must not hold it forever: it
    /// gives up without setting the flag, so a later trigger runs it again.
    func testAPruneThatNeverSeesAStableStoreIsLeftForTheNextTrigger() {
        UserDictionary.shared.learn("pomme")
        var calls = 0
        let trie = InterleavingProvider(knownWords: ["pomme"], interleavesEveryTime: true) {
            calls += 1
            UserDictionary.shared.recordUsage("zorglub\(calls)")
        }

        XCTAssertEqual(UserDictionary.shared.pruneTrieDuplicatesIfNeeded(using: trie), 0)
        XCTAssertFalse(UserDictionary.shared.hasPrunedTrieDuplicates)
        XCTAssertTrue(UserDictionary.shared.isLearned("pomme"))

        // With the store quiet again, the next trigger does the work.
        XCTAssertEqual(UserDictionary.shared.pruneTrieDuplicatesIfNeeded(using: MockFrequencyProvider(frequencies: ["pomme": 1])), 1)
        XCTAssertTrue(UserDictionary.shared.hasPrunedTrieDuplicates)
    }

    // MARK: - UserDefaults observers

    /// UserDefaults posts `didChangeNotification` synchronously on the writing thread,
    /// so while the dictionary's lock is held. An observer that needs the dictionary
    /// defers to after the callback, as the type's header asks, and gets an answer.
    func testAUserDefaultsObserverThatDefersItsReadGetsAnAnswer() {
        let answered = expectation(description: "the deferred read ran")
        answered.assertForOverFulfill = false
        let token = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification, object: nil, queue: nil
        ) { _ in
            DispatchQueue.global().async {
                _ = UserDictionary.shared.count
                answered.fulfill()
            }
        }
        defer { NotificationCenter.default.removeObserver(token) }

        UserDictionary.shared.learn("zorglub")

        wait(for: [answered], timeout: 10)
        XCTAssertTrue(UserDictionary.shared.isLearned("zorglub"))
    }

    // MARK: - Helpers

    /// Starts `readerCount` loops calling every public reader until `stop` is set.
    /// Each waits at `gate`, then makes at least one round of calls before it looks
    /// at `stop`. Returns the group they run in.
    private func startReaders(until stop: StopFlag, gate: StartGate) -> DispatchGroup {
        let done = DispatchGroup()
        for _ in 0..<readerCount {
            gate.enroll()
            DispatchQueue.global(qos: .userInitiated).async(group: done) {
                gate.arriveAndWait()
                var reads = 0
                repeat {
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
                } while !stop.isSet
            }
        }
        return done
    }

    /// Waits until every background participant is at the gate, then releases them
    /// all at once, just before the foreground writes.
    private func openWhenEveryParticipantIsReady(
        _ gate: StartGate,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertEqual(
            gate.openWhenEveryoneIsReady(timeout: .now() + 30), .success,
            "A background participant never reached the start gate",
            file: file, line: line
        )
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

/// A base dictionary that runs `interleave` from inside its first lookup (or every
/// one), as a writer on another thread could between the prune's snapshot and its
/// commit. Safe to call back into `UserDictionary` from here: the prune asks the
/// trie outside the lock.
private final class InterleavingProvider: FrequencyProvider {
    let isReady = true
    let frequencyScale = FrequencyScale.corpusCount
    private let knownWords: Set<String>
    private let interleavesEveryTime: Bool
    private let interleave: () -> Void
    private(set) var didInterleave = false

    init(knownWords: Set<String>, interleavesEveryTime: Bool = false, interleave: @escaping () -> Void) {
        self.knownWords = knownWords
        self.interleavesEveryTime = interleavesEveryTime
        self.interleave = interleave
    }

    func frequency(of word: String) -> UInt16 {
        knownWords.contains(word) ? 1 : 0
    }

    func wordExists(_ word: String) -> Bool {
        if interleavesEveryTime || !didInterleave {
            didInterleave = true
            interleave()
        }
        return knownWords.contains(word)
    }
}

/// The common start of a stress test: every background participant arrives and
/// waits, and the foreground releases them together right before its writes.
///
/// WHY (review of #1253): each participant then makes at least one round of calls
/// *after* the release, before it looks at `stop`. Nothing orders that round
/// against the foreground's writes, which is what Thread Sanitizer needs to see,
/// even for a participant scheduled late. A round made before the writes, and then
/// an exit at the loop's first check, would have raced nothing.
private final class StartGate: @unchecked Sendable {
    private let ready = DispatchGroup()
    private let open = DispatchGroup()

    init() { open.enter() }

    /// Called by the foreground once per participant, before dispatching it.
    func enroll() { ready.enter() }

    /// Called by a participant before its first round.
    func arriveAndWait() {
        ready.leave()
        open.wait()
    }

    /// Opens the gate once every enrolled participant has arrived. It opens on a
    /// timeout too, so a failing test ends instead of hanging.
    func openWhenEveryoneIsReady(timeout: DispatchTime) -> DispatchTimeoutResult {
        let result = ready.wait(timeout: timeout)
        open.leave()
        return result
    }
}

/// The prunes' results, collected from two queues. Locked for the same reason as
/// `StopFlag`.
private final class ResultBox: @unchecked Sendable {
    private let lock = NSLock()
    private var stored: [Int] = []

    var values: [Int] { lock.withLock { stored } }

    func append(_ value: Int) { lock.withLock { stored.append(value) } }
}

/// A flag the test thread sets once and the background loops poll. Locked so the
/// test itself is not the race Thread Sanitizer reports.
private final class StopFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var value = false

    var isSet: Bool { lock.withLock { value } }

    func set() { lock.withLock { value = true } }
}
