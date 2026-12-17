// DictusCore/Sources/DictusCore/TextCorrection/LearnedWordReview.swift
// The « Mots appris » screen's list: its order, and which words look like typos (#820).
import Foundation

/// The learned words as the « Mots appris » screen shows them (#820): the doubtful ones
/// first, each with the common word it is near, then all the others, alphabetically.
///
/// WHY the screen needs doubts at all: a learned word is immune from autocorrect (ADR
/// 0004), and one refusal is enough to learn a word (#872), so a typo kept once by
/// mistake (« maeche ») is never corrected again. Its only exit used to be resetting the
/// whole dictionary. The screen lets the user delete it alone, and this type points at
/// the words worth a look. It only points: nothing here deletes anything.
///
/// Since #1297 the keyboard reads the same rule, through `nearWord(for:written:lexicon:)`,
/// for the words learned by repetition alone: it offers the common word in the bar
/// (`LearnedWordDoubts`). One rule, so the screen and the keyboard never disagree.
///
/// ### The rule (measured for #820, the table is in the PR)
///
/// A word is doubtful when it is **one change** from one of the `commonWordCount` most
/// common words of the keyboard's language, or **two changes** once it has
/// `twoChangesFromLength` letters. A change is a letter added, removed or replaced, or two
/// neighbouring letters swapped (`pourquio` → `pourquoi`). Compared case- and
/// accent-folded, apostrophes left out (`aujourdui` → `aujourd'hui`). The word shown is
/// the nearest, then the most common (`maeche` → `marche` before `manche`).
///
/// It is never doubtful when:
/// - **it is written with a capital past its first letter** (`casing(of:)`): a name or a
///   brand the user writes that way (« XCode », « WisprFlow », « SNCF »), which sits
///   next to ordinary words by chance (code);
/// - **a shipped dictionary knows it** (any of the four languages): the user meant a real
///   word, whatever it is close to (« mdr », « slay »);
/// - **it has fewer than `minimumLength` letters**: a short word has too many neighbours
///   (« jira » is one change from « ira », « pivi » from « pipi »).
///
/// WHY a first capital alone does not make a name: a host field capitalises its first
/// word, so a typo learned there is stored with a capital (« Maeche », measured on the
/// simulator for #820: refused in a new reminder, it left the doubts). `casing(of:)`
/// cannot tell that capital from a name's. Checking it costs names that sit one change
/// from a common word: 4 of 70 common first names (Océane → océan, Rayan → rayon,
/// Ilyes → îles, Soline → solide) and 3 of 50 brands (Bouygues, Airtable, Zapier). They
/// are only shown, and the user keeps them.
///
/// WHY one change and not two below eight letters: « troce » was meant as « trouve »,
/// which is two changes away, but allowing two on short words brings in « grokbot » →
/// robot, « titus » → tous, « figma » → film. One change gives « trace », a common word
/// one change away: the doubt is real, and the user is the one who decides.
///
/// WHY the 5,000 most common words and not the whole list: the list ends in rare words
/// (« rictus », « lynx »), and a learned word near a rare word is far more often a name
/// or jargon than a typo of it.
public enum LearnedWordReview {

    /// Fewer letters than this and a word is never doubtful.
    static let minimumLength = 5

    /// From this many letters, a word may be two changes from a common word.
    static let twoChangesFromLength = 8

    /// How many of the keyboard language's words count as common.
    static let commonWordCount = 5_000

    /// One learned word as the screen shows it.
    public struct Entry: Equatable, Identifiable, Sendable {
        /// The key `UserDictionary` stores it under, lowercase. What `forget(_:)` takes.
        public let word: String
        /// How the user writes it (`UserDictionary.casing(of:)`), or `word` when unknown.
        public let written: String
        /// How many times it was used, as the store counts.
        public let uses: Int
        /// The common word it is near, when it is doubtful.
        public let nearWord: String?

        public var id: String { word }
        public var isDoubtful: Bool { nearWord != nil }

        public init(word: String, written: String, uses: Int, nearWord: String?) {
            self.word = word
            self.written = written
            self.uses = uses
            self.nearWord = nearWord
        }
    }

    /// The words the rule compares against: the common words of the keyboard's language,
    /// and every word a shipped dictionary knows.
    public struct Lexicon: Sendable {

        /// The common words by folded length, so a word is compared only with those a
        /// change or two can reach.
        let candidatesByLength: [Int: [CommonWord]]

        /// Every known word, folded.
        let known: Set<String>

        private init(candidatesByLength: [Int: [CommonWord]], known: Set<String>) {
            self.candidatesByLength = candidatesByLength
            self.known = known
        }

        /// The same common words, knowing `foldedWords` too (`folded`). What lets the
        /// keyboard ask about a few words without holding every shipped list (#1297).
        func knowing(_ foldedWords: Set<String>) -> Lexicon {
            Lexicon(candidatesByLength: candidatesByLength, known: known.union(foldedWords))
        }

        /// - Parameters:
        ///   - commonWords: the keyboard language's words with their counts, in any
        ///     order; the `commonWordCount` most frequent are kept.
        ///   - knownWords: every word a shipped dictionary has, in any language.
        public init(commonWords: [(String, Int)], knownWords: some Sequence<String>) {
            var byLength: [Int: [CommonWord]] = [:]
            for (word, count) in commonWords.sorted(by: Self.mostCommonFirst).prefix(LearnedWordReview.commonWordCount) {
                let folded = LearnedWordReview.foldedScalars(word)
                // Elisions (« l' », « qu' ») and two-letter words are no one's typo target.
                guard folded.count >= 3 else { continue }
                byLength[folded.count, default: []].append(
                    CommonWord(folded: folded, letters: LearnedWordReview.letterMask(folded), word: word, count: count)
                )
            }
            candidatesByLength = byLength
            known = Set(knownWords.map { LearnedWordReview.folded($0) })
        }

        /// From the shipped `<language>_frequency.json` files (`{"word": count}`): every
        /// file for what is known, the keyboard language's for what is common. Nil when
        /// that file cannot be read. The French slang the keyboard keeps without a list
        /// entry (`FrenchEverydayWords.slang`, « kiffe », « chelou ») is known too.
        public init?(frequencyFiles: [Data], activeLanguageFile: Data) {
            guard let active = Self.counts(in: activeLanguageFile) else { return nil }
            var known = Array(FrenchEverydayWords.slang)
            for file in frequencyFiles {
                if let counts = Self.counts(in: file) { known.append(contentsOf: counts.keys) }
            }
            self.init(commonWords: active.map { ($0.key, $0.value) }, knownWords: known)
        }

        /// The common word nearest to `word`, under the type's rule, or nil.
        func nearestCommonWord(to word: String) -> String? {
            let folded = LearnedWordReview.foldedScalars(word)
            guard folded.count >= LearnedWordReview.minimumLength else { return nil }
            guard !known.contains(LearnedWordReview.folded(word)) else { return nil }
            let allowed = folded.count >= LearnedWordReview.twoChangesFromLength ? 2 : 1
            let letters = LearnedWordReview.letterMask(folded)
            var rows = LearnedWordReview.Rows(width: folded.count + allowed + 1)

            var best: (distance: Int, candidate: CommonWord)?
            for length in (folded.count - allowed)...(folded.count + allowed) {
                for candidate in candidatesByLength[length] ?? [] {
                    // A change alters which letters a word holds by two at most, so words
                    // whose letters differ by more cannot be near: most are dropped here,
                    // before any alignment.
                    guard (letters ^ candidate.letters).nonzeroBitCount <= 2 * allowed else { continue }
                    let distance = LearnedWordReview.changes(candidate.folded, folded, atMost: allowed, rows: &rows)
                    guard distance <= allowed else { continue }
                    if let current = best, !Self.isNearer(distance, candidate, than: current) { continue }
                    best = (distance, candidate)
                }
            }
            return best?.candidate.word
        }

        /// Fewer changes first, then the more common, then the word itself, so the answer
        /// never depends on the order the file listed its words in.
        private static func isNearer(_ distance: Int, _ candidate: CommonWord, than current: (distance: Int, candidate: CommonWord)) -> Bool {
            if distance != current.distance { return distance < current.distance }
            if candidate.count != current.candidate.count { return candidate.count > current.candidate.count }
            return candidate.word < current.candidate.word
        }

        private static func mostCommonFirst(_ lhs: (String, Int), _ rhs: (String, Int)) -> Bool {
            lhs.1 != rhs.1 ? lhs.1 > rhs.1 : lhs.0 < rhs.0
        }

        /// `JSONSerialization`, as `FrequencyDictionary` parses the same files (#555).
        private static func counts(in data: Data) -> [String: Int]? {
            autoreleasepool { (try? JSONSerialization.jsonObject(with: data)) as? [String: Int] }
        }
    }

    /// A common word of a `Lexicon`, folded for comparison, with its spelling and its count.
    struct CommonWord: Sendable {
        let folded: [UInt32]
        let letters: UInt64
        let word: String
        let count: Int
    }

    /// The screen's list for `learned` (`UserDictionary.allLearnedWords`): the doubtful
    /// words first, then the others, each group in alphabetical order of how the word is
    /// written, accents and case aside. Without a lexicon (the files could not be read),
    /// nothing is doubtful and the list is only alphabetical.
    public static func entries(
        learned: [String: Int],
        casing: (String) -> String?,
        lexicon: Lexicon?
    ) -> [Entry] {
        let entries = learned.map { word, uses in
            let written = casing(word) ?? word
            return Entry(word: word, written: written, uses: uses, nearWord: nearWord(for: word, written: written, lexicon: lexicon))
        }
        return entries.sorted(by: shownFirst)
    }

    /// The common word the learned word `word`, written `written`, is near, or nil: the
    /// type's rule, for one word. The screen asks it for every word, and the keyboard for
    /// the words learned by repetition (`LearnedWordDoubts`, #1297), so the two never
    /// disagree.
    static func nearWord(for word: String, written: String, lexicon: Lexicon?) -> String? {
        let isName = written.dropFirst().contains(where: \.isUppercase)
        return isName ? nil : lexicon?.nearestCommonWord(to: word)
    }

    /// Doubtful first, then by the folded written form, then the written form, then the
    /// key: a total order, so the list never depends on the store's hash order.
    private static func shownFirst(_ lhs: Entry, _ rhs: Entry) -> Bool {
        if lhs.isDoubtful != rhs.isDoubtful { return lhs.isDoubtful }
        let lhsFolded = folded(lhs.written), rhsFolded = folded(rhs.written)
        if lhsFolded != rhsFolded { return lhsFolded < rhsFolded }
        if lhs.written != rhs.written { return lhs.written < rhs.written }
        return lhs.word < rhs.word
    }

    // MARK: - Comparing spellings

    /// Case and accents folded, apostrophes left out: « Aujourd'hui » is « aujourdhui ».
    static func folded(_ word: String) -> String {
        SpellingSimilarity.fold(word).filter { $0 != "'" && $0 != "\u{2019}" }
    }

    static func foldedScalars(_ word: String) -> [UInt32] {
        folded(word).unicodeScalars.map(\.value)
    }

    /// Which letters a word holds, one bit per letter (modulo 64, which only merges
    /// letters, so two words never look further apart than they are).
    static func letterMask(_ scalars: [UInt32]) -> UInt64 {
        scalars.reduce(UInt64(0)) { $0 | (1 << UInt64($1 % 64)) }
    }

    /// The three rows `changes` works in, allocated once per learned word rather than
    /// once per comparison: a thousand words meet a few million candidates.
    struct Rows {
        var beforePrevious: [Int]
        var previous: [Int]
        var current: [Int]

        init(width: Int) {
            beforePrevious = [Int](repeating: 0, count: width)
            previous = beforePrevious
            current = beforePrevious
        }
    }

    /// `changes(_:_:atMost:rows:)` with rows of its own.
    static func changes(_ left: [UInt32], _ right: [UInt32], atMost limit: Int) -> Int {
        var rows = Rows(width: right.count + 1)
        return changes(left, right, atMost: limit, rows: &rows)
    }

    /// The changes from `left` to `right`, giving up past `limit` (the answer is then
    /// `limit + 1`): letters added, removed or replaced, and two neighbouring letters
    /// swapped, which counts once (optimal string alignment). The swap is what
    /// `SpellingSimilarity.editDistance` does not count, and what a fast thumb does.
    /// `rows` must be at least `right.count + 1` wide.
    static func changes(_ left: [UInt32], _ right: [UInt32], atMost limit: Int, rows: inout Rows) -> Int {
        guard abs(left.count - right.count) <= limit else { return limit + 1 }
        if left.isEmpty || right.isEmpty { return max(left.count, right.count) }
        // Three rows: the one before last is what a swap reads.
        for j in 0...right.count { rows.previous[j] = j }
        for i in 1...left.count {
            rows.current[0] = i
            var rowMinimum = i
            for j in 1...right.count {
                let cost = left[i - 1] == right[j - 1] ? 0 : 1
                var value = min(rows.previous[j] + 1, rows.current[j - 1] + 1, rows.previous[j - 1] + cost)
                if i > 1, j > 1, left[i - 1] == right[j - 2], left[i - 2] == right[j - 1] {
                    value = min(value, rows.beforePrevious[j - 2] + 1)
                }
                rows.current[j] = value
                rowMinimum = min(rowMinimum, value)
            }
            if rowMinimum > limit { return limit + 1 }
            swap(&rows.beforePrevious, &rows.previous)
            swap(&rows.previous, &rows.current)
        }
        return min(rows.previous[right.count], limit + 1)
    }
}
