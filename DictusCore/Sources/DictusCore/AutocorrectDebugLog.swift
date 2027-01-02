// DictusCore/Sources/DictusCore/AutocorrectDebugLog.swift
// Debug-only autocorrect instrumentation.
// The ENTIRE body of this file is wrapped in #if DEBUG — in Release builds,
// nothing below exists in the binary. The API is also no-op by default in
// Debug builds until the user toggles SharedKeys.autocorrectDebugLogging.
//
// WHY this is separate from LogEvent:
// LogEvent is privacy-safe by design — cases like keyboardTextInserted have NO
// content parameter. Adding events that log user-typed text would break that
// invariant. AutocorrectDebugLog is the explicit, quarantined exception:
// it logs user text ONLY in Debug builds ONLY when explicitly enabled.

import Foundation

/// Debug-only logger for autocorrect decisions. Release builds contain no code.
///
/// WHY #if DEBUG around the whole type:
/// Xcode sets the DEBUG flag automatically for the Run/Debug configuration
/// (dev builds via Run button) but NOT for Release/Archive configuration
/// (TestFlight + App Store submissions). This guarantees zero risk of user
/// text being logged in shipped builds — the code physically does not exist
/// in the production binary. There is no runtime flag that can override this.
#if DEBUG
public enum AutocorrectDebugLog {

    /// Whether debug logging is enabled at runtime.
    /// Read from App Group so the toggle persists across keyboard/app launches.
    /// Defaults to false — must be explicitly enabled in Settings.
    private static var enabled: Bool {
        AppGroup.defaults.bool(forKey: SharedKeys.autocorrectDebugLogging)
    }

    /// Reusable ISO timestamp formatter (same as PersistentLog).
    private static let isoFormatter: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    // MARK: - Event API

    /// Key-target resizing (#949) weighed two letter keys for a tap: the key under the
    /// finger and the one typed, the word before the tap, the pick's time (`micros` in all,
    /// `readMicros` of it reading the host's text, zero when the touch had read it already)
    /// and the trie nodes it visited. Pairs, as `bigramRerank` passes its candidates.
    public static func keyTarget(
        keys: (plain: String, typed: String), prefix: String, time: (micros: Double, readMicros: Double), nodes: Int
    ) {
        guard enabled else { return }
        let changed = keys.plain == keys.typed ? "same" : "changed"
        write("KEY-TARGET \(changed) plain=\(keys.plain) typed=\(keys.typed) prefix=\"\(prefix)\" "
              + "us=\(String(format: "%.1f", time.micros)) readUs=\(String(format: "%.1f", time.readMicros)) nodes=\(nodes)")
    }

    /// Key-target resizing was switched on or off for this keyboard view, and why.
    public static func keyTargetsConfigured(on: Bool, language: String, reason: String) {
        guard enabled else { return }
        write("KEY-TARGETS on=\(on) lang=\(language) reason=\(reason)")
    }

    /// An autocorrect decision was made on spacebar press.
    /// - Parameters:
    ///   - original: the word as typed by the user
    ///   - corrected: the word inserted into the text (may equal original if no correction)
    ///   - branch: which pipeline branch decided this ("accent", "contraction",
    ///             "split-boundary", "split-bigram", "trie", "trie-ngram-rerank", "no-op")
    ///   - prevWord: the previous complete word for context (or nil)
    public static func autocorrectDecision(
        original: String,
        corrected: String,
        branch: String,
        prevWord: String?
    ) {
        guard enabled else { return }
        let prev = prevWord.map { "\"\($0)\"" } ?? "nil"
        write("AUTOCORRECT branch=\(branch) orig=\"\(original)\" corr=\"\(corrected)\" prev=\(prev)")
    }

    /// Autocorrect was skipped for a word.
    /// - Parameters:
    ///   - word: the word that was not corrected
    ///   - reason: why ("already-valid", "contains-digit", "rejected-by-user",
    ///             "disabled", "no-candidate")
    public static func autocorrectSkipped(word: String, reason: String) {
        guard enabled else { return }
        write("AUTOCORRECT-SKIP word=\"\(word)\" reason=\(reason)")
    }

    /// The trySplit() method's candidate evaluation summary.
    /// Logged once per spellCheck call that reaches the split stage.
    public static func splitEvaluation(
        word: String,
        boundaryBest: String?,
        bigramBest: String?,
        winner: String?
    ) {
        guard enabled else { return }
        let boundary = boundaryBest.map { "\"\($0)\"" } ?? "nil"
        let bigram = bigramBest.map { "\"\($0)\"" } ?? "nil"
        let win = winner.map { "\"\($0)\"" } ?? "nil"
        write("SPLIT word=\"\(word)\" boundary=\(boundary) bigram=\(bigram) → \(win)")
    }

    /// N-gram rerank changed the correction.
    /// Useful to diagnose bigram-based overrides that surprise the user.
    ///
    /// WHY the candidates are passed as pairs: a correction and its bigram score
    /// are one fact, never read apart, and pairing them keeps the signature at
    /// four parameters instead of six.
    public static func bigramRerank(
        word: String,
        prevWord: String,
        before: (correction: String, score: UInt16),
        after: (correction: String, score: UInt16)
    ) {
        guard enabled else { return }
        write("BIGRAM-RERANK word=\"\(word)\" prev=\"\(prevWord)\" "
            + "\"\(before.correction)\"(\(before.score)) → \"\(after.correction)\"(\(after.score))")
    }

    /// The trie's candidates for a word and what `CorrectionRanking` decided, so the
    /// full list (not just the winner) is there to diagnose a wrong pick
    /// (e.g., ckavier → clapier when clavier exists) or a word kept as typed (#993).
    public static func trieCandidates(word: String, candidates: [CorrectionCandidate],
                                      decision: CorrectionRanking.Decision) {
        guard enabled else { return }
        let byWord = Dictionary(candidates.map { ($0.word, $0) }, uniquingKeysWith: { first, _ in first })
        let ranked = decision.ranked.prefix(5).compactMap { byWord[$0] }
            .map { "\"\($0.word)\"(cost=\(String(format: "%.2f", $0.cost)) freq=\($0.frequency) ctx=\($0.context))" }
            .joined(separator: ", ")
        let outcome = decision.replacement.map { "winner=\"\($0)\"" } ?? "kept"
        write("TRIE-CANDIDATES word=\"\(word)\" \(outcome) ranked=[\(ranked)]")
    }

    /// A branch proposes for `word` a spelling that is not the trie's best ranked candidate,
    /// and why (#1265). Nothing is written yet: a later branch (the spatial decoder, the
    /// bigram rerank, the bilingual check) may write another word, and the rejection memory
    /// may refuse the commit. `winnerOverrideApplied` writes the line once the word is in the
    /// text, so `winner="trouvé"` over `ranked=["trouve", …]` no longer leaves the reader to
    /// guess, and a proposal that was dropped is never journaled as the winner.
    ///
    /// The bar's previews check the word off the main thread and are not noted: the space
    /// bar decides on the main thread, the split `TypingJournalRecorder.absorb` reads too.
    ///
    /// A decision whose winner ranks first is noted too, with no override: it is the newest
    /// note for that word and winner, so an earlier proposal the rejection memory refused
    /// is never journaled for it (#1267 review).
    public static func noteWinnerOverride(
        word: String, best: String?, winner: String, reason: String, onMainThread: Bool = Thread.isMainThread
    ) {
        guard enabled, onMainThread else { return }
        let overrides = best.map { bare($0) != bare(winner) } ?? false
        pendingOverrides.note(PendingOverride(
            word: word, best: best ?? "", winner: bare(winner), reason: overrides ? reason : nil
        ))
    }

    /// `original` was replaced by `corrected` in the text: the `WINNER-OVERRIDE` line, when
    /// the proposal noted for that word is the spelling applied. Every note is dropped.
    public static func winnerOverrideApplied(original: String, corrected: String) {
        guard let note = pendingOverrides.take(word: original, winner: bare(corrected)),
              let reason = note.reason, enabled else { return }
        write("WINNER-OVERRIDE word=\"\(original)\" best=\"\(note.best)\" winner=\"\(corrected)\" reason=\(reason)")
    }

    /// Lowercase, without an elided prefix: `L'arrivée` and `arrivée` are one spelling.
    private static func bare(_ word: String) -> String {
        let lowered = word.lowercased()
        return lowered.split(whereSeparator: { $0 == "'" || $0 == "\u{2019}" }).last.map(String.init) ?? lowered
    }

    private static let pendingOverrides = PendingOverrides()

    struct PendingOverride {
        let word: String
        let best: String
        let winner: String
        /// nil when the winner ranks first: nothing to journal.
        let reason: String?
    }

    /// The decisions noted since the last word applied. Two engines may each note one for
    /// the same word on a bilingual keyboard; the one applied is the one written.
    final class PendingOverrides: @unchecked Sendable {
        private let lock = NSLock()
        private var notes: [PendingOverride] = []
        /// A word the space bar decided and did not change leaves its notes behind; only
        /// the newest are kept.
        private let capacity = 8

        func note(_ override: PendingOverride) {
            lock.withLock {
                notes.append(override)
                if notes.count > capacity { notes.removeFirst(notes.count - capacity) }
            }
        }

        func take(word: String, winner: String) -> PendingOverride? {
            lock.withLock {
                defer { notes.removeAll() }
                return notes.last { $0.word == word && $0.winner == winner }
            }
        }
    }

    /// Why the trie's branch writes `winner` (lowercase, no apostrophe prefix) and not the
    /// first of `decision.ranked`: the accent rules put an accent on the word decided
    /// (`accents`), or among close readings the one seen after the previous word (`context`),
    /// the one the word pairs favour (`word-pairs`) or the more frequent one (`frequency`).
    public static func overrideReason(
        winner: String, decision: CorrectionRanking.Decision, candidates: [CorrectionCandidate], evidence: [String: Double]?
    ) -> String {
        guard let decided = decision.replacement, decided == winner else { return "accents" }
        let context = { (word: String?) in candidates.first { $0.word == word }?.context ?? 0 }
        if context(decided) != context(decision.ranked.first) { return "context" }
        let gain = { (word: String?) in word.flatMap { evidence?[$0] } ?? 0 }
        return gain(decided) != gain(decision.ranked.first) ? "word-pairs" : "frequency"
    }

    /// The autocorrect decision was actually applied to the text document
    /// (user pressed space and the word was replaced). Distinct from
    /// autocorrectDecision which also fires for suggestion-bar previews.
    public static func autocorrectApplied(original: String, corrected: String, prevWord: String?) {
        guard enabled else { return }
        let prev = prevWord.map { "\"\($0)\"" } ?? "nil"
        write("APPLIED orig=\"\(original)\" → \"\(corrected)\" prev=\(prev)")
    }

    /// The user rejected an autocorrection by tapping the "undo" slot in the
    /// suggestion bar. Critical for discovering which corrections feel wrong
    /// to users in real usage.
    public static func autocorrectUndone(original: String, rejected: String) {
        guard enabled else { return }
        write("UNDO orig=\"\(original)\" rejected=\"\(rejected)\"")
    }

    /// A correction made at a punctuation mark was put back because the key typed
    /// right after the mark showed it sat inside an e-mail address or a URL (#919).
    public static func autocorrectRevertedInAddress(original: String, corrected: String) {
        guard enabled else { return }
        write("ADDRESS-REVERT orig=\"\(original)\" undone=\"\(corrected)\"")
    }

    /// The user refused an autocorrection at its position (#872): `by` is
    /// "backspace", "undo" or "typed-word". `undoRetype` says what the next word there got.
    public static func autocorrectRefused(corrected: String, by: String) {
        guard enabled else { return }
        write("REFUSED corrected=\"\(corrected)\" by=\(by)")
    }

    /// A word was committed where a correction had been refused (#1264). `identical`: it is
    /// the word that was corrected, kept as typed. Otherwise it is another word, corrected
    /// without the `excluded` ones.
    public static func undoRetype(identical: Bool, excluded: Set<String>) {
        guard enabled else { return }
        write(undoRetypeLine(identical: identical, excluded: excluded))
    }

    static func undoRetypeLine(identical: Bool, excluded: Set<String>) -> String {
        "UNDO-RETYPE identical=\(identical ? "yes" : "no") excluded=\"\(excluded.sorted().joined(separator: "|"))\""
    }

    /// A word replacement was aborted because the live context failed the
    /// boundary-safety check (#191). This is the proxy-desync signature:
    /// the pipeline decided on a correction but the document no longer ends
    /// with the word it planned to replace.
    public static func replacementAborted(word: String, reason: String, contextTail: String) {
        guard enabled else { return }
        write("AUTOCORRECT-ABORT word=\"\(word)\" reason=\(reason) ctx=\"\(contextTail)\"")
    }

    /// A tap on the suggestion bar wrote nothing (#1478): why, and nothing of what was typed.
    public static func suggestionTapRefused(_ refusal: SuggestionTap.Refusal) {
        guard enabled else { return }
        write(suggestionTapRefusedLine(refusal))
    }

    static func suggestionTapRefusedLine(_ refusal: SuggestionTap.Refusal) -> String {
        "SUGGESTION-TAP-REFUSED reason=\(refusal.rawValue)"
    }

    /// Snapshot of the live context right before an autocorrect replacement (#191).
    public static func applyBefore(word: String, correction: String, prevWord: String?, contextTail: String) {
        guard enabled else { return }
        let prev = prevWord.map { "\"\($0)\"" } ?? "nil"
        write("AUTOCORRECT-APPLY-BEFORE word=\"\(word)\" corr=\"\(correction)\" prev=\(prev) ctx=\"\(contextTail)\"")
    }

    /// Snapshot of the live context after the deletion pass of a replacement (#191).
    public static func applyAfterDelete(contextTail: String) {
        guard enabled else { return }
        write("AUTOCORRECT-APPLY-AFTER-DELETE ctx=\"\(contextTail)\"")
    }

    /// Snapshot of the live context after inserting the correction + space (#191).
    public static func applyAfterInsert(contextTail: String) {
        guard enabled else { return }
        write("AUTOCORRECT-APPLY-AFTER-INSERT ctx=\"\(contextTail)\"")
    }

    /// The measured cost of the arming check's proxy read (#530 criterion 6).
    /// Two of these bracket every keyboard edit, so per-keystroke overhead is
    /// roughly twice `meanUs` — minus the reads the handler already made.
    public static func mirrorReadCost(samples: Int, meanMicros: Double, maxMicros: Double) {
        guard enabled else { return }
        write(String(
            format: "MIRROR-READ-COST samples=%d meanUs=%.1f maxUs=%.1f",
            samples, meanMicros, maxMicros
        ))
    }

    // MARK: - Mirror suppression (#530 fix)

    /// The mirror kept characters one of the keyboard's own edits does not account
    /// for. Counting sites now correct their delete counts by `surplus`; only the
    /// auto-period, which asks what a character is rather than how many there are,
    /// refuses outright.
    public static func mirrorSuspect(surplus: Int, before: Int, after: Int) {
        guard enabled else { return }
        write("MIRROR-SUSPECT surplus=+\(surplus) before=\(before) after=\(after)")
    }

    /// One automatic site refused to act. `site` is "autocorrect" or "full-stop".
    public static func mirrorSuppressed(site: String, word: String, reason: String) {
        guard enabled else { return }
        write("MIRROR-SUPPRESSED site=\(site) word=\"\(word)\" reason=\(reason)")
    }

    /// A keyboard-inserted word boundary put the surplus behind it, so it can no
    /// longer be inside anything the keyboard counts. The suspicion ends here —
    /// this is the line that says how long it lasted and what it changed.
    public static func mirrorSettled(reason: String, durationMs: Int) {
        guard enabled else { return }
        write("MIRROR-SETTLED reason=\(reason) durationMs=\(durationMs)")
    }

    /// The cursor went back past the boundary that settled a surplus, so the
    /// phantom is inside reach again and the surplus is live once more.
    public static func mirrorUnsettled(boundary: Int, length: Int, surplus: Int) {
        guard enabled else { return }
        write("MIRROR-UNSETTLED boundary=\(boundary) length=\(length) surplus=+\(surplus)")
    }

    /// The suppression ended. These are the numbers that say what the default
    /// release cost the user, and #530 asks for them before anyone calls it right:
    /// how long the keyboard stayed armed and how many spacebar presses it covered.
    public static func mirrorReleased(
        reason: String,
        durationMs: Int,
        spaces: Int,
        suppressed: (corrections: Int, fullStops: Int)
    ) {
        guard enabled else { return }
        write("MIRROR-RELEASED reason=\(reason) durationMs=\(durationMs) spaces=\(spaces) "
            + "corrections=\(suppressed.corrections) fullStops=\(suppressed.fullStops)")
    }

    // MARK: - Mirror divergence probe (#530)
    //
    // Three events, all greppable on the "MIRROR-" prefix, all carrying `seq` so a
    // capture orders unambiguously even if two keyboard instances interleave.
    // `off` is the whole measurement: how many characters the proxy's mirror holds
    // that the keyboard's own edit history does not account for. off=0 is agreement.

    /// One comparison of the keyboard's predicted tail against the proxy's mirror.
    /// `off=+N` means the mirror carries N characters the keyboard never wrote —
    /// #530's phantom. `off=?` means no alignment within ±6: an edit the keyboard
    /// did not make, and the last trustworthy line is the one above.
    ///
    /// WHY tail and length travel as pairs: each is one fact read at one instant,
    /// never used apart, and pairing them keeps the signature at five parameters —
    /// the same reason `bigramRerank` above pairs its candidates with their scores.
    public static func mirrorProbe(
        seq: Int,
        event: String,
        mirror: (tail: String, length: Int),
        shadow: (tail: String, length: Int),
        offset: Int?
    ) {
        guard enabled else { return }
        let off = offset.map { $0 > 0 ? "+\($0)" : "\($0)" } ?? "?"
        write("MIRROR-PROBE seq=\(seq) ev=\(event) off=\(off) "
            + "mir=\"\(mirror.tail)\" mlen=\(mirror.length) "
            + "pred=\"\(shadow.tail)\" plen=\(shadow.length)")
    }

    /// The prediction was re-baselined on the mirror. Never silent: everything
    /// after this line is measured against a new baseline, so a divergence that
    /// predates it is no longer visible.
    public static func mirrorAdopted(
        seq: Int,
        event: String,
        reason: String,
        tail: String,
        length: Int
    ) {
        guard enabled else { return }
        write("MIRROR-ADOPT seq=\(seq) ev=\(event) reason=\(reason) "
            + "tail=\"\(tail)\" len=\(length)")
    }

    /// A non-zero offset returned to zero — the mirror and the keyboard agree again.
    /// `after` names the event that preceded the recovery, which is the answer to
    /// "does anything ever clear the desync, and what".
    public static func mirrorReconverged(
        seq: Int,
        previousOffset: Int,
        previousEvent: String,
        event: String
    ) {
        guard enabled else { return }
        let prev = previousOffset > 0 ? "+\(previousOffset)" : "\(previousOffset)"
        write("MIRROR-RECONVERGE seq=\(seq) was=\(prev) after=\(previousEvent) ev=\(event)")
    }

    /// The host field's input traits changed the autocorrect/suggestions policy (#200).
    /// Logged once per policy change (not per keystroke).
    public static func hostPolicy(
        autocorrectAllowed: Bool,
        suggestionsAllowed: Bool,
        reason: String
    ) {
        guard enabled else { return }
        write("HOST-TRAITS autocorrect=\(autocorrectAllowed) suggestions=\(suggestionsAllowed) reason=\(reason)")
    }

    // MARK: - User dictionary (#307)
    //
    // The counting half of each event below is in LogEvent and ships in every
    // build. These add the words, which is why they are here and nowhere else.

    /// A word entered the personal dictionary. `usageCount` is the count it
    /// entered with, `learnedCount` the size of the dictionary after the write —
    /// both repeated from the privacy-safe line so this one reads on its own.
    public static func userDictionaryLearned(word: String, usageCount: Int, learnedCount: Int) {
        guard enabled else { return }
        write("USERDICT-LEARN word=\"\(word)\" count=\(usageCount) learnedCount=\(learnedCount)")
    }

    /// The cap overflowed and these words were dropped (#304).
    public static func userDictionaryEvicted(words: [String]) {
        guard enabled else { return }
        write("USERDICT-EVICT words=[\(quoted(words))]")
    }

    /// The dictionary was cleared, and what it held when it was.
    public static func userDictionaryReset(words: [String]) {
        guard enabled else { return }
        write("USERDICT-RESET words=[\(quoted(words))]")
    }

    /// The words a load stamped as legacy entries (#304). This is the line that
    /// says, by name, which vocabulary an install carried across the update.
    public static func userDictionaryMigrated(words: [String]) {
        guard enabled else { return }
        write("USERDICT-MIGRATE words=[\(quoted(words))]")
    }

    /// The words a load discarded for going unused too long (#287).
    public static func userDictionaryStaleDiscarded(words: [String]) {
        guard enabled else { return }
        write("USERDICT-STALE words=[\(quoted(words))]")
    }

    /// The words the one-shot prune dropped for already being in the base
    /// dictionary (#287). This is the line that tells a given user exactly what
    /// the migration took off them.
    public static func userDictionaryPruned(words: [String]) {
        guard enabled else { return }
        write("USERDICT-PRUNE words=[\(quoted(words))]")
    }

    /// Words as a sorted, quoted, comma-separated list.
    ///
    /// WHY sorted: dictionary iteration order is not stable across runs, so an
    /// unsorted list makes two exports of the same dictionary look different.
    /// Only ever called past a `guard enabled`, so the cost is a debug build's.
    private static func quoted(_ words: [String]) -> String {
        words.sorted().map { "\"\($0)\"" }.joined(separator: ", ")
    }

    /// The state of the keyboard's Debug-only switches (`DebugSwitches`), once per start
    /// and once per change.
    public static func switches(_ switches: DebugSwitches) {
        guard enabled, DebugSwitches.shouldLog(switches) else { return }
        write(switches.line)
    }

    /// Free-form note (use sparingly — prefer typed events above).
    public static func note(_ message: String) {
        guard enabled else { return }
        write("NOTE \(message)")
    }

    // MARK: - Writing

    private static func write(_ body: String) {
        // While the typing journal records, it takes every line, in order with the
        // taps, and drops the bar's per-keystroke checks (#1001).
        if TypingJournal.absorb(body) { return }
        let timestamp = isoFormatter.string(from: Date())
        let src = PersistentLog.source
        let line = "[\(timestamp)] DEBUG   [keyboard] <\(src)> \(body)\n"
        appendToLogFile(line)
    }

    /// Appends to the same file PersistentLog uses, so logs appear together in exports.
    private static func appendToLogFile(_ line: String) {
        guard let url = PersistentLog.fileURL else { return }
        let coordinator = NSFileCoordinator()
        var error: NSError?
        coordinator.coordinate(writingItemAt: url, options: .forMerging, error: &error) { coordURL in
            if !FileManager.default.fileExists(atPath: coordURL.path) {
                FileManager.default.createFile(atPath: coordURL.path, contents: nil)
            }
            guard let handle = try? FileHandle(forWritingTo: coordURL) else { return }
            handle.seekToEndOfFile()
            if let data = line.data(using: .utf8) {
                handle.write(data)
            }
            handle.closeFile()
        }
    }
}
#endif
