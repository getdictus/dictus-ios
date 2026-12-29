// DictusCore/Sources/DictusCore/UserDictionary.swift
// Persistent user-learned words dictionary stored in App Group.
import Foundation
import os

/// Stores words the user has taught the keyboard through usage patterns.
///
/// WHAT BELONGS IN IT (#287):
/// Only words the base dictionary does not know. A learned word is immune from
/// autocorrect for as long as it is in here, and #288 will propagate this set
/// into speech recognition — so an entry that merely duplicates the trie costs
/// storage, a write per word boundary, and a wrong word in another subsystem,
/// while protecting nothing (the trie never corrects a word it knows).
///
/// HOW WORDS ARE LEARNED:
/// 1. Rejection learning: user types "helo" → autocorrected to "hello" → the
///    user taps Undo, or «helo» in the bar → `learn()` records "helo" on that single
///    occurrence. The user stated what they meant, so no repetition is asked for.
/// 2. Repetition learning: the user types a word the trie does not know and the
///    pipeline declines to correct → `recordUsage()` counts it, and the word is
///    learned on the `repetitionThreshold`-th occurrence. The caller is the one
///    that checks the trie (see `recordUsage`) — passive typing says nothing on
///    its own, so it buys the weaker evidence a second occurrence. A word typed again
///    after its correction was erased is counted here too (`noteInsistence`, #1264).
///
/// HOW WORDS ARE FORGOTTEN:
/// Three bounds, none of which needs the user to do anything (#287 decisions 6
/// and 7 — there is deliberately no per-word removal UI, so an entry that should
/// not be there has to age out on its own):
/// - the dictionary is capped at `maxLearnedWords`, and past the cap the
///   least-recently-used entries are dropped — see `shouldEvictFirst()` for why
///   recency and not usage count;
/// - an entry not used for `staleAfterDays` is discarded on load;
/// - entries the base dictionary already knows are pruned once, on the first
///   load that can ask a loaded dictionary — see `pruneTrieDuplicatesIfNeeded`.
///
/// HOW A WORD IS WRITTEN (#1090):
/// Beside each learned word, the form the user types it in (`LearnedWordCasing`), for
/// swipe typing, which has no typed letters to copy a capital from. Tap typing reads
/// none of it: its completions still copy the capital of the typed prefix (ADR 0004).
///
/// HOW THE LIFECYCLE IS REPORTED (#307):
/// Every event above — learning, eviction, reset, the load-time migration, the
/// stale discard and the duplicate prune — writes two lines: a count to
/// `PersistentLog`, which any exported log carries, and the words themselves to
/// `AutocorrectDebugLog`, which only exists in Debug builds and only writes once
/// the Developer toggle is on. See `logLearned()`.
///
/// WHY App Group UserDefaults:
/// The dictionary must be shared between DictusApp and DictusKeyboard extension.
/// UserDefaults via App Group is the simplest cross-process storage on iOS.
/// For a typical user dictionary (hundreds to low thousands of words), the
/// serialization overhead is negligible.
///
/// WHY a separate class in DictusCore:
/// Both the keyboard extension (for learning + lookup) and the main app
/// (for a future "manage learned words" UI) need access to the same data.
///
/// WHY ONE LOCK AROUND ALL OF ITS STATE (#364):
/// The keyboard writes this store on the main thread (`learn` at the undo site,
/// `recordUsage` at every word boundary, `reload` on every appearance, the one-shot
/// prune) and reads it on the suggestion queue (`isLearned` inside `spellCheck`,
/// `learnedWordsByLastUsed` for the completions and the corrections row). Swift
/// `Dictionary` is not safe against concurrent access, so an unguarded read that
/// overlaps a write is undefined behaviour, and it fails as a keyboard crash
/// (`UserDictionaryConcurrencyTests`, under Thread Sanitizer, crashed in `isLearned`
/// before this). The whole mutable state therefore lives in one value, `Store`, and
/// that value lives *inside* the lock (`store`). No field can be reached without
/// taking it, so a future accessor cannot forget to. Each read, each write and the
/// UserDefaults write that persists it run in one critical section, so what is
/// saved is always a state a critical section left behind, saved in the order the
/// writes ran.
///
/// WHY a lock, and not an `actor` or a serial queue: `isLearned` is answered
/// synchronously from inside `spellCheck`, on the main thread at space and on the
/// suggestion queue while typing. An actor would turn every call site async. A queue
/// used with `sync` gives the same exclusion at the price of a thread hop. Every
/// critical section is short. A read is one hash lookup, or a copy-on-write handle on a
/// map (O(1), no copy of the dictionary). The longest write is the serialisation into
/// UserDefaults that every word boundary already paid (`UserDictionaryWriteCostTests`).
/// `OSAllocatedUnfairLock` because it owns the value it guards, and because a thread
/// waiting on it lends its priority to the owner. A main thread blocked behind the
/// suggestion queue's read does not wait on a lower QoS.
///
/// The contract at the lock, which keeps it a single boundary:
/// 1. **The lock is not recursive.** A thread that holds it and calls into
///    `UserDictionary` again does not wait, it traps (`os_unfair_lock` aborts on a
///    recursive lock). `Store` cannot see the class, so no `Store` method can do it.
/// 2. **Nothing that can take another lock or call back runs under it**, apart
///    from UserDefaults (rule 3). What runs there is this file's logic and pure
///    helpers such as `LearnedWordCasing`. Log lines are collected while it is held
///    and written after (`Reports`). The trie is asked before it is taken
///    (`pruneTrieDuplicatesIfNeeded`). So there is no lock order to get wrong.
/// 3. **UserDefaults is the exception, and its observers inherit the lock.** The
///    store's own persistence runs under the lock so the saves keep the writes'
///    order. Every `set` posts `UserDefaults.didChangeNotification` synchronously, on
///    the writing thread, *while the lock is held* (measured: four posts for one
///    `learn`). An observer of that notification, or a KVO observer of these keys,
///    must therefore not call `UserDictionary` from inside the callback, not even
///    `count`: it would hit rule 1. One that needs the dictionary defers the work,
///    for example with `DispatchQueue.main.async`, so it runs after the write has
///    let go (`UserDictionaryConcurrencyTests` holds that shape). No observer exists
///    today. WHY not post the writes after the lock instead: two writers could then
///    save out of order, and the older state would be the one left on disk.
///
/// WHY this boundary is drawn for #103 too: iCloud key-value sync will add a third
/// writer, arriving from outside the process on a queue of its own. It is a `write`
/// like the others: merge the remote map into `Store` under the lock, persist in the
/// same critical section. Nothing here has to be redrawn for it, and the concurrency
/// test already runs a second writer on its own queue. What this lock does not cover is
/// the *other process*: that is the next section's.
///
/// WHY EVERY WRITE IS A TRANSACTION ACROSS PROCESSES (#1293):
/// DictusApp and the keyboard each hold the dictionary in memory and write all of it. With
/// both on screen (iPad split view or Slide Over, a keyboard open beside Dictus), one
/// process's save wrote its stale copy over the other's change: a deleted word came back, a
/// word just learned was lost, a reset was undone (`UserDictionaryTwoWritersTests`). So every
/// write now runs as `transact` does it:
/// 1. take the transaction lock (one commit at a time in this process), then the App Group
///    file lock (`UserDictionaryLockFile`, one commit at a time across both), never waiting
///    on the latter;
/// 2. if the other process committed since this one last read (the generation in the lock
///    file moved), read the four maps again, check them against the digest that commit left
///    (a read that does not match is late: nothing is written from it, see `verifiedRead`),
///    and replay on them the changes this process could not commit yet;
/// 3. apply the change **as an operation** on that state, not by saving a snapshot;
/// 4. mark the lock file as "writing", write each map that changed once, `synchronize()`,
///    stamp the lock file with the next generation and the digest (which clears the mark),
///    release. A process killed in between leaves the mark, and the next one reads the store
///    again whatever the generation says.
/// The common case, one process writing (every iPhone), reads nothing back: step 2 is a
/// 56-byte read. When the file lock cannot be had (the other process holds it, or this one
/// must not take it, see `UserDictionaryPersistenceGuard`), the change is applied in memory
/// and kept, and the next commit replays it: the next write's, or a retry's 100 ms later.
/// The stored format is unchanged: same keys, same value shapes. The generation and the
/// digest live in the lock file.
///
/// Lock order, fixed: transaction lock, then file lock, then the store's lock. Log lines go
/// out after all three are released. Without a container (a Mac test host or tool) there is
/// no lock file and no other process: writes go straight to `write` as before #1293.
public final class UserDictionary: @unchecked Sendable {

    /// Singleton shared instance. Uses App Group storage.
    public static let shared = UserDictionary()

    /// Key in App Group UserDefaults for the learned words dictionary.
    /// Stored as [String: Int] where key = lowercase word, value = usage count.
    ///
    /// WHY the keys are internal rather than private: the tests seed a store
    /// through this exact key to reproduce a dictionary written by an earlier
    /// build. Doing it that way exercises the real load path instead of adding
    /// a test-only entry point to the production API.
    static let storageKey = "dictus.userDictionary"

    /// Key for the repetition counter (words being "observed" before learning).
    /// Stored as [String: Int] where key = lowercase word, value = times typed.
    static let pendingKey = "dictus.userDictionary.pending"

    /// Key for the per-entry last-used timestamps.
    /// Stored as [String: Int] where key = lowercase word, value = seconds
    /// since 1970.
    ///
    /// WHY a parallel key instead of a richer value inside `storageKey`:
    /// `storageKey` has to keep its exact [String: Int] shape. #103's iCloud
    /// key-value merge strategy reads it as word → count and resolves conflicts
    /// with max(count), and an older build of the app or the extension must
    /// still decode the store it finds. Splitting recency into its own key
    /// leaves both of those working unchanged — a reader that knows nothing
    /// about recency simply ignores this key. It is also the cheapest shape to
    /// serialise, which matters because `saveToDefaults()` runs on every word
    /// boundary.
    static let lastUsedKey = "dictus.userDictionary.lastUsed"

    /// Key for the casing each learned word was typed in (#1090).
    /// Stored as [String: String] where key = lowercase word, value = the form
    /// `LearnedWordCasing` keeps ("Apple", "WisprFlow", or the word itself).
    ///
    /// WHY a parallel key, as `lastUsedKey` is: `storageKey` keeps its word → count
    /// shape for #103 and for older builds, which ignore this key. Only swipe
    /// typing reads it: a swipe has no typed letters to copy a capital from.
    static let casingKey = "dictus.userDictionary.casing"

    /// Key for the one-shot flag recording that the trie-duplicate prune has run.
    /// See `pruneTrieDuplicatesIfNeeded(using:)`.
    static let prunedTrieDuplicatesKey = "dictus.userDictionary.prunedTrieDuplicates"

    /// Number of times a word the base dictionary does not know must be typed
    /// before `recordUsage` learns it (#287 decision 3).
    ///
    /// WHY 2 and not 1: at 1 the `pendingWords` counter below could never hold
    /// anything, so passive typing — which states nothing about intent — was
    /// enough to grant a word permanent immunity from autocorrect. Two
    /// occurrences is the probation AOSP LatinIME uses for the same signal, and
    /// it is the cheapest gate that costs no new stored data.
    ///
    /// This threshold gates `recordUsage` only. Rejecting an autocorrection with a tap
    /// is a different, much stronger signal and goes through `learn()`, which is not
    /// subject to it.
    public static let repetitionThreshold = 2

    /// Maximum number of learned words. When exceeded, the least-recently-used
    /// words are dropped — see `shouldEvictFirst()`.
    /// 1000 words ≈ 30 KB in UserDefaults — negligible for memory.
    /// Generous cap for personal vocabulary (names, slang, jargon, brands).
    /// Prevents unbounded growth from accidental learning over months/years.
    public static let maxLearnedWords = 1000

    /// Maximum number of words held in probation at once.
    ///
    /// WHY a cap exists at all: raising `repetitionThreshold` above 1 is what
    /// brings `pendingWords` to life, and everything that reaches it is by
    /// definition a word the base dictionary does not know — a name, a piece of
    /// jargon, or a typo the corrector had no candidate for. Typos never come
    /// back for a second occurrence, so without a bound the pad would grow for
    /// the life of the install, and `savePendingToDefaults()` runs on every word
    /// boundary.
    ///
    /// WHY half the learned cap: a pending entry is weaker evidence than a
    /// learned one, so it deserves less room than the vocabulary it feeds.
    static let maxPendingWords = 500

    /// A learned word unused for this long is discarded on load (#287 decision 7).
    ///
    /// WHY 300 days: it is AOSP LatinIME's own constant for the same policy, and
    /// what actually ships there — its documented forgetting curve is dead code
    /// at HEAD, so a flat discard plus the recency eviction above is the whole of
    /// the mechanism worth copying. See `docs/research/287-user-dictionary-learning.md`.
    ///
    /// WHY a keyboard needs one: decision 6 leaves "Reset learned words" as the
    /// only exit, so a wrong entry the user cannot see has no other way out.
    static let staleAfterDays = 300

    /// All of the mutable state, inside the one lock that guards it (#364). See the
    /// type's header for why, and `read` and `write` for the only two ways in.
    private let store: OSAllocatedUnfairLock<Store>

    /// The App Group lock file, nil without a container (#1293).
    private let lockFile: UserDictionaryLockFile?

    /// Whether a commit may take the file lock now (#1293).
    private let persistenceGuard: UserDictionaryPersistenceGuard

    /// One cross-process commit at a time in this process (#1293). A `flock` belongs to the
    /// open file, so two threads of one process would not exclude each other on it. It also
    /// guards the five members below.
    private let transactionLock = NSLock()

    /// The generation of the lock file this process's store was last read or written at.
    /// Nil until the store has been read under the file lock with a digest that matched.
    private var lastSeenGeneration: UInt64?

    /// Changes applied in memory and not committed yet, oldest first. The next commit replays
    /// them on the store it reads, or writes them if it reads nothing.
    private var deferred: [Change] = []

    /// When the late read being watched will be accepted, nil when there is none.
    private var lateReadEnds: Date?

    /// Controllers' visits that ended while another thread held `transactionLock`: that
    /// thread closes them on its way out (`releaseTransaction`).
    private let endingVisits = OSAllocatedUnfairLock<[Int]>(initialState: [])

    /// The clock, and what sends UserDefaults' writes out. Injected by the tests.
    private let now: () -> Date
    private let synchronize: () -> Bool

    /// Whether a retry of `deferred` is queued, and how many may still follow it.
    private var retryQueued = false
    private var retriesLeft = 0

    /// How long before a change kept in memory tries the file lock again on its own, or nil
    /// to wait for the next write (the tests, which decide when that is).
    private let retryInterval: DispatchTimeInterval?

    /// WHY `.userInitiated`: a write on the main thread can wait on a retry's commit, a
    /// millisecond long, and a lower class could be kept from finishing it.
    private static let retryQueue = DispatchQueue(label: "dictus.userDictionary.retry", qos: .userInitiated)

    /// The process's store, coordinated with the other process through the App Group.
    convenience init() {
        self.init(lockURL: UserDictionaryLockFile.defaultURL, retryInterval: Self.sharedRetryInterval)
    }

    /// Internal and not private so the tests can stand two instances on the same store, one
    /// for DictusApp and one for the keyboard, sharing a lock file (#1293). A Mac test host
    /// has no App Group container, so they pass a temporary one. Nil: no coordination, as
    /// before #1293.
    init(
        lockURL: URL?,
        retryInterval: DispatchTimeInterval? = nil,
        persistenceGuard: UserDictionaryPersistenceGuard = UserDictionaryPersistenceGuard(),
        now: @escaping () -> Date = Date.init,
        synchronize: @escaping () -> Bool = { AppGroup.defaults.synchronize() }
    ) {
        self.now = now
        self.synchronize = synchronize
        self.retryInterval = retryInterval
        self.persistenceGuard = persistenceGuard
        lockFile = lockURL.flatMap(UserDictionaryLockFile.init(url:))
        store = OSAllocatedUnfairLock(initialState: Store())
        reload()
    }

    // MARK: - The synchronisation point

    /// Runs `body` with the lock held, for a read.
    private func read<T>(_ body: (Store) -> T) -> T {
        store.withLockUnchecked { body($0) }
    }

    /// Runs `body` with the lock held, for a write, then writes the log lines it
    /// collected once the lock is released. Every writer, today's and #103's, goes
    /// through here, and each one moves `Store.revision` on, so a caller that
    /// worked from a snapshot can tell whether the store changed since.
    private func write<T>(_ body: (inout Store, inout Reports) -> T) -> T {
        var reports = Reports()
        let result = store.withLockUnchecked { store in
            let result = body(&store, &reports)
            store.persist()
            store.revision &+= 1
            return result
        }
        reports.emit()
        return result
    }

    /// `write`, but only if the store is still at `revision`. Otherwise nothing
    /// runs and nothing moves, the revision included, and the answer is nil.
    ///
    /// WHY a refused write must not move the revision: it changed nothing, and
    /// moving it would invalidate every other snapshot taken since. Two prunes at
    /// once would then knock out each other's fresh snapshots with commits that did
    /// nothing, and could both run out of attempts on a store that had stopped
    /// changing.
    private func write<T>(
        ifStillAt revision: UInt64,
        _ body: (inout Store, inout Reports) -> T
    ) -> T? {
        var reports = Reports()
        let result: T? = store.withLockUnchecked { store in
            guard store.revision == revision else { return nil }
            let result = body(&store, &reports)
            store.persist()
            store.revision &+= 1
            return result
        }
        reports.emit()
        return result
    }

    // MARK: - The transaction across processes (#1293)

    /// A change applied in memory, kept until a commit writes it.
    private struct Change {
        let isUse: Bool
        /// The digest of the store a commit wrote it in without being able to confirm it. If
        /// the next read finds that store, the change landed and is not replayed.
        var writtenIn: UInt64?
        let apply: (inout Store, inout Reports) -> Void
    }

    /// Whether a change that could not be committed is kept for the next commit.
    private enum Keep {
        /// It has nothing of its own to replay (a reload).
        case never
        /// Kept until committed: a word learned on purpose, a deletion, a reset.
        case always
        /// One use of a word: the oldest are dropped past `maxDeferredUses`.
        case asUse
    }

    /// What a commit under the file lock came to.
    private enum Commit<T> {
        /// It ran and was committed. Nil when `ifStillAt` refused it.
        case committed(T?)
        /// It ran, but the write could not be confirmed: it must be kept.
        case unconfirmed(T?, writtenIn: UInt64?)
        /// It did not run: the file lock could not be had or must not be taken now, or the
        /// read is late.
        case unavailable
    }

    /// Runs `body` as a transaction across processes (see the type's header): the store is
    /// first brought up to the other process's last commit, then `body` runs, then the
    /// result is committed and stamped. When that cannot be done now, `body` runs in memory
    /// and is kept as `keep` says.
    ///
    /// - Parameter forceReload: read the store again even if the generation did not move
    ///   (`reload()`).
    @discardableResult
    private func transact<T>(
        forceReload: Bool = false,
        keep: Keep = .always,
        _ body: @escaping (inout Store, inout Reports) -> T
    ) -> T {
        guard let lockFile else {
            // No container, so no other process: the store as before #1293.
            return write { store, reports in
                if forceReload { store.load(reporting: &reports) }
                return body(&store, &reports)
            }
        }

        var reports = Reports()
        transactionLock.lock()
        let result: T
        switch commitUnderFileLock(lockFile, forceReload: forceReload, reports: &reports, body) {
        case .committed(let done?):
            result = done
        case .unconfirmed(let done?, let writtenIn):
            result = done
            self.keep(body, keep, writtenIn: writtenIn)
        case .committed(nil), .unconfirmed(nil, _), .unavailable:
            result = applyInMemory(forceReload: forceReload, reports: &reports, body)
            self.keep(body, keep)
        }
        if !deferred.isEmpty {
            retriesLeft = Self.maxRetries
            queueRetry()
        }
        releaseTransaction()
        reports.emit()
        return result
    }

    /// The prune's commit: removes the duplicates only under the file lock, and only if the
    /// store did not move since the snapshot they were found in.
    private enum PruneCommit {
        case committed(Int)
        case refused
        case lockUnavailable
    }

    private func commitPrune(
        ifStillAt revision: UInt64,
        _ duplicates: [String],
        _ pendingDuplicates: [String]
    ) -> PruneCommit {
        guard let lockFile else {
            return write(ifStillAt: revision, {
                $0.prune(duplicates, pendingDuplicates: pendingDuplicates, reporting: &$1)
            }).map(PruneCommit.committed) ?? .refused
        }
        var reports = Reports()
        transactionLock.lock()
        let outcome = commitUnderFileLock(lockFile, ifStillAt: revision, reports: &reports) {
            $0.prune(duplicates, pendingDuplicates: pendingDuplicates, reporting: &$1)
        }
        releaseTransaction()
        reports.emit()
        switch outcome {
        case .committed(let removed?): return .committed(removed)
        case .committed(nil): return .refused
        // Not kept: the next commit reads the store again, and the flag says whether it landed.
        case .unconfirmed, .unavailable: return .lockUnavailable
        }
    }

    /// Steps 1 to 4 of the type's header. Called with `transactionLock` held.
    ///
    /// - Parameter revision: run `body` only if the store is still at this revision and
    ///   nothing had to be read again, as `write(ifStillAt:)`. The result is nil otherwise.
    private func commitUnderFileLock<T>(
        _ lockFile: UserDictionaryLockFile,
        forceReload: Bool = false,
        ifStillAt revision: UInt64? = nil,
        reports: inout Reports,
        _ body: (inout Store, inout Reports) -> T
    ) -> Commit<T> {
        // The cover is taken before the lock and released after it (defers run in reverse).
        guard let endCover = persistenceGuard.begin() else { return .unavailable }
        defer { endCover() }
        guard lockFile.tryLock() else { return .unavailable }
        defer { lockFile.unlock() }

        let stamp = lockFile.readStamp()
        var fresh: VerifiedRead?
        if forceReload || stamp.isWriting || lastSeenGeneration != stamp.generation {
            guard let read = verifiedRead(against: stamp, in: lockFile, reports: &reports) else { return .unavailable }
            fresh = read
            deferred.removeAll { $0.writtenIn == read.digest }
        }

        // Everything runs in memory first: the replays and `body` are then one write.
        let replays = deferred
        let (result, unsaved) = store.withLockUnchecked { store -> (T?, Store.Contents?) in
            if let fresh {
                store.adopt(fresh.contents, reporting: &reports)
                // Their log lines went out when they ran in memory.
                var replayed = Reports()
                for replay in replays { replay.apply(&store, &replayed) }
                store.revision &+= 1
            }
            var result: T?
            if revision == nil || (fresh == nil && store.revision == revision) {
                result = body(&store, &reports)
                store.revision &+= 1
            }
            return (result, store.hasUnsaved || fresh?.needsStamp == true ? store.contents : nil)
        }
        guard let unsaved else {
            deferred.removeAll()
            lastSeenGeneration = stamp.generation
            return .committed(result)
        }

        // Unknown until the final stamp is in: whatever fails below, the next commit reads again.
        lastSeenGeneration = nil
        var marked = stamp
        marked.isWriting = true
        // No mark, no write: killed after it, this process would leave no trace of it.
        guard lockFile.writeStamp(marked) else { return .unconfirmed(result, writtenIn: nil) }
        store.withLockUnchecked { $0.persist() }
        // The writes reach cfprefsd before the other process can take the lock: `set`
        // stores "asynchronously … where it is made available to other processes", and
        // `synchronize()` "waits for any pending asynchronous updates" (NSUserDefaults.h).
        let digest = unsaved.digest
        let generation = stamp.generation &+ 1
        guard synchronize(), lockFile.writeStamp(.init(generation: generation, digest: digest)) else {
            for index in deferred.indices { deferred[index].writtenIn = digest }
            return .unconfirmed(result, writtenIn: digest)
        }
        deferred.removeAll()
        lastSeenGeneration = generation
        return .committed(result)
    }

    /// The four maps as UserDefaults gives them, once they may be written from.
    private struct VerifiedRead {
        let contents: Store.Contents
        let digest: UInt64
        /// The stamp does not describe them: the commit must write a new one.
        let needsStamp: Bool
    }

    /// Reads the four maps, and answers nil when they must not be written from yet. Called
    /// with both locks of the transaction held.
    ///
    /// They are the stamped ones in the common case. When they are not:
    /// - **the writing mark is set**: a commit was cut short, so no stamp describes the store.
    ///   What is there is taken once several reads in a row agree. `adopt` repairs it;
    /// - **no mark, at the generation this process already stands at**: it has seen that
    ///   commit, so its UserDefaults cannot be late on it. Something wrote around the lock
    ///   file. Taken at once;
    /// - **no mark otherwise**: this process's UserDefaults are late on the other's commit, and
    ///   writing from them would lose it. Nothing is written, whatever the number of tries.
    ///   Only the same contents read for `lateReadLimit` are taken: that is no longer
    ///   lateness, it is a store written with no stamp (an older build).
    private func verifiedRead(
        against stamp: UserDictionaryLockFile.Stamp,
        in lockFile: UserDictionaryLockFile,
        reports: inout Reports
    ) -> VerifiedRead? {
        lateReadEnds = nil
        var contents = Store.Contents.read()
        var digest = contents.digest
        func isStamped() -> Bool { !stamp.isWriting && (stamp.digest == nil || stamp.digest == digest) }

        let date = now()
        let milliseconds = UInt64(max(date.timeIntervalSince1970, 0) * 1_000)
        // A date ahead of the clock means the clock went back: the count starts again.
        var since = milliseconds
        if let late = stamp.lateRead, late.digest == digest, late.since <= milliseconds { since = late.since }
        let isOver = milliseconds - since >= UInt64(Self.lateReadLimit * 1_000)

        // One more read is enough while the wait goes on: this can run on the main thread.
        let rereads = since == milliseconds || isOver ? Self.lateReadRetries : 1
        var agree = true
        for _ in 0..<rereads where !isStamped() {
            _ = synchronize()
            usleep(1_000)
            contents = .read()
            let again = contents.digest
            agree = agree && again == digest
            digest = again
        }
        if isStamped() {
            // It caught up: the late read is forgotten.
            if stamp.lateRead != nil { _ = lockFile.writeStamp(.init(generation: stamp.generation, digest: stamp.digest)) }
            return VerifiedRead(contents: contents, digest: digest, needsStamp: false)
        }

        let accepted = agree && (stamp.isWriting || stamp.generation == lastSeenGeneration || isOver)
        if !accepted, !stamp.isWriting {
            if !agree { since = milliseconds }
            var watched = stamp
            watched.lateRead = .init(digest: digest, since: since)
            _ = lockFile.writeStamp(watched)
            lateReadEnds = Date(timeIntervalSince1970: Double(since) / 1_000 + Self.lateReadLimit)
        }
        reports.add {
            PersistentLog.log(.diagnosticProbe(
                component: "UserDictionaryLock",
                instanceID: "",
                action: stamp.isWriting ? "interruptedCommit" : "lateRead",
                details: "generation=\(stamp.generation) waitedMs=\(milliseconds - since) accepted=\(accepted)"
            ))
        }
        return accepted ? VerifiedRead(contents: contents, digest: digest, needsStamp: true) : nil
    }

    /// The change could not be committed: `body` runs on the store in memory only. Called
    /// with `transactionLock` held.
    private func applyInMemory<T>(
        forceReload: Bool,
        reports: inout Reports,
        _ body: (inout Store, inout Reports) -> T
    ) -> T {
        let replays = deferred
        if forceReload { lastSeenGeneration = nil }
        return store.withLockUnchecked { store -> T in
            if forceReload {
                // What UserDefaults has now, unchecked, with this process's pending changes
                // on top. The next commit reads it again under the lock.
                store.load(reporting: &reports)
                var replayed = Reports()
                for replay in replays { replay.apply(&store, &replayed) }
            }
            let result = body(&store, &reports)
            store.revision &+= 1
            return result
        }
    }

    /// Queues `body` for the next commit. Called with `transactionLock` held.
    private func keep<T>(
        _ body: @escaping (inout Store, inout Reports) -> T, _ keep: Keep, writtenIn: UInt64? = nil
    ) {
        if case .never = keep { return }
        var isUse = false
        if case .asUse = keep { isUse = true }
        deferred.append(Change(isUse: isUse, writtenIn: writtenIn) { _ = body(&$0, &$1) })
        // Only uses are bounded, the oldest first: losing one costs a count. A learned word, a
        // deletion or a reset has no second chance, and each is one gesture of the user.
        if isUse, deferred.lazy.filter(\.isUse).count > Self.maxDeferredUses,
           let oldest = deferred.firstIndex(where: \.isUse) {
            deferred.remove(at: oldest)
        }
    }

    /// Releases `transactionLock`, after closing the sessions whose end was asked for while it
    /// was held (`endPersistenceSession`). Every release goes through here.
    ///
    /// WHY it looks again after releasing: a request that lands between the last look and the
    /// release found the lock taken, and nobody else would see it.
    private func releaseTransaction() {
        var reports = Reports()
        repeat {
            let ending = endingVisits.withLock { visits in
                defer { visits = [] }
                return visits
            }
            for visit in ending {
                // The changes still waiting get one more try, while the session covers it.
                if let lockFile, !deferred.isEmpty, persistenceGuard.isLastVisit(visit) {
                    _ = commitUnderFileLock(lockFile, reports: &reports) { _, _ in }
                }
                persistenceGuard.endVisit(visit)
            }
            transactionLock.unlock()
        } while endingVisits.withLock { !$0.isEmpty } && transactionLock.try()
        reports.emit()
    }

    /// Queues the next try at committing `deferred`. Called with `transactionLock` held.
    ///
    /// WHY a change does not only wait for the next write: the app's last write can be the
    /// deletion of a word or the reset. Kept in memory until then, it would be lost with the
    /// process, and the word would be back.
    private func queueRetry() {
        guard let retryInterval, !retryQueued else { return }
        var delay = retryInterval
        if retriesLeft > 0 {
            retriesLeft -= 1
        } else if let lateReadEnds, lateReadEnds > now() {
            // Only a late read is in the way: one more try, when it will be accepted.
            delay = .milliseconds(Int(lateReadEnds.timeIntervalSince(now()) * 1_000) + 1)
        } else {
            return
        }
        retryQueued = true
        Self.retryQueue.asyncAfter(deadline: .now() + delay) { [weak self] in
            self?.retryDeferred()
        }
    }

    /// Commits `deferred` if it can be done now, or queues another try.
    private func retryDeferred() {
        guard let lockFile else { return }
        var reports = Reports()
        transactionLock.lock()
        retryQueued = false
        if !deferred.isEmpty {
            _ = commitUnderFileLock(lockFile, reports: &reports) { _, _ in }
            if !deferred.isEmpty { queueRetry() }
        }
        releaseTransaction()
        reports.emit()
    }

    /// Tries a deferred change makes on its own, `retryInterval` apart (2 s in all): far
    /// longer than any commit holds the lock. Past them it waits for the next write.
    static let maxRetries = 20

    /// The interval the app and the keyboard use.
    static let sharedRetryInterval = DispatchTimeInterval.milliseconds(100)

    /// Whether a retry is queued. Internal for the tests, as `revision` is.
    var hasRetryPending: Bool {
        transactionLock.lock()
        defer { releaseTransaction() }
        return retryQueued
    }

    /// Re-reads of contents that do not match the stamp before a commit gives up (1 ms apart).
    static let lateReadRetries = 3

    /// How long the same unstamped contents must be read, in seconds, before they are taken
    /// (see `verifiedRead`). The only place this is set.
    ///
    /// WHY 10 s: a write by another process reaches this one's UserDefaults in milliseconds
    /// once both have called `synchronize()`, so contents still the same after 10 s are not on
    /// their way. It is five times what the retries cover (2 s). And it stays short for the
    /// one case that waits it out, once: an older build wrote the store with no stamp. The
    /// words typed meanwhile are kept in memory, then written.
    static let lateReadLimit: TimeInterval = 10

    /// Uses of words kept in memory while no commit can be made (see `keep`).
    static let maxDeferredUses = 256

    // MARK: - Public API

    /// Whether a word has been learned by the user.
    public func isLearned(_ word: String) -> Bool {
        // Lowercased before the lock is taken, so the critical section is one lookup.
        let key = word.lowercased()
        return read { $0.learnedWords[key] != nil }
    }

    /// All learned words with their usage counts.
    /// Useful for a future "manage dictionary" UI in the app.
    ///
    /// A snapshot: copy-on-write makes it O(1) to take, and a later write copies
    /// the map instead of changing the snapshot under its reader.
    public var allLearnedWords: [String: Int] {
        read { $0.learnedWords }
    }

    /// All learned words with the epoch-second stamp of their last use.
    ///
    /// WHY a second accessor next to `allLearnedWords` rather than a richer
    /// value: the completion merge (#346) ranks its candidates by recency and
    /// never by usage count, so handing it the count map would mean handing it
    /// the wrong number and asking it not to use it. The two maps carry the same
    /// keys — that is the invariant `lastUsed` states and
    /// `stampEntriesMissingATimestamp()` repairs on every load.
    ///
    /// A snapshot, as `allLearnedWords` is.
    public var learnedWordsByLastUsed: [String: Int] {
        read { $0.lastUsed }
    }

    /// Number of learned words.
    public var count: Int { read { $0.learnedWords.count } }

    /// How the learned word `word` is written, as the user typed it (`LearnedWordCasing`),
    /// or nil when it is not learned or was learned before casings were kept (#1090).
    public func casing(of word: String) -> String? {
        let key = word.lowercased()
        return read { $0.casings[key] }
    }

    /// Whether the one-shot duplicate prune has already run on this install.
    ///
    /// WHY it is public: the prune needs a loaded base dictionary, which only the
    /// keyboard extension has, and only at moments it does not control. Its
    /// callers use this to know whether there is still anything to attempt — so
    /// they can stay silent once there is not, and report when there is and they
    /// cannot.
    public var hasPrunedTrieDuplicates: Bool {
        read { $0.hasPrunedTrieDuplicates }
    }

    /// The store's revision (`Store.revision`).
    ///
    /// WHY internal and not private: the tests read it to hold that a refused prune
    /// commit moves nothing, which no public reader can show. Same reason the
    /// storage keys are internal.
    var revision: UInt64 { read { $0.revision } }

    /// Learn a word on this single occurrence, bypassing the repetition counter.
    /// The word is stored lowercase. If already learned, increments usage count.
    /// Returns true when this call created the entry.
    ///
    /// WHY this bypasses `repetitionThreshold` while `recordUsage` does not
    /// (#287 decision 4): the caller is the undo of an applied autocorrection,
    /// where the user has explicitly said "no, I meant this word". That is the
    /// same trigger Apple documents for its own keyboard dictionary, and asking
    /// for a second occurrence would mean rejecting the same correction twice
    /// before the keyboard stopped making it.
    @discardableResult
    public func learn(_ word: String) -> Bool {
        let key = word.lowercased()
        guard !key.isEmpty, key.count > 1 else { return false }
        return transact { $0.learn(key, typed: word, reporting: &$1) }
    }

    /// Record that a word the base dictionary does not know was typed. If it
    /// reaches the repetition threshold, it's automatically learned. Returns true
    /// if the word was just learned (crossed the threshold this call).
    ///
    /// The caller is responsible for the trie check (#287 decision 2). It is not
    /// done here on purpose: `learn()`'s caller must NOT be subject to it — a word
    /// restored by undoing an autocorrection is absent from the trie by
    /// construction — and expressing that would mean handing `UserDictionary` a
    /// `FrequencyProvider` to make the two call sites share a rule only one of
    /// them wants.
    @discardableResult
    public func recordUsage(_ word: String) -> Bool {
        let key = word.lowercased()
        guard !key.isEmpty, key.count > 1 else { return false }
        return transact(keep: .asUse) { $0.recordUsage(key, typed: word, reporting: &$1) }
    }

    /// Remove a learned word (e.g., user removes it from dictionary management UI).
    public func forget(_ word: String) {
        let key = word.lowercased()
        transact { $0.forget(key, reporting: &$1) }
    }

    /// Remove all learned words and pending observations.
    /// Useful for a "Reset keyboard dictionary" option in settings.
    public func resetAll() {
        transact { $0.resetAll(reporting: &$1) }
        // Where the user lands on each key is learned from their typing too (#1014):
        // "Reset learned words" is its exit as well, file and running keyboards alike.
        // Outside the lock: it is another store's, with its own file.
        AdaptiveTouchStore.requestReset()
    }

    /// Reload from App Group (useful if the other process updated the dictionary).
    ///
    /// Since #1293 every write reads the other process's commits first, so a reload is no
    /// longer what keeps a write from losing them. It still refreshes what this process
    /// reads (`isLearned`, the completions) before it writes anything: the keyboard calls it
    /// at each appearance, the app before showing the dictionary. Changes this process could
    /// not commit yet are replayed on what it reads, not dropped.
    public func reload() {
        transact(forceReload: true, keep: .never) { _, _ in }
    }

    /// Opens the keyboard's commit session for the controller `owner`, at each appearance
    /// (#1293). On iOS it holds a `performExpiringActivity` so the process is not suspended
    /// while a commit holds the App Group file lock, and stops commits if iOS is about to
    /// suspend it anyway. See `UserDictionaryPersistenceGuard`.
    public func beginPersistenceSession(owner: AnyObject) {
        persistenceGuard.openSession(owner: owner) { [weak self] in
            // iOS is about to suspend the process: commits are already refused, so no new
            // one takes the file lock. Wait for the one in flight to release it.
            guard let self else { return }
            self.transactionLock.lock()
            self.releaseTransaction()
        }
    }

    /// `owner` left the screen (#1293): closes the session unless another controller is on
    /// screen. Changes still waiting for the file lock get one more try first. Changes made
    /// after this stay in memory until the next `beginPersistenceSession(owner:)`.
    ///
    /// WHY under the transaction lock: ending the activity while a commit holds the file lock
    /// would let iOS suspend, then kill, the process (0xdead10cc). WHY this never waits for
    /// it: it runs on the main thread. If a commit is under way, on the retry queue, that
    /// thread closes the session when it is done (`releaseTransaction`).
    public func endPersistenceSession(owner: AnyObject) {
        guard let visit = persistenceGuard.visit(of: owner) else { return }
        endingVisits.withLock { $0.append(visit) }
        if transactionLock.try() { releaseTransaction() }
    }

    /// Hands in the app's background assertion (#1293): DictusApp passes
    /// `UIApplication.beginBackgroundTask`, which DictusCore cannot call because the keyboard
    /// extension links it too. `assertion` returns what ends it, or nil when no background
    /// time is left, in which case the commit stays in memory for later.
    public func useBackgroundAssertion(_ assertion: @escaping @Sendable (String) -> (@Sendable () -> Void)?) {
        persistenceGuard.useAssertion(assertion)
    }

    /// Removes, once ever, every entry the base dictionary already knows
    /// (#287 decision 9). Returns how many entries were dropped.
    ///
    /// WHY this is safe: a word present in the base dictionary is never
    /// autocorrected — `TextPredictionEngine.spellCheck` returns nil at its
    /// `already-valid` branch before any candidate is generated — so the entry's
    /// immunity was protecting nothing. And a word learned by rejecting an
    /// autocorrection is absent from the dictionary by construction, since
    /// otherwise there would have been no correction to reject.
    ///
    /// WHY once and not on every load: the caller can only offer the *active*
    /// language's dictionary. Running repeatedly would delete a bilingual user's
    /// other-language entries again after each re-learning, which is a churn loop;
    /// running once bounds the exposure to a single pass, and normal learning
    /// puts back anything it took (see the PR for the full argument).
    ///
    /// WHY the trie is asked outside the lock (#364): it is code from another
    /// file, and a thousand lookups is the longest thing this type would ever hold
    /// the lock for. The words are snapshotted with the store's revision, asked
    /// about, then removed under the lock, and only if the revision has not moved:
    /// the commit is judged on the store it acts on. A write in between can bring a
    /// trie word the snapshot did not have where the commit would miss it: a pad
    /// word promoted into the dictionary, or a `reload()` of what the other process
    /// wrote. Setting the one-shot flag over it would leave it forever. A moved
    /// revision means the snapshot and the lookups are taken again, up to
    /// `pruneAttempts` times. The commit also checks the flag again, so two
    /// concurrent prunes cannot both run.
    ///
    /// - Parameter provider: the loaded base dictionary. A provider that is not
    ///   ready is not asked and the flag is not set, so the prune simply waits
    ///   for a load that can answer.
    @discardableResult
    public func pruneTrieDuplicatesIfNeeded(using provider: FrequencyProvider) -> Int {
        guard provider.isReady else { return 0 }

        for _ in 0..<Self.pruneAttempts {
            guard let snapshot = read({ store in
                store.hasPrunedTrieDuplicates
                    ? nil
                    : (
                        revision: store.revision,
                        learned: Array(store.learnedWords.keys),
                        pending: Array(store.pendingWords.keys)
                    )
            }) else { return 0 }

            let duplicates = snapshot.learned.filter { provider.knowsWord($0) }
            // The pad holds the same class of entry and is subject to the same rule,
            // so a word about to be promoted into a duplicate is dropped with them.
            let pendingDuplicates = snapshot.pending.filter { provider.knowsWord($0) }
            switch commitPrune(ifStillAt: snapshot.revision, duplicates, pendingDuplicates) {
            case .committed(let removed):
                return removed
            case .refused:
                continue
            case .lockUnavailable:
                // Not now: the flag stays unset and the next trigger tries again.
                PersistentLog.log(.diagnosticProbe(
                    component: "UserDictionaryPrune",
                    instanceID: "",
                    action: "deferred",
                    details: "reason=lockUnavailable"
                ))
                return 0
            }
        }

        // Never a stable store: the flag stays unset and the next trigger tries again
        // (`UserDictionaryPruneGate` runs it while the flag is unset). Said, so an
        // export tells "busy" from "never called".
        PersistentLog.log(.diagnosticProbe(
            component: "UserDictionaryPrune",
            instanceID: "",
            action: "deferred",
            details: "reason=storeChanging attempts=\(Self.pruneAttempts)"
        ))
        return 0
    }

    /// How many times the prune takes its snapshot again when a write lands during
    /// its lookups. Writes come at typing speed and a pass is a few hundred hash
    /// lookups, so a second pass almost always finds the store still. The bound
    /// keeps a store that never stops changing from holding the caller.
    static let pruneAttempts = 3
}

// MARK: - Reports

/// Log lines a critical section produced, written once the lock is released.
///
/// WHY deferred (#364): logging is code from other files, with its own locks and
/// queues. Running it under the dictionary's lock would make a suggestion-queue read
/// wait on it, and would add a lock order nothing here needs. The lines still go out
/// before the public call returns, so their order and timing match what they report.
private struct Reports {
    private var pending: [() -> Void] = []

    mutating func add(_ report: @escaping () -> Void) {
        pending.append(report)
    }

    func emit() {
        for report in pending { report() }
    }
}

// MARK: - Store

/// Everything `UserDictionary` holds in memory, and everything that changes it.
///
/// WHY a value type with the logic on it (#364): it is what the lock owns, so the
/// only way to reach these fields is through `UserDictionary.read` or `.write`.
/// Persistence lives here too, because a save must see the same state the
/// mutation left. A mutation only marks what it changed (`unsaved`): `persist` then writes
/// it, under the lock. So several changes replayed in a row cost one write (#1293).
private struct Store {

    /// In-memory cache of learned words. Synced to UserDefaults on mutation.
    var learnedWords: [String: Int] = [:]

    /// Last-used timestamp per learned word, in seconds since 1970.
    ///
    /// INVARIANT: every key of `learnedWords` has an entry here. The invariant
    /// is repaired on load rather than assumed — see `stampEntriesMissingATimestamp()`.
    var lastUsed: [String: Int] = [:]

    /// Temporary counter for words being observed (not yet learned).
    var pendingWords: [String: Int] = [:]

    /// The form each learned word was typed in, as `LearnedWordCasing` keeps it (#1090).
    ///
    /// INVARIANT: its keys are learned words. Every path that drops a learned word
    /// drops its casing, and the load repairs the rest.
    var casings: [String: String] = [:]

    /// What changed since it was last written (#1293). Each map is written only if it is
    /// here: typing a learned word in the form already kept leaves `casings` as it is, and is
    /// the common case on every word boundary, so it costs no write.
    struct Unsaved: OptionSet {
        let rawValue: Int
        static let words = Unsaved(rawValue: 1)
        static let dates = Unsaved(rawValue: 2)
        static let pending = Unsaved(rawValue: 4)
        static let casings = Unsaved(rawValue: 8)
    }
    var unsaved: Unsaved = []

    /// The prune flag's new value, until it is written with the maps. A reset removes it.
    private var unsavedPruneFlag: Bool?

    /// Moves on with every `UserDictionary.write` that runs, whether or not it changed
    /// anything. A conditional write that is refused (`write(ifStillAt:)`) does not
    /// move it. It is never stored: it only lets a caller that worked outside the
    /// lock from a snapshot see whether the store moved since (the prune does).
    var revision: UInt64 = 0

    /// Whether `persist` has anything to write.
    var hasUnsaved: Bool { !unsaved.isEmpty || unsavedPruneFlag != nil }

    /// Writes what changed to UserDefaults, each key once.
    ///
    /// WHY this order (#1293): a process can be killed between two of these. The next load
    /// repairs what is left: a word with no date is dated now, a date or a casing with no word
    /// is dropped (`adopt`). The words go first, so what was being saved is what survives.
    /// The flag goes last: set before the maps, it would claim a prune that never landed.
    mutating func persist() {
        let defaults = AppGroup.defaults
        if unsaved.contains(.words) { defaults.set(learnedWords, forKey: UserDictionary.storageKey) }
        if unsaved.contains(.dates) { defaults.set(lastUsed, forKey: UserDictionary.lastUsedKey) }
        if unsaved.contains(.pending) { defaults.set(pendingWords, forKey: UserDictionary.pendingKey) }
        if unsaved.contains(.casings) { defaults.set(casings, forKey: UserDictionary.casingKey) }
        if unsavedPruneFlag == true {
            defaults.set(true, forKey: UserDictionary.prunedTrieDuplicatesKey)
        } else if unsavedPruneFlag == false {
            defaults.removeObject(forKey: UserDictionary.prunedTrieDuplicatesKey)
        }
        unsaved = []
        unsavedPruneFlag = nil
    }

    /// The one-shot prune flag. It lives in UserDefaults rather than in memory, but
    /// it is read and written only under the lock, like the rest of the state, so
    /// the check and the set of a prune are one step.
    var hasPrunedTrieDuplicates: Bool {
        unsavedPruneFlag ?? AppGroup.defaults.bool(forKey: UserDictionary.prunedTrieDuplicatesKey)
    }

    // MARK: Learning

    mutating func learn(_ key: String, typed word: String, reporting reports: inout Reports) -> Bool {
        // A word already in the dictionary is a usage bump, not a learning event,
        // so only a first entry is reported below.
        let isNew = learnedWords[key] == nil
        learnedWords[key, default: 0] += 1
        let usageCount = learnedWords[key] ?? 1
        lastUsed[key] = Self.nowStamp()
        noteCasing(of: key, typed: word)
        // Remove from pending if it was being tracked
        pendingWords.removeValue(forKey: key)
        save(reporting: &reports)
        if isNew {
            reportLearned(key, usageCount: usageCount, to: &reports)
        }
        return isNew
    }

    mutating func recordUsage(_ key: String, typed word: String, reporting reports: inout Reports) -> Bool {
        // Already learned — just bump usage count
        if let learnedCount = learnedWords[key] {
            learnedWords[key] = learnedCount + 1
            lastUsed[key] = Self.nowStamp()
            noteCasing(of: key, typed: word)
            save(reporting: &reports)
            return false
        }

        // Increment pending counter, keeping the new value to decide below.
        let pendingCount = (pendingWords[key] ?? 0) + 1
        pendingWords[key] = pendingCount

        if pendingCount >= UserDictionary.repetitionThreshold {
            // Threshold reached — promote to learned
            learnedWords[key] = pendingCount
            lastUsed[key] = Self.nowStamp()
            noteCasing(of: key, typed: word)
            pendingWords.removeValue(forKey: key)
            save(reporting: &reports)
            reportLearned(key, usageCount: pendingCount, to: &reports)
            return true
        }

        boundPendingWords()
        unsaved.insert(.pending)
        return false
    }

    /// Keeps the probation pad bounded — see `maxPendingWords`.
    ///
    /// WHY it empties the pad instead of picking victims: at a threshold of 2
    /// every pending entry has been seen exactly once, so there is nothing to
    /// rank them by. The alternative would be a second timestamp map for entries
    /// that are not even vocabulary yet. Emptying costs the words in flight one
    /// extra occurrence, which is the cheapest possible failure for a memo pad.
    private mutating func boundPendingWords() {
        guard pendingWords.count > UserDictionary.maxPendingWords else { return }
        pendingWords.removeAll()
    }

    /// Keeps the form `typed` was written in for the learned word `key` (#1090).
    private mutating func noteCasing(of key: String, typed: String) {
        let merged = LearnedWordCasing.merged(kept: casings[key], typed: typed)
        guard merged != casings[key] else { return }
        casings[key] = merged
        unsaved.insert(.casings)
    }

    /// Drops the casings of words no longer learned. Called by every path that
    /// removes learned words, so `casings` cannot outgrow the dictionary.
    private mutating func dropCasings(of words: some Sequence<String>) {
        for word in words where casings.removeValue(forKey: word) != nil {
            unsaved.insert(.casings)
        }
    }

    // MARK: Forgetting

    mutating func forget(_ key: String, reporting reports: inout Reports) {
        learnedWords.removeValue(forKey: key)
        lastUsed.removeValue(forKey: key)
        pendingWords.removeValue(forKey: key)
        dropCasings(of: [key])
        save(reporting: &reports)
    }

    mutating func resetAll(reporting reports: inout Reports) {
        let clearedCount = learnedWords.count
        // Snapshotting the words costs an allocation the size of the dictionary,
        // so it happens in Debug builds only — the count above is what every
        // build reports.
        #if DEBUG
        let clearedWords = Array(learnedWords.keys)
        #endif

        learnedWords.removeAll()
        lastUsed.removeAll()
        pendingWords.removeAll()
        casings.removeAll()
        unsaved.insert(.casings)
        save(reporting: &reports)
        // The prune flag describes the stored dictionary — "this one has been
        // cleaned" — so destroying that dictionary leaves it describing nothing,
        // and it is re-armed with everything else (#287). Re-arming costs the
        // user nothing: every entry learned after a reset is absent from the base
        // dictionary by construction, at both call sites, so the prune that
        // follows has nothing it could take. What it buys is that the migration
        // stays observable — without this, a device that has pruned once can
        // never show that the mechanism still works, and "already done" and
        // "broken" read identically in an export forever after.
        unsavedPruneFlag = false

        reports.add {
            PersistentLog.log(.userDictionaryReset(clearedCount: clearedCount))
            #if DEBUG
            AutocorrectDebugLog.userDictionaryReset(words: clearedWords)
            #endif
        }
    }

    /// The prune's write half: `duplicates` and `pendingDuplicates` were found by
    /// asking the base dictionary outside the lock (see
    /// `UserDictionary.pruneTrieDuplicatesIfNeeded`). Returns how many learned
    /// entries were dropped, and 0 without touching anything when another prune
    /// got here first.
    mutating func prune(
        _ duplicates: [String],
        pendingDuplicates: [String],
        reporting reports: inout Reports
    ) -> Int {
        guard !hasPrunedTrieDuplicates else { return 0 }

        // Only the words still here count: one could have been forgotten since the
        // snapshot was taken.
        var removed: [String] = []
        for word in duplicates where learnedWords.removeValue(forKey: word) != nil {
            lastUsed.removeValue(forKey: word)
            removed.append(word)
        }
        dropCasings(of: removed)
        for word in pendingDuplicates {
            pendingWords.removeValue(forKey: word)
        }

        unsavedPruneFlag = true
        unsaved.formUnion([.words, .dates, .pending])

        let learnedCount = learnedWords.count
        reports.add {
            PersistentLog.log(.userDictionaryPruned(removed: removed.count, learnedCount: learnedCount))
            #if DEBUG
            AutocorrectDebugLog.userDictionaryPruned(words: removed)
            #endif
        }
        return removed.count
    }

    // MARK: Reporting

    /// Report a word entering the dictionary (#307).
    ///
    /// WHY two loggers and not one: `LogEvent` is privacy-safe by construction and
    /// ships in every build, so it carries the counts — which is what an exported
    /// log needs to answer "how big did this dictionary get, and did it evict".
    /// The word itself is user content and goes only to `AutocorrectDebugLog`,
    /// which does not exist in a Release binary and is a no-op until the Developer
    /// toggle is on. Every reporting site in this file follows that split.
    ///
    /// Called after `save()` so `learnedWords.count` is the size the dictionary
    /// settled at, eviction included.
    private func reportLearned(_ key: String, usageCount: Int, to reports: inout Reports) {
        let learnedCount = learnedWords.count
        reports.add {
            PersistentLog.log(.userDictionaryWordLearned(learnedCount: learnedCount))
            #if DEBUG
            AutocorrectDebugLog.userDictionaryLearned(word: key, usageCount: usageCount, learnedCount: learnedCount)
            #endif
        }
    }

    // MARK: Persistence

    /// Current time as stored in `lastUsed`. Second resolution: the eviction
    /// order only needs to tell days apart, and same-second ties have a defined
    /// tiebreak anyway.
    private static func nowStamp() -> Int {
        Int(Date().timeIntervalSince1970)
    }

    /// The four stored maps, as one value (#1293): what a commit reads, checks against the
    /// lock file's digest, then adopts.
    struct Contents {
        var learnedWords: [String: Int]
        var pendingWords: [String: Int]
        var lastUsed: [String: Int]
        var casings: [String: String]

        /// What UserDefaults holds now. No repair: that is `adopt`'s.
        static func read() -> Contents {
            let defaults = AppGroup.defaults
            return Contents(
                learnedWords: defaults.dictionary(forKey: UserDictionary.storageKey) as? [String: Int] ?? [:],
                pendingWords: defaults.dictionary(forKey: UserDictionary.pendingKey) as? [String: Int] ?? [:],
                lastUsed: defaults.dictionary(forKey: UserDictionary.lastUsedKey) as? [String: Int] ?? [:],
                casings: defaults.dictionary(forKey: UserDictionary.casingKey) as? [String: String] ?? [:]
            )
        }

        /// `UserDictionaryDigest` of the four maps, as the lock file carries it.
        var digest: UInt64 {
            UserDictionaryDigest.digest(words: learnedWords, lastUsed: lastUsed, pending: pendingWords, casings: casings)
        }
    }

    /// The four maps as they are in memory. A copy-on-write handle on each: O(1).
    var contents: Contents {
        Contents(learnedWords: learnedWords, pendingWords: pendingWords, lastUsed: lastUsed, casings: casings)
    }

    mutating func load(reporting reports: inout Reports) {
        adopt(.read(), reporting: &reports)
    }

    /// Takes `contents` as the store, then repairs it as every load does.
    mutating func adopt(_ contents: Contents, reporting reports: inout Reports) {
        learnedWords = contents.learnedWords
        pendingWords = contents.pendingWords
        lastUsed = contents.lastUsed
        casings = contents.casings
        unsaved = []
        unsavedPruneFlag = nil
        stampEntriesMissingATimestamp(reporting: &reports)
        discardStaleEntries(reporting: &reports)
        dropCasingsOfWordsNoLongerLearned()
    }

    /// Repairs `casings`' invariant on load: an older build of the other process
    /// may have dropped a word without knowing about its casing. Writes only when
    /// something was dropped.
    private mutating func dropCasingsOfWordsNoLongerLearned() {
        dropCasings(of: casings.keys.filter { learnedWords[$0] == nil })
    }

    /// Drops entries unused for `staleAfterDays` (#287 decision 7).
    ///
    /// WHY it runs after `stampEntriesMissingATimestamp()` and not before: that
    /// migration stamps a legacy entry with **the moment the gap was noticed**,
    /// not with a maximally old value, so a dictionary written before recency
    /// existed arrives here fully stamped as of now and nothing in it is old
    /// enough to discard. Running this first would delete the entire cohort on
    /// the first launch after the update.
    ///
    /// WHY on every load rather than once: this is a standing policy, not a
    /// version step. It is also the only thing that ever removes a wrong entry
    /// below the cap, since #287 decision 6 deliberately ships no per-word
    /// removal UI.
    private mutating func discardStaleEntries(reporting reports: inout Reports) {
        let cutoff = Self.nowStamp() - UserDictionary.staleAfterDays * 86_400
        // `<=` and not `<`: an entry stamped exactly at the cutoff has had the
        // full period elapse, so it goes. `?? 0` cannot fire — every learned word
        // carries a stamp by the time this runs. Treating an unstamped entry as
        // maximally old is the safe reading if that ever breaks: it discards an
        // entry rather than keeping one forever with no way to remove it.
        let stale = learnedWords.keys.filter { (lastUsed[$0] ?? 0) <= cutoff }
        guard !stale.isEmpty else { return }

        for word in stale {
            learnedWords.removeValue(forKey: word)
            lastUsed.removeValue(forKey: word)
        }
        // Their casings go with them in `dropCasingsOfWordsNoLongerLearned`, which
        // the load runs next.
        unsaved.formUnion([.words, .dates])

        let learnedCount = learnedWords.count
        reports.add {
            PersistentLog.log(.userDictionaryStaleDiscarded(
                removed: stale.count,
                learnedCount: learnedCount,
                days: UserDictionary.staleAfterDays
            ))
            #if DEBUG
            AutocorrectDebugLog.userDictionaryStaleDiscarded(words: stale)
            #endif
        }
    }

    /// MIGRATION RULE for entries written before recency existed: a learned word
    /// found without a timestamp is stamped with the moment the gap was noticed,
    /// and that stamp is persisted. In other words, **the update itself counts as
    /// their last use.**
    ///
    /// WHY not "maximally old", the obvious alternative: it would put the user's
    /// entire existing dictionary at the front of the eviction queue, so the
    /// first overflow after shipping this change would delete their personal
    /// vocabulary wholesale — the exact damage this change exists to stop.
    ///
    /// WHY the migrated cohort is still safe when it eventually gets cut: every
    /// legacy entry shares one timestamp, so they are all ties, and ties break by
    /// descending usage count (see `shouldEvictFirst()`). The first legacy entries
    /// to go are therefore the most-typed ones — ordinary words the trie already
    /// knows — and the low-count names and jargon are the last of the cohort to
    /// go. Anything the user types after the update gets a fresh stamp and leaves
    /// the cohort entirely.
    ///
    /// WHY the stamp is persisted rather than recomputed on each load: a stamp
    /// recomputed as "now" every time would keep legacy entries permanently
    /// fresh, so they would never age out and newer words would be evicted
    /// instead — the policy inverted.
    ///
    /// WHY this runs on every load and not behind a one-shot migration flag: it
    /// is an invariant repair, not a version step. It also covers an entry
    /// written by an older build of the other process, which knows nothing about
    /// `lastUsedKey`.
    private mutating func stampEntriesMissingATimestamp(reporting reports: inout Reports) {
        let before = lastUsed
        let stamp = Self.nowStamp()
        // Collecting the stamped words costs nothing in the steady state, which is
        // the only case that runs often: past the first load there is nothing left
        // to stamp and this array stays empty.
        var stampedWords: [String] = []
        for word in learnedWords.keys where lastUsed[word] == nil {
            lastUsed[word] = stamp
            stampedWords.append(word)
        }
        // Drop stamps whose word is no longer learned, so this map cannot
        // outgrow the dictionary it describes.
        let sizeBeforePrune = lastUsed.count
        lastUsed = lastUsed.filter { learnedWords[$0.key] != nil }
        let droppedStamps = sizeBeforePrune - lastUsed.count

        // This guard is also what keeps the migration off the log on an ordinary
        // load: `reload()` runs on every keyboard appearance, and a store that is
        // already fully stamped changes nothing and reports nothing.
        guard lastUsed != before else { return }
        unsaved.insert(.dates)

        let learnedCount = learnedWords.count
        reports.add {
            PersistentLog.log(.userDictionaryMigrated(
                stamped: stampedWords.count,
                droppedStamps: droppedStamps,
                learnedCount: learnedCount
            ))
            #if DEBUG
            AutocorrectDebugLog.userDictionaryMigrated(words: stampedWords)
            #endif
        }
    }

    /// One entry as the eviction order sees it. Materialised once per eviction so
    /// the comparison below reads plain fields instead of hashing a string into
    /// two dictionaries every time it runs.
    private struct EvictionEntry {
        let word: String
        let count: Int
        let used: Int
    }

    /// Whether `lhs` should be evicted before `rhs`.
    ///
    /// WHY recency first, not usage count: the dictionary exists to hold words
    /// the base lexicon does not know — a colleague's name, a project name, a
    /// technical term. Those are typed a handful of times and sit at a count of
    /// 2 or 3, while every correctly-spelled word the user types is also learned
    /// and climbs into the hundreds. Evicting by lowest count therefore deleted
    /// exactly the vocabulary the feature protects and kept the words that never
    /// needed protecting (#304). Recency is what AOSP LatinIME protects too
    /// (`EntryInfoToTurncate::Comparator`).
    ///
    /// WHY the count tiebreak runs DESCENDING, the opposite of AOSP's: a learned
    /// word's only effect here is that autocorrect leaves it alone
    /// (`TextPredictionEngine.spellCheck`, the single read site of `isLearned`).
    /// A word with a high count is almost certainly an ordinary word the trie
    /// already knows, so dropping it changes nothing the user can observe — the
    /// trie still spells it and autocorrect still leaves it alone. Dropping a
    /// name typed twice is what the user notices. Between two entries of equal
    /// recency, the most-typed one is the cheapest to lose.
    ///
    /// The final comparison on the word itself only makes the order total, so
    /// the same dictionary always evicts the same entry.
    private static func shouldEvictFirst(_ lhs: EvictionEntry, _ rhs: EvictionEntry) -> Bool {
        if lhs.used != rhs.used { return lhs.used < rhs.used }
        if lhs.count != rhs.count { return lhs.count > rhs.count }
        return lhs.word < rhs.word
    }

    /// The `limit` words that should be evicted first.
    ///
    /// WHY repeated minimum scans and not a sort: `save()` runs on every word
    /// boundary, and the dictionary overflows one word at a time, so
    /// `limit` is 1 in normal use. That makes this a single O(n) pass over the
    /// entries, where sorting the whole dictionary to read one element off the
    /// front is O(n log n). A larger `limit` only happens if something dumps many
    /// entries at once, and O(n · limit) is still acceptable there.
    private func evictionCandidates(limit: Int) -> [String] {
        // `?? 0` is unreachable by construction: every learned word is stamped on
        // load and on every mutation. Treating an unstamped entry as the oldest
        // possible is the safe reading if that ever breaks — it only affects
        // which word is dropped, never correctness.
        var remaining = learnedWords.map {
            EvictionEntry(word: $0.key, count: $0.value, used: lastUsed[$0.key] ?? 0)
        }
        var candidates: [String] = []
        while candidates.count < limit, !remaining.isEmpty {
            var worstIndex = 0
            for index in 1..<remaining.count where Self.shouldEvictFirst(remaining[index], remaining[worstIndex]) {
                worstIndex = index
            }
            candidates.append(remaining[worstIndex].word)
            remaining.remove(at: worstIndex)
        }
        return candidates
    }

    private mutating func save(reporting reports: inout Reports) {
        // Evict least-recently-used words if we exceed the cap.
        // Keeps the dictionary bounded so it can't grow indefinitely from
        // accidental learning.
        if learnedWords.count > UserDictionary.maxLearnedWords {
            let toRemove = learnedWords.count - UserDictionary.maxLearnedWords
            let evicted = evictionCandidates(limit: toRemove)
            for key in evicted {
                learnedWords.removeValue(forKey: key)
                lastUsed.removeValue(forKey: key)
            }
            dropCasings(of: evicted)
            let learnedCount = learnedWords.count
            reports.add {
                PersistentLog.log(.userDictionaryEvicted(
                    removed: evicted.count,
                    learnedCount: learnedCount,
                    cap: UserDictionary.maxLearnedWords
                ))
                #if DEBUG
                AutocorrectDebugLog.userDictionaryEvicted(words: evicted)
                #endif
            }
        }

        unsaved.formUnion([.words, .dates, .pending])
    }
}
