// DictusCore/Sources/DictusCore/Vocabulary/VocabularyReplacer.swift
// The deterministic text pass that IS the custom-vocabulary feature (#80).
import Foundation

/// Rewrites the engine's variants into the user's canonical spellings.
///
/// ### Why a text pass and not engine biasing (#80 decision 1)
///
/// The issue measured both purpose-built mechanisms and rejected both. WhisperKit
/// 0.16.0 exposes no `initialPrompt` — only raw `promptTokens`, capped at 111 tokens
/// and mutually exclusive with the prefill cache we enable at both production sites.
/// Parakeet, which is the recommended engine on any iPhone with 6 GB or more, does
/// ship `configureVocabularyBoosting` — but its judge is
/// `FluidInference/parakeet-ctc-110m-coreml`, which declares `["en"]` while our TDT
/// speaks 25 languages, and its stopword list is hardcoded English. On a French
/// dictation both sides of that rescorer would be scored by a model that has never
/// heard French.
///
/// A text replacement after transcription is the only stage that treats every
/// user's language and every device alike. It cannot recover a term the engine never
/// heard — it is a rewrite, not a recognition — and that boundary is the issue's
/// first decision.
///
/// ### Where it runs
///
/// At the consumer of `TranscriptionService.transcribe()`, in `DictationCoordinator`
/// — never inside `transcribe`, which returns from more than one branch depending on
/// the engine. That single point is upstream of both the in-app tail and the
/// keyboard hand-off, so one call serves both processes.
///
/// It runs **before** `VerbalPunctuationPrepass`, so a spoken punctuation command
/// sitting inside a term cannot split it before it is matched, and **before** the
/// polish, so nothing rewrites text that has already passed `PolishGuardrail` —
/// which is the class of defect #414 and #466 closed.
public enum VocabularyReplacer {

    // MARK: - Entry point

    /// What one run of the pass did.
    ///
    /// The count exists for the persistent log. A pass that writes nothing down is
    /// indistinguishable from a pass that is not wired in at all — which cost three
    /// round trips and an inspection of the App Group container during #80's device
    /// test before anyone could say whether it had run. The log records counters and
    /// never text: `autocorrectDebugLogging` exists precisely so that nothing which
    /// logs the user's words can reach a Release build by accident.
    public struct Outcome: Equatable, Sendable {
        public let text: String
        public let replacements: Int
        /// The parts of `text` a rule wrote, as UTF-8 offsets in ascending order: the user's
        /// own spellings, which no later pass may rewrite (`SpokenNumbers`, #1068).
        ///
        /// WHY UTF-8 offsets and not `Character` ones: joining two strings can merge the
        /// characters at the seam, which would shift every offset after it. Bytes never merge.
        public let writtenRanges: [Range<Int>]

        static func unchanged(_ text: String) -> Outcome {
            Outcome(text: text, replacements: 0, writtenRanges: [])
        }
    }

    /// How many scans one call may make before it gives up.
    ///
    /// Reached only by rules that chain — see `outcome`. Four is far beyond anything
    /// a user writes by hand and cheap on a transcript of a few hundred characters:
    /// the ordinary case costs two scans, one that changes something and one that
    /// confirms nothing is left.
    static let maximumPasses = 4

    /// Apply the user's vocabulary to a transcript.
    ///
    /// Returns `text` untouched when there is nothing to do, which is the state
    /// every user who never opens the feature is in. That identity is the issue's
    /// pre-registered bar: with an empty vocabulary nothing downstream may be able
    /// to tell the feature shipped.
    public static func apply(_ text: String, entries: [VocabularyEntry]) -> String {
        outcome(text, entries: entries).text
    }

    /// The same pass, with the number of replacements it made.
    ///
    /// ### Why this scans to a fixed point rather than once
    ///
    /// **A single scan is not idempotent, and the issue requires that it is.** The
    /// counter-example is CodeRabbit's, verified here on 2026-09-10, and it is in a
    /// *spaced* script — which is what an earlier version of this comment got wrong:
    /// with `fuu → foo` and `foo bar → baz`, the input `fuu bar` becomes `foo bar` on
    /// the first application and `baz` on the second.
    ///
    /// The rule-build filter below cannot see it. It refuses a needle that occurs
    /// inside a canonical *term*, and `foo bar` occurs inside neither `foo` nor
    /// `baz`. It appears only once `foo` has been emitted **next to the text that
    /// followed it**, and no inspection of the rules in isolation reaches that.
    ///
    /// So the pass scans until the text stops changing, which makes its result a
    /// fixed point and therefore idempotent by construction. The observable
    /// consequence is that chained rules now compose: the user gets `baz`, which is
    /// what their two rules say together.
    ///
    /// ### And when it does not settle
    ///
    /// **The transcript is returned untouched.** That keeps idempotence total rather
    /// than nearly-total — a text this refuses to rewrite is returned unchanged
    /// again on the next call — and refusing to rewrite is the conservative failure:
    /// the user keeps their own words, which is the same floor the polish guardrail
    /// falls back to. The filters below make a genuine loop hard to construct; this
    /// is what makes "hard" unnecessary to rely on.
    public static func outcome(_ text: String, entries: [VocabularyEntry]) -> Outcome {
        guard !text.isEmpty else { return .unchanged(text) }
        let rules = rules(from: entries)
        guard !rules.isEmpty else { return .unchanged(text) }

        var current = text
        var written: [Range<Int>] = []
        var replacements = 0
        for _ in 0..<maximumPasses {
            let pass = apply(current, rules: rules, written: written)
            // The last scan's ranges, although it changed nothing: a term the engine already
            // spelled as saved matches its own variant and is the user's spelling too.
            written = pass.writtenRanges
            guard pass.text != current else {
                // `pass.text`, not `current`: equal strings can differ in bytes (é, or e and a
                // combining accent), and the ranges measure this one.
                return Outcome(text: pass.text, replacements: replacements, writtenRanges: written)
            }
            current = pass.text
            replacements += pass.replacements
        }
        return .unchanged(text)
    }

    // MARK: - Rules

    /// One variant, resolved into everything the scan needs to match it.
    struct Rule: Equatable {
        /// The variant, one lowercased string per source `Character`. Lowercasing
        /// per character rather than per string keeps this array the same length as
        /// the variant, which is what lets the scan advance by a character count.
        let needle: [String]
        /// What is written when the needle matches: the entry's canonical term.
        let replacement: String
        /// The entry this variant came from. Only the idempotence filter reads it:
        /// a needle covering the whole of **its own** term is a fixed point, and a
        /// needle reaching any other term is a cycle.
        let owner: UUID
        /// Whether a word boundary is required before the match. False when the
        /// variant opens on a script that does not separate words with spaces.
        let needsLeadingBoundary: Bool
        /// Whether a word boundary is required after the match.
        let needsTrailingBoundary: Bool
    }

    /// A canonical term prepared once for the idempotence filter, which asks the
    /// same question of it for every candidate rule.
    private struct ResolvedTerm {
        let id: UUID
        let characters: [Character]
        let lowered: [String]

        init(_ entry: VocabularyEntry) {
            id = entry.id
            characters = Array(entry.term)
            lowered = characters.map { $0.lowercased() }
        }
    }

    /// Build the scan's rules from the entries the user enabled.
    ///
    /// ### Order independence
    ///
    /// Rules are sorted by needle length descending, so the **longest variant wins**
    /// when two overlap. Ties break on the needle and then on the replacement, so a
    /// variant claimed by two entries resolves the same way whatever order the file
    /// happens to hold — "longest wins" would otherwise still leave the result
    /// depending on storage order, which the issue forbids.
    ///
    /// ### Idempotence
    ///
    /// A variant that would match **inside any enabled canonical term** is dropped,
    /// with one exception: a variant that covers the whole of **its own** term. That
    /// is `ampli` → `Ampli`, which re-matches on a second application and emits the
    /// same `Ampli` — a fixed point, not a cycle, and the one shape that lets a
    /// case-insensitive matcher fix a proper noun the engine wrote in lowercase.
    ///
    /// Every other overlap is a cycle waiting to run: `東京` → `東京都` grows the text
    /// on every pass, and `foo` → `bar` beside `bar` → `foo` flips it. With those
    /// dropped, the image of the map meets its domain only at fixed points, so a
    /// second application changes nothing.
    ///
    /// **What these filters do not cover** is a needle that straddles the join
    /// between an emitted term and the text that follows it — `foo bar` appearing
    /// only once `foo` has replaced `fuu`. No inspection of the rules in isolation
    /// finds it, in any script. `outcome` closes it by scanning to a fixed point;
    /// see the reasoning there.
    static func rules(from entries: [VocabularyEntry]) -> [Rule] {
        let enabled = entries.filter { $0.isEnabled && $0.isValid }
        guard !enabled.isEmpty else { return [] }

        var candidates: [Rule] = []
        for entry in enabled {
            for variant in entry.variants {
                let needle = Array(variant).map { $0.lowercased() }
                guard !needle.isEmpty else { continue }
                candidates.append(Rule(
                    needle: needle,
                    replacement: entry.term,
                    owner: entry.id,
                    needsLeadingBoundary: !isNonSpacedScript(variant.first),
                    needsTrailingBoundary: !isNonSpacedScript(variant.last)
                ))
            }
        }
        guard !candidates.isEmpty else { return [] }

        candidates.sort {
            if $0.needle.count != $1.needle.count { return $0.needle.count > $1.needle.count }
            let left = $0.needle.joined(), right = $1.needle.joined()
            if left != right { return left < right }
            return $0.replacement < $1.replacement
        }

        // The two filters that make the pass idempotent, in the order that keeps
        // them cheap: drop a needle already claimed, then drop one that lives inside
        // a term this pass can emit. An entry with no variants emits nothing (#819:
        // a term saved to watch), so its term cannot start a cycle and must not drop
        // another entry's variant that happens to sit inside it.
        let terms = enabled.filter(\.hasEffect).map(ResolvedTerm.init)
        var claimed = Set<String>()
        var rules: [Rule] = []
        for rule in candidates {
            guard claimed.insert(rule.needle.joined()).inserted else { continue }
            let cycles = terms.contains { term in
                guard occurs(rule, in: term.characters, lowered: term.lowered) else { return false }
                let coversItsOwnTerm = term.id == rule.owner && term.lowered.count == rule.needle.count
                return !coversItsOwnTerm
            }
            guard !cycles else { continue }
            rules.append(rule)
        }
        return rules
    }

    // MARK: - The scan

    /// One left-to-right pass. On a hit the canonical term is emitted and the cursor
    /// advances **past the variant**, so text this pass wrote is never re-examined
    /// by it.
    ///
    /// - Parameter written: the ranges of `text` an earlier scan wrote, carried over to the
    ///   output wherever this scan copies them.
    private static func apply(_ text: String, rules: [Rule], written: [Range<Int>]) -> Outcome {
        let characters = Array(text)
        let lowered = characters.map { $0.lowercased() }

        // Bucketed on the first lowercased character so a transcript is not walked
        // once per rule. With 200 entries this is the difference between a few
        // thousand comparisons and a few hundred thousand.
        var buckets: [String: [Rule]] = [:]
        for rule in rules {
            buckets[rule.needle[0], default: []].append(rule)
        }

        var output = String()
        output.reserveCapacity(text.count)
        var replacements = 0
        var index = 0
        var inputOffset = 0
        var remaining = written[...]
        var ranges: [Range<Int>] = []
        func append(_ piece: String, isWritten: Bool) {
            let start = output.utf8.count
            output.append(piece)
            guard isWritten else { return }
            if let last = ranges.last, last.upperBound == start {
                ranges[ranges.count - 1] = last.lowerBound..<output.utf8.count
            } else {
                ranges.append(start..<output.utf8.count)
            }
        }
        while index < characters.count {
            var matched = false
            if let bucket = buckets[lowered[index]] {
                for rule in bucket where matches(rule, in: characters, lowered: lowered, at: index) {
                    append(rule.replacement, isWritten: true)
                    inputOffset += characters[index..<(index + rule.needle.count)].reduce(0) { $0 + $1.utf8.count }
                    index += rule.needle.count
                    replacements += 1
                    matched = true
                    break
                }
            }
            if !matched {
                let piece = String(characters[index])
                while let first = remaining.first, first.upperBound <= inputOffset { remaining.removeFirst() }
                let end = inputOffset + piece.utf8.count
                append(piece, isWritten: remaining.first.map { $0.lowerBound < end } ?? false)
                inputOffset = end
                index += 1
            }
        }
        return Outcome(text: output, replacements: replacements, writtenRanges: ranges)
    }

    /// Whether `rule` matches at `index`, boundaries included.
    private static func matches(_ rule: Rule,
                                in characters: [Character],
                                lowered: [String],
                                at index: Int) -> Bool {
        let end = index + rule.needle.count
        guard end <= lowered.count else { return false }
        for offset in 0..<rule.needle.count where lowered[index + offset] != rule.needle[offset] {
            return false
        }
        if rule.needsLeadingBoundary, index > 0, isWordCharacter(characters[index - 1]) {
            return false
        }
        if rule.needsTrailingBoundary, end < characters.count, isWordCharacter(characters[end]) {
            return false
        }
        return true
    }

    /// The rule-build helper: does this needle occur anywhere in a canonical term.
    /// Boundaries are applied exactly as the scan applies them, so the filter and
    /// the scan cannot disagree about what "matches" means.
    private static func occurs(_ rule: Rule,
                               in characters: [Character],
                               lowered: [String]) -> Bool {
        guard rule.needle.count <= lowered.count else { return false }
        for start in 0...(lowered.count - rule.needle.count)
        where matches(rule, in: characters, lowered: lowered, at: start) {
            return true
        }
        return false
    }

    // MARK: - Script rules

    /// A word character for boundary purposes: what `\b` sits between.
    ///
    /// Letters and digits only. An apostrophe is deliberately not one, so a French
    /// `l'ampli` offers a boundary before `ampli`.
    static func isWordCharacter(_ character: Character) -> Bool {
        character.isLetter || character.isNumber
    }

    /// Whether a character belongs to a script that does not separate words with
    /// spaces, and therefore cannot be asked for a word boundary (#80 matching
    /// rules).
    ///
    /// Hiragana, Katakana, CJK Unified (with its first extension and the
    /// compatibility block), Hangul and Thai. Judged on the first Unicode scalar,
    /// which for these scripts is the character: none of them compose graphemes from
    /// a base in another script.
    static func isNonSpacedScript(_ character: Character?) -> Bool {
        guard let scalar = character?.unicodeScalars.first else { return false }
        switch scalar.value {
        case 0x3040...0x309F,               // Hiragana
             0x30A0...0x30FF,               // Katakana
             0x31F0...0x31FF,               // Katakana phonetic extensions
             0xFF66...0xFF9D,               // Halfwidth katakana
             0x3400...0x4DBF,               // CJK Unified Ideographs Extension A
             0x4E00...0x9FFF,               // CJK Unified Ideographs
             0xF900...0xFAFF,               // CJK Compatibility Ideographs
             0x20000...0x2A6DF,             // CJK Unified Ideographs Extension B
             0x1100...0x11FF,               // Hangul Jamo
             0x3130...0x318F,               // Hangul Compatibility Jamo
             0xAC00...0xD7AF,               // Hangul Syllables
             0x0E00...0x0E7F:               // Thai
            return true
        default:
            return false
        }
    }
}
