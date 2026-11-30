// DictusCore/Sources/DictusCore/TextCorrection/FrenchEverydayWords.swift
//
// Everyday French the keyboard's list lacks (#1078). « Je kiffe » became « Je livre » on
// Pierre's phone: `kiffe` is not in `fr_frequency.json` (Lexique 3.83 has no form of
// `kiffer`), so the trie took the nearest frequent word, three keys away (cost 1.26).
import Foundation

/// What a French keyboard does with a word its own list lacks, before and after the trie.
///
/// Two rules, both behind the Experiments switch « Mots familiers en français »:
/// - **Slang the list lacks is kept** (`slang`).
/// - **A far-fetched correction is only offered.** An unknown word of `minimumLength`
///   letters or more is not replaced on space by a trie candidate that costs
///   `maximumCost` or more to reach: the candidate goes to the bar as a suggestion and the
///   typed word stays. Hex never gets there: its dictionary path replaces a word only with
///   a guess one edit away (`singleEditKeyboardCost`) at a cost of at most 1.35
///   (github.com/anomalyco/hex, `dev` at 974092ef, MIT,
///   `ios/HEXShared/FullKeyboard/Autocorrect/AutocorrectEngine.swift:1128-1144`), while the
///   Dictus trie reaches several edits away.
public enum FrenchEverydayWords {

    /// Fewest letters an unknown word needs before a dear correction is refused. Shorter
    /// words are left to the trie as they are: a short typo is often several keys off its
    /// word, and a short word has few neighbours to confuse it with.
    public static let minimumLength = 5

    /// The trie cost (`CorrectionCandidate.cost`) from which a correction of an unknown word
    /// of `minimumLength` letters or more is only offered. Set on the #954 bench's French
    /// runs and the DEBUG journal of their trie candidates (#1078 PR): every typo those runs
    /// fix costs less, and `kiffe` → `livre` costs 1.26.
    public static let maximumCost = 1.2

    /// Slang the French list (`fr_frequency.json`, Lexique 3.83) lacks, lowercase.
    ///
    /// Source: HermitDave FrequencyWords, 2018 French list (`content/2018/fr/fr_full.txt`,
    /// OpenSubtitles 2018, github.com/hermitdave/FrequencyWords at 525f9b56, content under
    /// CC BY-SA 4.0, https://creativecommons.org/licenses/by-sa/4.0/). Selection: the words
    /// the issue names and those of the same register, missing from the list; every form of
    /// `kiffer` the list counts (the issue names them all), and the other words' forms
    /// counted 20 times or more (count in the comment).
    public static let slang: Set<String> = [
        // kiffer
        "kiffe", "kiffes", "kiffer", "kiff", "kiffent", "kiffé", "kiffais", "kiffait",
        "kiffant", "kiffez", "kifferais", "kiffaient", "kifferai", "kiffera", "kifferaient",
        "kifferait", "kiffée", "kiffante", "kiffons",
        "chelou", "chelous",    // 359, 49
        "relou", "relous",      // 199, 27
        "wesh",                 // 86
        "galérer", "galéré", "galérait", "galèrent", // 100, 124, 20, 20
        "teuf", "teufs",        // 491, 33
        "fringues"              // 3506
    ]

    /// Whether the rule keeps `word` as typed: the switch on, French, and a word of `slang`
    /// (its part after an apostrophe, `j'kiffe` reading `kiffe`).
    public static func keeps(_ word: String, language: SupportedLanguage?, switchOn: Bool) -> Bool {
        guard switchOn, language == .french else { return false }
        let lowered = word.lowercased()
        let part = lowered.lastIndex(of: "'").map { String(lowered[lowered.index(after: $0)...]) } ?? lowered
        return slang.contains(part)
    }

    /// Whether the bilingual check must take `word` as French and keep it (#1078): the switch
    /// on, French one of the pair, and a word of `slang`. Without this, the French list lacks
    /// it, the window votes English, and English rewrites it (`kiffez` → `coffee`, `relou` →
    /// `reply`, `wesh` → `west`). Hex's own lists count as words of their language the same
    /// way, so its partner fallback leaves them alone (`knowsAsTyped`,
    /// `ios/HEXShared/FullKeyboard/Autocorrect/AutocorrectEngine.swift:980-985`, `dev` at 974092ef).
    public static func keepsInPair(
        _ word: String, primary: SupportedLanguage, secondary: SupportedLanguage, switchOn: Bool
    ) -> Bool {
        (primary == .french || secondary == .french) && keeps(word, language: .french, switchOn: switchOn)
    }

    /// The window vote of a word `keepsInPair` takes as French: the most one word may vote
    /// (`WordLanguageVote.clip`), toward French. nil for any other word, which votes as before.
    public static func bilingualVote(
        for word: String, primary: SupportedLanguage, secondary: SupportedLanguage, switchOn: Bool
    ) -> Double? {
        guard keepsInPair(word, primary: primary, secondary: secondary, switchOn: switchOn) else { return nil }
        return primary == .french ? WordLanguageVote.clip : -WordLanguageVote.clip
    }

    /// Whether the trie may replace the unknown `word` (lowercase, no apostrophe prefix) by a
    /// candidate costing `cost`: always with the switch off or outside French, otherwise
    /// only when the word is shorter than `minimumLength` or the cost below `maximumCost`.
    public static func allowsReplacement(
        of word: String, cost: Double, language: SupportedLanguage?, switchOn: Bool
    ) -> Bool {
        guard switchOn, language == .french else { return true }
        return word.count < minimumLength || cost < maximumCost
    }

    /// `decision` with a replacement the rule refuses turned into a suggestion: the typed
    /// word stays, its candidates are offered. `candidates` are those the decision ranked.
    public static func applied(
        to decision: CorrectionRanking.Decision, candidates: [CorrectionCandidate], word: String,
        language: SupportedLanguage?, switchOn: Bool
    ) -> CorrectionRanking.Decision {
        guard let replacement = decision.replacement,
              let cost = candidates.first(where: { $0.word == replacement })?.cost,
              !allowsReplacement(of: word, cost: cost, language: language, switchOn: switchOn)
        else { return decision }
        return CorrectionRanking.Decision(replacement: nil, ranked: decision.ranked)
    }
}
