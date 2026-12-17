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
/// WHERE A WORD COMES FROM (#1297):
/// Beside each word, under a parallel key (`originKey`), `LearnedWordOrigin`: learned on
/// repetition alone, or chosen (a `learn()`, or a refusal counted by `noteInsistence`).
/// A word learned by repetition alone may be a typo the corrector had nothing for, typed
/// twice: when it sits near a common word, the bar offers the correction again
/// (`LearnedWordDoubts`), and picking it `picksToForget` times forgets the word
/// (`notePickedCorrection`, counted under `correctionPicksKey`). A chosen word, and a word
/// learned before origins were kept, stay protected.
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
/// the *other process*: DictusApp and the keyboard share the store through the App
/// Group, and `reload()` stays the way one picks up the other's writes.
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

    /// Key for where each word comes from (#1297), as `LearnedWordOrigin` names it.
    /// Stored as [String: String] where key = lowercase word, value = the origin's raw value.
    static let originKey = "dictus.userDictionary.origin"

    /// Key for how many times the user picked the correction the bar offered for a word
    /// learned by repetition (#1297). Stored as [String: Int].
    static let correctionPicksKey = "dictus.userDictionary.correctionPicks"

    /// Picks of the offered correction after which a word learned by repetition is forgotten.
    public static let picksToForget = 2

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

    private init() {
        var reports = Reports()
        var initial = Store()
        initial.load(reporting: &reports)
        store = OSAllocatedUnfairLock(initialState: initial)
        reports.emit()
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
            store.revision &+= 1
            return result
        }
        reports.emit()
        return result
    }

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
        return write { $0.learn(key, typed: word, reporting: &$1) }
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
    ///
    /// `origin` (#1297): `.repetition` for a plain use. `.choice` when the use is a
    /// refusal (`noteInsistence`): the word is then protected from now on, learned or
    /// still pending, as with `learn()`.
    @discardableResult
    public func recordUsage(_ word: String, origin: LearnedWordOrigin = .repetition) -> Bool {
        let key = word.lowercased()
        guard !key.isEmpty, key.count > 1 else { return false }
        return write { $0.recordUsage(key, typed: word, origin: origin, reporting: &$1) }
    }

    // MARK: - Origins and picks (#1297)

    /// Where `word` comes from, or nil when the store does not know (a word learned
    /// before origins were kept, or typed only once). See `LearnedWordOrigin`.
    public func origin(of word: String) -> LearnedWordOrigin? {
        let key = word.lowercased()
        return read { $0.origins[key].flatMap(LearnedWordOrigin.init(rawValue:)) }
    }

    /// Whether `word` is learned, and on repetition alone: the only learned word whose
    /// correction the bar may offer again (`LearnedWordDoubts`). Every other learned
    /// word, one with no known origin included, is protected.
    public func isLearnedByRepetitionOnly(_ word: String) -> Bool {
        let key = word.lowercased()
        return read { $0.isLearnedByRepetitionOnly(key) }
    }

    /// Every word `isLearnedByRepetitionOnly` says yes to. A snapshot.
    public var wordsLearnedByRepetitionOnly: [String] {
        read { store in store.origins.keys.filter { store.isLearnedByRepetitionOnly($0) } }
    }

    /// How many times the correction offered for `word` was picked. Internal: the tests
    /// read it, nothing else needs it.
    func correctionPicks(of word: String) -> Int {
        let key = word.lowercased()
        return read { $0.picks[key] ?? 0 }
    }

    /// The user picked, in the bar, the correction offered for `word`, a word learned by
    /// repetition. At `picksToForget` picks the word is forgotten, with everything kept
    /// beside it, and the corrector takes it again. Returns true when it was forgotten.
    /// Nothing happens for any other word: a protected word is never forgotten this way.
    ///
    /// WHY two picks and not one: a single tap can be a slip, and the word was typed at
    /// least twice. Once is not enough to undo what two uses taught (#1297).
    @discardableResult
    public func notePickedCorrection(for word: String) -> Bool {
        let key = word.lowercased()
        return write { $0.notePickedCorrection(key, reporting: &$1) }
    }

    /// Stamps `word` as used now, without counting a use. Nothing for a word not learned.
    ///
    /// WHY: when the bar offers corrections for a word, a space does not count it (#993).
    /// A word learned by repetition that the bar questions would otherwise never be
    /// stamped again, and would age out of the store (`staleAfterDays`) while the user
    /// keeps typing it.
    public func refreshLastUse(of word: String) {
        let key = word.lowercased()
        write { store, _ in store.refreshLastUse(key) }
    }

    /// A word the space bar kept as typed. `counted`: it is one more use (`recordUsage`),
    /// the caller having checked the dictionary (#287). Otherwise, `offered`: the bar was
    /// offering corrections for it, which a space does not count (#993); a learned word is
    /// still stamped as used (`refreshLastUse`, #1297), the part after its apostrophe as
    /// the corrector looks it up.
    public func noteKept(_ word: String, counted: Bool, offered: Bool) {
        if counted {
            recordUsage(word)
        } else if offered {
            refreshLastUse(of: LearnedWordDoubts.learnedKey(of: word))
        }
    }

    /// Remove a learned word (e.g., user removes it from dictionary management UI).
    public func forget(_ word: String) {
        let key = word.lowercased()
        write { $0.forget(key, reporting: &$1) }
    }

    /// Remove all learned words and pending observations.
    /// Useful for a "Reset keyboard dictionary" option in settings.
    public func resetAll() {
        write { $0.resetAll(reporting: &$1) }
        // Where the user lands on each key is learned from their typing too (#1014):
        // "Reset learned words" is its exit as well, file and running keyboards alike.
        // Outside the lock: it is another store's, with its own file.
        AdaptiveTouchStore.requestReset()
    }

    /// Reload from App Group (useful if the other process updated the dictionary).
    public func reload() {
        write { $0.load(reporting: &$1) }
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
            if let removed = write(ifStillAt: snapshot.revision, {
                $0.prune(duplicates, pendingDuplicates: pendingDuplicates, reporting: &$1)
            }) {
                return removed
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
/// mutation left. It runs under the lock, in the same critical section.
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

    /// Whether `casings` changed since it was last written. Typing a learned word
    /// in the form already kept changes nothing, and is the common case on every
    /// word boundary, so it costs no write.
    var casingsChanged = false

    /// Where each word comes from (#1297): `LearnedWordOrigin` raw values.
    ///
    /// INVARIANT: its keys are learned or pending words, and `repetition` sits on a
    /// learned word only (a pending word may carry `choice`, a refusal made before its
    /// second use). Every path that drops a word drops its origin, and the load repairs
    /// the rest. A learned word missing from here was learned before #1297: protected.
    var origins: [String: String] = [:]

    /// Whether `origins` changed since it was last written, as `casingsChanged`.
    var originsChanged = false

    /// How many times the bar's correction was picked for a word learned by repetition
    /// (#1297).
    ///
    /// INVARIANT: its keys are learned words whose origin is `repetition`, and its
    /// values are positive. A choice drops the word's entry, and the load repairs the rest.
    var picks: [String: Int] = [:]

    /// Whether `picks` changed since it was last written, as `casingsChanged`.
    var picksChanged = false

    /// Moves on with every `UserDictionary.write` that runs, whether or not it changed
    /// anything. A conditional write that is refused (`write(ifStillAt:)`) does not
    /// move it. It is never stored: it only lets a caller that worked outside the
    /// lock from a snapshot see whether the store moved since (the prune does).
    var revision: UInt64 = 0

    /// The one-shot prune flag. It lives in UserDefaults rather than in memory, but
    /// it is read and written only under the lock, like the rest of the state, so
    /// the check and the set of a prune are one step.
    var hasPrunedTrieDuplicates: Bool {
        AppGroup.defaults.bool(forKey: UserDictionary.prunedTrieDuplicatesKey)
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
        // The user said they mean it (#1297): protected, a word learned by repetition too.
        markChosen(key)
        // Remove from pending if it was being tracked
        pendingWords.removeValue(forKey: key)
        save(reporting: &reports)
        if isNew {
            reportLearned(key, usageCount: usageCount, to: &reports)
        }
        return isNew
    }

    mutating func recordUsage(
        _ key: String, typed word: String, origin: LearnedWordOrigin, reporting reports: inout Reports
    ) -> Bool {
        // Already learned — just bump usage count
        if let learnedCount = learnedWords[key] {
            learnedWords[key] = learnedCount + 1
            lastUsed[key] = Self.nowStamp()
            noteCasing(of: key, typed: word)
            if origin == .choice { markChosen(key) }
            save(reporting: &reports)
            return false
        }

        // Increment pending counter, keeping the new value to decide below.
        let pendingCount = (pendingWords[key] ?? 0) + 1
        pendingWords[key] = pendingCount
        // A refusal on a pending word is remembered, so the word is learned protected.
        if origin == .choice { setOrigin(.choice, of: key) }

        if pendingCount >= UserDictionary.repetitionThreshold {
            // Threshold reached — promote to learned
            learnedWords[key] = pendingCount
            lastUsed[key] = Self.nowStamp()
            noteCasing(of: key, typed: word)
            // Repetition alone (#1297), unless a refusal came while it was pending.
            if origins[key] != LearnedWordOrigin.choice.rawValue { setOrigin(.repetition, of: key) }
            pendingWords.removeValue(forKey: key)
            save(reporting: &reports)
            reportLearned(key, usageCount: pendingCount, to: &reports)
            return true
        }

        boundPendingWords()
        AppGroup.defaults.set(pendingWords, forKey: UserDictionary.pendingKey)
        saveSideKeys()
        return false
    }

    /// See `UserDictionary.notePickedCorrection(for:)`.
    mutating func notePickedCorrection(_ key: String, reporting reports: inout Reports) -> Bool {
        guard isLearnedByRepetitionOnly(key) else { return false }
        let count = (picks[key] ?? 0) + 1
        guard count >= UserDictionary.picksToForget else {
            picks[key] = count
            picksChanged = true
            saveSideKeys()
            return false
        }
        forget(key, reporting: &reports)
        return true
    }

    /// See `UserDictionary.refreshLastUse(of:)`. Writes the stamps only.
    mutating func refreshLastUse(_ key: String) {
        guard learnedWords[key] != nil else { return }
        lastUsed[key] = Self.nowStamp()
        AppGroup.defaults.set(lastUsed, forKey: UserDictionary.lastUsedKey)
    }

    /// See `UserDictionary.isLearnedByRepetitionOnly(_:)`.
    func isLearnedByRepetitionOnly(_ key: String) -> Bool {
        learnedWords[key] != nil && origins[key] == LearnedWordOrigin.repetition.rawValue
    }

    private mutating func setOrigin(_ origin: LearnedWordOrigin, of key: String) {
        guard origins[key] != origin.rawValue else { return }
        origins[key] = origin.rawValue
        originsChanged = true
    }

    /// The user chose `key` (#1297): protected from now on, and earlier picks of the
    /// correction the bar offered for it no longer count.
    private mutating func markChosen(_ key: String) {
        setOrigin(.choice, of: key)
        if picks.removeValue(forKey: key) != nil { picksChanged = true }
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
        // A refusal remembered on a pending word goes with the word (#1297).
        let dropped = pendingWords.keys.filter { learnedWords[$0] == nil }
        pendingWords.removeAll()
        dropSideEntries(of: dropped)
    }

    /// Keeps the form `typed` was written in for the learned word `key` (#1090).
    private mutating func noteCasing(of key: String, typed: String) {
        let merged = LearnedWordCasing.merged(kept: casings[key], typed: typed)
        guard merged != casings[key] else { return }
        casings[key] = merged
        casingsChanged = true
    }

    /// Drops what is kept beside each of `words`, no longer learned nor pending: its
    /// casing (#1090), its origin and its picks (#1297). Called by every path that
    /// removes words, so none of those maps can outgrow the dictionary.
    private mutating func dropSideEntries(of words: some Sequence<String>) {
        for word in words {
            if casings.removeValue(forKey: word) != nil { casingsChanged = true }
            if origins.removeValue(forKey: word) != nil { originsChanged = true }
            if picks.removeValue(forKey: word) != nil { picksChanged = true }
        }
    }

    // MARK: Forgetting

    mutating func forget(_ key: String, reporting reports: inout Reports) {
        learnedWords.removeValue(forKey: key)
        lastUsed.removeValue(forKey: key)
        pendingWords.removeValue(forKey: key)
        dropSideEntries(of: [key])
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
        casingsChanged = true
        origins.removeAll()
        originsChanged = true
        picks.removeAll()
        picksChanged = true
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
        AppGroup.defaults.removeObject(forKey: UserDictionary.prunedTrieDuplicatesKey)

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
        dropSideEntries(of: removed)
        var removedPending: [String] = []
        for word in pendingDuplicates where pendingWords.removeValue(forKey: word) != nil {
            removedPending.append(word)
        }
        dropSideEntries(of: removedPending)

        let defaults = AppGroup.defaults
        defaults.set(true, forKey: UserDictionary.prunedTrieDuplicatesKey)
        defaults.set(learnedWords, forKey: UserDictionary.storageKey)
        defaults.set(lastUsed, forKey: UserDictionary.lastUsedKey)
        defaults.set(pendingWords, forKey: UserDictionary.pendingKey)
        saveSideKeys()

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

    mutating func load(reporting reports: inout Reports) {
        let defaults = AppGroup.defaults
        learnedWords = defaults.dictionary(forKey: UserDictionary.storageKey) as? [String: Int] ?? [:]
        pendingWords = defaults.dictionary(forKey: UserDictionary.pendingKey) as? [String: Int] ?? [:]
        lastUsed = defaults.dictionary(forKey: UserDictionary.lastUsedKey) as? [String: Int] ?? [:]
        casings = defaults.dictionary(forKey: UserDictionary.casingKey) as? [String: String] ?? [:]
        origins = defaults.dictionary(forKey: UserDictionary.originKey) as? [String: String] ?? [:]
        picks = defaults.dictionary(forKey: UserDictionary.correctionPicksKey) as? [String: Int] ?? [:]
        casingsChanged = false
        originsChanged = false
        picksChanged = false
        stampEntriesMissingATimestamp(reporting: &reports)
        discardStaleEntries(reporting: &reports)
        repairSideKeys()
    }

    /// Repairs the invariants of `casings`, `origins` and `picks` on load: an older
    /// build of the other process may have dropped a word without knowing about them
    /// (#1090, #1297), and a newer one may have stored an origin this one does not know.
    /// Writes only what changed.
    private mutating func repairSideKeys() {
        let orphanCasings = casings.keys.filter { learnedWords[$0] == nil }
        for word in orphanCasings {
            casings.removeValue(forKey: word)
            casingsChanged = true
        }
        let invalidOrigins = origins.compactMap { word, raw -> String? in
            guard let origin = LearnedWordOrigin(rawValue: raw) else { return word }
            if learnedWords[word] != nil { return nil }
            return pendingWords[word] != nil && origin == .choice ? nil : word
        }
        for word in invalidOrigins {
            origins.removeValue(forKey: word)
            originsChanged = true
        }
        let invalidPicks = picks.compactMap { word, count -> String? in
            count > 0 && isLearnedByRepetitionOnly(word) ? nil : word
        }
        for word in invalidPicks {
            picks.removeValue(forKey: word)
            picksChanged = true
        }
        saveSideKeys()
    }

    /// Writes the maps kept beside the dictionary that changed since their last write.
    /// Under the lock, as every save (see the type's header, rule 3).
    private mutating func saveSideKeys() {
        let defaults = AppGroup.defaults
        if casingsChanged {
            defaults.set(casings, forKey: UserDictionary.casingKey)
            casingsChanged = false
        }
        if originsChanged {
            defaults.set(origins, forKey: UserDictionary.originKey)
            originsChanged = false
        }
        if picksChanged {
            defaults.set(picks, forKey: UserDictionary.correctionPicksKey)
            picksChanged = false
        }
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
        // Their casings, origins and picks go with them in `repairSideKeys`, which
        // the load runs next.
        let defaults = AppGroup.defaults
        defaults.set(learnedWords, forKey: UserDictionary.storageKey)
        defaults.set(lastUsed, forKey: UserDictionary.lastUsedKey)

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
        AppGroup.defaults.set(lastUsed, forKey: UserDictionary.lastUsedKey)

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
            dropSideEntries(of: evicted)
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

        // Under the lock: each `set` notifies UserDefaults observers right here, on
        // this thread. They must not call back into `UserDictionary` (see the type's
        // header, rule 3).
        let defaults = AppGroup.defaults
        defaults.set(learnedWords, forKey: UserDictionary.storageKey)
        defaults.set(lastUsed, forKey: UserDictionary.lastUsedKey)
        defaults.set(pendingWords, forKey: UserDictionary.pendingKey)
        saveSideKeys()
    }
}
