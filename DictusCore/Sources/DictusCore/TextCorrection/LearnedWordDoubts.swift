// DictusCore/Sources/DictusCore/TextCorrection/LearnedWordDoubts.swift
// A typo learned by repetition is offered its correction again (#1297).
import Foundation
import os

/// Which words learned by repetition alone the keyboard questions, and with which word.
///
/// A learned word is immune from autocorrect (ADR 0004). A typo the corrector had nothing
/// for, typed twice (`bonjuor`), was therefore kept for good, and the bar offered nothing
/// for it either (#1297). Now, a word learned **by repetition alone**
/// (`UserDictionary.isLearnedByRepetitionOnly`) that **the « Mots appris » screen flags**
/// (`LearnedWordReview`, #820: one change from one of the keyboard language's 5,000 most
/// common words, two from 8 letters) gets that common word offered in the bar, as a
/// `CorrectionProposal.suggest`: shown for a tap, never written by the space bar. Picking it
/// `UserDictionary.picksToForget` times forgets the word (`correctionPicked`). A word the
/// user chose, or learned before origins were kept, is never questioned.
///
/// ### The same rule as the screen, at the keyboard's cost
///
/// The screen holds every shipped list for its check; the keyboard has a memory limit, so
/// it reads the same rule another way, and the tests hold that the answers are the same
/// (`LearnedWordDoubtsTests`):
/// - **the common words** are the 10,000 the keyboard already keeps for its language
///   (`FrequencyDictionary.entries`), of which the rule's 5,000 are the first;
/// - **the words a shipped list knows**, which are never doubtful, are looked up only for
///   the few words near a common word, one list at a time, in the mapped file, and nothing
///   of the lists is kept (`LearnedWordReview.knownFolded`).
///
/// ### Never on the caller's thread
///
/// `nearWord(for:)` is asked by `TextPredictionEngine.checkWord`, on the main thread at a
/// space and on the suggestion queue while typing. It answers from what was already checked,
/// under a lock held for one lookup. A word not checked yet is protected, as before #1297,
/// and checked on a utility queue of its own; the answer is there for its next use.
public final class LearnedWordDoubts: @unchecked Sendable {

    /// The keyboard's, with the lists shipped in its own bundle. The app never uses it.
    public static let shared = LearnedWordDoubts(dictionary: .shared, shippedLists: { LearnedWordDoubts.bundledLists(in: .main) })

    private let dictionary: UserDictionary
    private let shippedLists: @Sendable () -> [Data]
    private let queue = DispatchQueue(label: "solutions.pivi.dictus.learned-word-doubts", qos: .utility)
    private let state = OSAllocatedUnfairLock(initialState: State())

    private struct State {
        /// The keyboard language the common words are from; nil before `prepare`.
        var language: String?
        /// Moves on with each language: a check started for another one publishes nothing.
        var generation = 0
        /// Where the common words come from, until `lexicon` is built from them.
        var commonWords: (@Sendable () -> [(String, Int)])?
        /// The common words, built off the caller's thread the first time a word learned by
        /// repetition needs them: a store without one costs nothing.
        var lexicon: LearnedWordReview.Lexicon?
        /// Every word checked, with the form it was checked in.
        var verdicts: [String: Verdict] = [:]
        /// A check is on the queue: a word asked about meanwhile does not queue another.
        var checkQueued = false
    }

    /// The answer for one word. The written form is part of it: a capital past the first
    /// letter makes a name (`LearnedWordReview`), so a new form is checked again.
    struct Verdict: Equatable {
        let written: String
        let nearWord: String?
    }

    /// What a check reads of `State`, taken under the lock and used outside it.
    private struct Snapshot {
        let generation: Int
        let lexicon: LearnedWordReview.Lexicon?
        let commonWords: (@Sendable () -> [(String, Int)])?
        let verdicts: [String: Verdict]
    }

    /// - Parameters:
    ///   - shippedLists: the four `<language>_frequency.json` files, read only when a word
    ///     near a common word must be looked up in them.
    public init(dictionary: UserDictionary, shippedLists: @escaping @Sendable () -> [Data]) {
        self.dictionary = dictionary
        self.shippedLists = shippedLists
    }

    // MARK: - The keyboard

    /// Called at each keyboard appearance and language change, after the store reloaded.
    /// `commonWords` is the keyboard language's word list (`FrequencyDictionary.entries`),
    /// read on the queue, once, when a word learned by repetition first needs it. Then
    /// every word learned by repetition and not checked yet is checked, on the queue.
    public func prepare(language: String, commonWords: @escaping @Sendable () -> [(String, Int)]) {
        state.withLockUnchecked { state in
            if state.language != language {
                state.language = language
                state.generation += 1
                state.lexicon = nil
                state.verdicts = [:]
            }
            // Replaced at each call until it is read: it then holds the engine's current
            // list, which it shares, and never an older one the engine has let go.
            if state.lexicon == nil { state.commonWords = commonWords }
        }
        queue.async { [self] in checkWordsLearnedByRepetition() }
    }

    /// The common word the learned word `word` (its key, after any apostrophe) is near,
    /// when the bar must offer it; nil when the word stays as it is. Never waits for a check.
    public func nearWord(for word: String) -> String? {
        let key = word.lowercased()
        // The store first, and on its own: a choice made a moment ago protects at once.
        guard dictionary.isLearnedByRepetitionOnly(key) else { return nil }
        let written = dictionary.casing(of: key) ?? key
        let (answer, schedules) = state.withLockUnchecked { state -> (String?, Bool) in
            if let verdict = state.verdicts[key], verdict.written == written { return (verdict.nearWord, false) }
            guard state.language != nil, !state.checkQueued else { return (nil, false) }
            state.checkQueued = true
            return (nil, true)
        }
        if schedules { queue.async { [self] in checkWordsLearnedByRepetition() } }
        return answer
    }

    /// What the corrector proposes for the learned word `word`: its common word, offered
    /// and never applied, or nil when the word stays as it is.
    public func proposal(forLearned word: String) -> CorrectionProposal? {
        nearWord(for: word).map { .suggest([$0]) }
    }

    /// The user tapped `picked` in the bar while `typed` was the word (slot 1 or 2 of the
    /// corrections or candidates row). Counted when it is the correction offered for a
    /// word learned by repetition (`UserDictionary.notePickedCorrection`). Returns true
    /// when the word was forgotten.
    @discardableResult
    public func correctionPicked(typed: String, picked: String) -> Bool {
        let (prefix, key) = Self.split(typed)
        guard let near = nearWord(for: key),
              (prefix + near).lowercased() == picked.lowercased() else { return false }
        return dictionary.notePickedCorrection(for: key)
    }

    /// The part of `typed` the store holds: lowercased, after its last apostrophe, as
    /// `TextPredictionEngine.checkWord` looks a learned word up.
    public static func learnedKey(of typed: String) -> String {
        split(typed).key
    }

    /// The files `shared` reads: the shipped word lists in `bundle`, mapped, not copied.
    static func bundledLists(in bundle: Bundle) -> [Data] {
        SupportedLanguage.allCases.compactMap { language in
            bundle.url(forResource: "\(language.rawValue)_frequency", withExtension: "json")
                .flatMap { try? Data(contentsOf: $0, options: .alwaysMapped) }
        }
    }

    /// Waits for the checks queued so far. For the tests.
    func waitUntilIdle() {
        queue.sync {}
    }

    // MARK: - The check

    /// On the queue: checks every word learned by repetition that has no verdict for its
    /// current form, and keeps the verdicts.
    private func checkWordsLearnedByRepetition() {
        let snapshot = state.withLockUnchecked { state -> Snapshot in
            state.checkQueued = false
            return Snapshot(generation: state.generation, lexicon: state.lexicon,
                            commonWords: state.commonWords, verdicts: state.verdicts)
        }
        let (generation, known) = (snapshot.generation, snapshot.verdicts)
        let unchecked = dictionary.wordsLearnedByRepetitionOnly.compactMap { word -> (word: String, written: String)? in
            let written = dictionary.casing(of: word) ?? word
            guard known[word]?.written != written else { return nil }
            return (word: word, written: written)
        }
        guard !unchecked.isEmpty else { return }

        let start = CFAbsoluteTimeGetCurrent()
        let footprint = MemoryFootprint.residentKB()
        let lexicon: LearnedWordReview.Lexicon
        if let built = snapshot.lexicon {
            lexicon = built
        } else if let commonWords = snapshot.commonWords {
            lexicon = LearnedWordReview.Lexicon(commonWords: commonWords(), knownWords: [])
            state.withLockUnchecked { state in
                guard state.generation == generation else { return }
                state.lexicon = lexicon
                state.commonWords = nil
            }
        } else {
            return
        }
        let verdicts = Self.verdicts(for: unchecked, lexicon: lexicon, shippedLists: shippedLists)
        state.withLockUnchecked { state in
            guard state.generation == generation else { return }
            state.verdicts.merge(verdicts) { _, new in new }
        }
        // Counts only, as every `PersistentLog` line: what a device's export needs to read
        // the check's cost (#1297).
        let doubtful = verdicts.values.filter { $0.nearWord != nil }.count
        let milliseconds = Int((CFAbsoluteTimeGetCurrent() - start) * 1_000)
        let delta = MemoryFootprint.residentKB() - footprint
        PersistentLog.log(.diagnosticProbe(
            component: "LearnedWordDoubts", instanceID: "", action: "checked",
            details: "words=\(unchecked.count) doubtful=\(doubtful) ms=\(milliseconds) footprintDeltaKB=\(delta)"
        ))
    }

    /// `LearnedWordReview`'s rule for `words`, with `lexicon` holding the common words
    /// only. A word near none of them is settled at once, which is nearly every word. The
    /// shipped lists are read for the others only, and only to learn which of them a list
    /// knows: the lexicon then knows those, and the rule runs again, as the screen runs it.
    static func verdicts(
        for words: [(word: String, written: String)],
        lexicon: LearnedWordReview.Lexicon,
        shippedLists: () -> [Data]
    ) -> [String: Verdict] {
        var verdicts: [String: Verdict] = [:]
        var near: [(word: String, written: String)] = []
        for (word, written) in words {
            if LearnedWordReview.nearWord(for: word, written: written, lexicon: lexicon) == nil {
                verdicts[word] = Verdict(written: written, nearWord: nil)
            } else {
                near.append((word, written))
            }
        }
        guard !near.isEmpty else { return verdicts }

        let folded = Set(near.map { LearnedWordReview.folded($0.word) })
        let known = LearnedWordReview.knownFolded(among: folded, inFrequencyFiles: shippedLists())
        let knowing = lexicon.knowing(known)
        for (word, written) in near {
            verdicts[word] = Verdict(
                written: written,
                nearWord: LearnedWordReview.nearWord(for: word, written: written, lexicon: knowing)
            )
        }
        return verdicts
    }

    /// `typed` lowercased, cut after its last apostrophe: the elision (`l'`) and the word.
    private static func split(_ typed: String) -> (prefix: String, key: String) {
        let lowered = typed.lowercased()
        guard let apostrophe = lowered.lastIndex(of: "'") else { return ("", lowered) }
        return (String(lowered[...apostrophe]), String(lowered[lowered.index(after: apostrophe)...]))
    }
}

// MARK: - Reading the shipped lists without keeping them

extension LearnedWordReview {

    /// Which of `words` (folded, `folded`) a shipped list knows, or the French slang the
    /// keyboard keeps (`FrenchEverydayWords.slang`): what `Lexicon(frequencyFiles:…)` knows,
    /// asked about a few words instead of held for all of them.
    ///
    /// WHY a scan of the file and not `JSONSerialization`: parsing a list builds tens of
    /// thousands of objects at once (3.5 MB for one file, #555), where the scan builds one
    /// word at a time and keeps only the ones asked about.
    static func knownFolded(among words: Set<String>, inFrequencyFiles files: [Data]) -> Set<String> {
        guard !words.isEmpty else { return [] }
        var found = words.intersection(FrenchEverydayWords.slang.map { folded($0) })
        // An ASCII word folds to itself without its apostrophes, so most words are compared
        // without folding; only a length one of `words` has is worth building.
        let lengths = Set(words.map(\.utf8.count))
        let apostrophe = UInt8(ascii: "'")
        for file in files where found.count < words.count {
            autoreleasepool {
                forEachKey(in: file) { key in
                    let candidate: String
                    if key.utf8.allSatisfy({ $0 < 0x80 }) {
                        let letters = key.utf8.reduce(0) { $0 + ($1 == apostrophe ? 0 : 1) }
                        guard lengths.contains(letters) else { return }
                        candidate = key.lowercased().filter { $0 != "'" }
                    } else {
                        candidate = folded(key)
                    }
                    if words.contains(candidate) { found.insert(candidate) }
                }
            }
        }
        return found
    }

    /// Calls `body` with each word of a `{"word": count}` list, in file order.
    ///
    /// The shipped lists hold only quoted words and numbers, so every quoted string is a
    /// word. A file with an escape (a backslash) is parsed with `JSONSerialization`
    /// instead, so an escaped word is never misread. The tests hold that the scan reads
    /// exactly the words `JSONSerialization` reads on every shipped list.
    static func forEachKey(in data: Data, _ body: (String) -> Void) {
        let quote = UInt8(ascii: "\""), backslash = UInt8(ascii: "\\")
        guard !data.contains(backslash) else {
            let parsed = autoreleasepool { (try? JSONSerialization.jsonObject(with: data)) as? [String: Int] }
            parsed?.keys.forEach(body)
            return
        }
        data.withUnsafeBytes { raw in
            let bytes = raw.bindMemory(to: UInt8.self)
            var index = 0
            while index < bytes.count {
                guard bytes[index] == quote else {
                    index += 1
                    continue
                }
                var end = index + 1
                while end < bytes.count, bytes[end] != quote { end += 1 }
                guard end < bytes.count else { return }
                if let key = String(bytes: UnsafeBufferPointer(rebasing: bytes[(index + 1)..<end]), encoding: .utf8) {
                    body(key)
                }
                index = end + 1
            }
        }
    }
}
