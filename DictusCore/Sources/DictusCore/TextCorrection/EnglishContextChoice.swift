// DictusCore/Sources/DictusCore/TextCorrection/EnglishContextChoice.swift
//
// English words the context decides (#1104): `its` or `it's`, `id` or `I'd`, `well` or
// `we'll`, chosen with the English typing model's word pairs (`en.hextm`), on the space bar
// from the word before, and once the next word is typed, by revising the word before.
//
// Ported from Hex (github.com/anomalyco/hex, branch `dev` at 2f8c3b70, MIT, Copyright (c)
// 2026 Christopher Langton), `ios/HEXShared/FullKeyboard/Autocorrect/AutocorrectEngine.swift`:
// `contextGroups` and `contractionWords` (:1266-1286), the margins and costs (:1288-1303),
// `contextCost` (:1311-1331), `contextChoice` (:1336-1355), `matchContextCase` (:1359-1363)
// and `revision(of:before:next:)` (:1368-1383); `previousWord` from
// `AutocorrectEngine+Distance.swift:86-96`, `withoutAddedCapitals` from
// `AutocorrectEngine.swift:1171-1175`, and `wont` -> `won't` from Hex's table of sure fixes
// (`AutocorrectEngine+Dictionaries.swift:44`). The offline estimate is
// `docs/research/1101-english-autocorrect/context_choice.py`.
import Foundation

/// Hex's context choice for English, over a typing model's word pairs.
///
/// WHY the word pairs and not a list per word: `ContextualContraction` (#995) names, by
/// hand, the words after which `ill` is `I'll` or before which `its` is `it's`. A pair model
/// knows every word: "yes id" is "yes I'd" because P(would | i) · P(i | yes) beats P(id | yes)
/// by more than the margin, "the id" stays because P(id | the) wins. One rule for every group.
public enum EnglishContextChoice {
    // MARK: - Groups (Hex AutocorrectEngine.swift:1266-1286)

    /// The same letters with and without an apostrophe. Hex's other groups (`your`/`you're`,
    /// `there`/`their`/`they're`, `then`/`than`) change letters and are left out (#1104).
    /// `were`/`we're` is not one: the pairs cannot tell them apart (Hex, :1263-1265).
    public static let groups: [[String]] = [
        ["id", "I'd"], ["ill", "I'll"], ["hell", "he'll"], ["shell", "she'll"],
        ["wed", "we'd"], ["lets", "let's"], ["well", "we'll"], ["its", "it's"]
    ]

    /// The model's pairs barely spell contractions (its books split "I'd" into "I" and
    /// "'d"), so a contraction is scored as the words it stands for.
    static let contractionWords: [String: [[String]]] = [
        "i'd": [["i", "would"], ["i", "had"]], "i'll": [["i", "will"]], "he'll": [["he", "will"]],
        "she'll": [["she", "will"]], "we'd": [["we", "would"], ["we", "had"]], "let's": [["let", "us"]],
        "we'll": [["we", "will"]], "it's": [["it", "is"], ["it", "has"]]
    ]

    private static let groupOf: [String: [String]] = {
        var out: [String: [String]] = [:]
        for group in groups { for word in group { out[word.lowercased()] = group } }
        return out
    }()

    // MARK: - Margins and costs (Hex AutocorrectEngine.swift:1288-1303)

    /// Nats the better word must win by: with the word before only, and once the next word
    /// is known too. Hex tuned them on Tatoeba sentences outside its benchmark's held-out ones.
    static let margin = (previous: 3.0, next: 1.5)
    /// The same when the letters change too. No group of `groups` has one today; kept so the
    /// rule reads as Hex's.
    static let letterMargin = (previous: 6.0, next: 3.0)
    /// -ln P of a word the model lacks.
    static let unknownCost = 15.0
    /// How much likelier a sentence starts with a contraction's pronoun than the word list
    /// alone says: the pairs have no sentence starts.
    static let sentenceStart = 3.0
    /// A next word that never follows "will", "would", "had" or "us" in the pairs is evidence
    /// against the contraction ("till hell freezes", not "till he'll freezes").
    static let missingFollower = 5.0
    static let richFollowers: Set<String> = ["will", "would", "had", "us"]

    // MARK: - Sure fixes (Hex AutocorrectEngine+Dictionaries.swift:44)

    /// Contractions typed without their apostrophe whose spelling is a word too rare to be
    /// meant (`wont`, "a habit"), written on space whatever the context. Lowercase.
    static let sureFixes: [String: String] = ["wont": "won't"]

    // MARK: - On the space bar

    /// When the choice acts: its Experiments switch (`KeyboardFeatureSettings
    /// .isEnglishContractionsEffective`), and whether the field capitalises
    /// (`autocapitalizationType != .none`).
    public struct Conditions: Equatable, Sendable {
        public var switchOn: Bool
        public var hostAddsCapitals: Bool

        public init(switchOn: Bool, hostAddsCapitals: Bool) {
            self.switchOn = switchOn
            self.hostAddsCapitals = hostAddsCapitals
        }

        /// The switch off: nothing changes.
        public static let off = Conditions(switchOn: false, hostAddsCapitals: true)
    }

    /// What the keyboard knows when it asks: the language the words were decided in (anything
    /// but English changes nothing), the switch and the field, the English typing model
    /// (`en.hextm`; nil, only the sure fixes apply), and whether it may change a word
    /// (lowercase): never a word the user taught (ADR 0004), nor one of their contacts or
    /// shortcuts.
    public struct Scope {
        public let language: SupportedLanguage?
        public let conditions: Conditions
        public let model: SpatialDecoderModel?
        public let mayChange: (String) -> Bool

        public init(language: SupportedLanguage?, conditions: Conditions, model: SpatialDecoderModel?,
                    mayChange: @escaping (String) -> Bool) {
            self.language = language
            self.conditions = conditions
            self.model = model
            self.mayChange = mayChange
        }

        /// The English model, when the choice acts at all.
        var englishModel: SpatialDecoderModel? {
            guard conditions.switchOn, language == .english, let model,
                  model.language == SupportedLanguage.english.rawValue else { return nil }
            return model
        }
    }

    /// `proposal`, what the engine decided for `word` on the space bar, with the choice applied
    /// where the engine keeps the word: `wont` -> `won't`, and the word of a group the word
    /// before makes clearly likelier (Hex's `contextChoice` with no next word,
    /// `AutocorrectEngine.swift:1066-1074`). `proposal` itself otherwise.
    ///
    /// WHY after the engine, and only on a word it keeps: every branch develop has, the
    /// language overrides and `ContextualContraction` among them, decides first and as before.
    /// What changes is a word develop writes as typed, nothing else.
    ///
    /// `context` is the document before the cursor, ending with `word`.
    public static func applied(
        to proposal: CorrectionProposal?,
        typed word: String,
        context: String,
        isAtSentenceStart: Bool,
        scope: Scope
    ) -> CorrectionProposal? {
        let conditions = scope.conditions
        guard conditions.switchOn, scope.language == .english, proposal?.autocorrection == nil,
              !word.contains("'"), !word.contains("\u{2019}"), scope.mayChange(word.lowercased()) else { return proposal }
        let chosen: String?
        if let fix = sureFix(for: word) {
            chosen = fix
        } else if isGroupWord(word), !isAllCaps(word), let model = scope.englishModel {
            chosen = choice(for: word, previous: previousWord(before: context, token: word), next: nil,
                            startsSentence: isAtSentenceStart, model: model)
        } else {
            chosen = nil
        }
        guard let chosen, let written = written(chosen, typed: word, hostAddsCapitals: conditions.hostAddsCapitals)
        else { return proposal }
        return .autocorrect(written, alternatives: [])
    }

    // MARK: - Choice

    /// Whether `word` (any case) belongs to a group: the space bar's choice may change it.
    public static func isGroupWord(_ word: String) -> Bool {
        groupOf[word.lowercased()] != nil
    }

    /// The word of `word`'s group the words around it make clearly likelier, cased as Hex
    /// cases it (`matchContextCase`: "Its" -> "It's", "id" -> "I'd"), or nil to keep `word`.
    /// `previous` and `next` are the words before and after, lowercase, nil when there is
    /// none (`next` is nil on the space that ends `word`). `startsSentence`: `word` opens a
    /// sentence. `model` must be the English one.
    public static func choice(
        for word: String, previous: String?, next: String?, startsSentence: Bool, model: SpatialDecoderModel
    ) -> String? {
        let lower = word.lowercased()
        guard let group = groupOf[lower] else { return nil }
        let own = cost(of: lower, previous: previous, next: next, startsSentence: startsSentence, model: model)
        var best: (word: String, cost: Double)?
        for other in group where other.lowercased() != lower {
            let c = cost(of: other.lowercased(), previous: previous, next: next, startsSentence: startsSentence, model: model)
            if c < best?.cost ?? .infinity { best = (other, c) }
        }
        guard let best else { return nil }
        let sameLetters = best.word.replacingOccurrences(of: "'", with: "").lowercased() == lower.replacingOccurrences(of: "'", with: "")
        let margins = sameLetters ? margin : letterMargin
        guard own - best.cost >= (next == nil ? margins.previous : margins.next) else { return nil }
        return matchContextCase(of: word, onto: best.word)
    }

    /// -ln P(`word` | `previous`) + -ln P(`next` | `word`) by the model's pairs, a contraction
    /// as its words ("I'd like" as "I would like"). Hex's `contextCost`.
    static func cost(
        of word: String, previous: String?, next: String?, startsSentence: Bool, model: SpatialDecoderModel
    ) -> Double {
        let expanded = contractionWords[word]
        var best = Double.infinity
        for words in expanded ?? [[word]] {
            var cost = model.cost(of: words[0], after: previous) ?? unknownCost
            for k in words.indices.dropFirst() { cost += model.cost(of: words[k], after: words[k - 1]) ?? unknownCost }
            if let next {
                let last = words[words.count - 1]
                cost += model.cost(of: next, after: last) ?? unknownCost
                if richFollowers.contains(last), !model.hasPair(last, next) { cost += missingFollower }
            }
            best = min(best, cost)
        }
        return expanded != nil && startsSentence ? best - sentenceStart : best
    }

    /// `target` cased as `word` reads: a capital first letter carries over (a sentence's
    /// start), except the "I" of "I'd" or "I'll", which keeps its own.
    static func matchContextCase(of word: String, onto target: String) -> String {
        let startsWithI = word.hasPrefix("I'") && word.dropFirst(2).allSatisfy(\.isLowercase)
        guard let first = word.first, first.isUppercase, !startsWithI, let t = target.first else { return target }
        return t.uppercased() + target.dropFirst()
    }

    /// `fix` as the space bar writes it in place of `typed`: in a field that adds no
    /// capitals (`autocapitalizationType == .none`), a capital `typed` lacks comes off, so
    /// "id" becomes "i'd" there (Hex's `withoutAddedCapitals`). Nil when that leaves `typed`.
    public static func written(_ fix: String, typed: String, hostAddsCapitals: Bool) -> String? {
        guard !hostAddsCapitals, !typed.contains(where: \.isUppercase) else { return fix == typed ? nil : fix }
        let lowered = fix.lowercased()
        return lowered == typed ? nil : lowered
    }

    /// The sure fix for `word` (`wont` -> `won't`), with `word`'s first capital, or nil. A word
    /// typed in capitals is left alone.
    public static func sureFix(for word: String) -> String? {
        guard let fix = sureFixes[word.lowercased()], !isAllCaps(word) else { return nil }
        guard word.first?.isUppercase == true, let first = fix.first else { return fix }
        return first.uppercased() + fix.dropFirst()
    }

    /// The word right before `token` at the end of `before`, separated from it by spaces
    /// only, lowercase, its curly apostrophe read as straight; nil after punctuation or at
    /// the start. Hex's `previousWord`.
    public static func previousWord(before: String, token: String) -> String? {
        var rest = before.hasSuffix(token) ? before.dropLast(token.count) : Substring(before)
        guard rest.last == " " else { return nil }
        while rest.last == " " { rest = rest.dropLast() }
        var word = ""
        while let c = rest.last, c.isLetter || c == "'" || c == "\u{2019}" {
            word.insert(c == "\u{2019}" ? "'" : c, at: word.startIndex)
            rest = rest.dropLast()
        }
        return word.isEmpty ? nil : word.lowercased()
    }

    static func isAllCaps(_ word: String) -> Bool {
        word == word.uppercased() && word != word.lowercased()
    }

    // MARK: - Revision (Hex AutocorrectEngine.swift:1368-1383)

    /// The word before the one being committed, revised now that the next word follows it:
    /// "well see" becomes "we'll see", as Apple's keyboard decides at the next word.
    public struct Revision: Equatable, Sendable {
        /// The text the space bar replaces: the word before, its spaces and the word
        /// committed, as they are in the document.
        public let span: String
        /// What it writes instead: the revised word, the same spaces, the same word.
        public let replacement: String
        /// The revised word alone, for the journal and the bench.
        public let revisedWord: String
    }

    /// The revision of the word before `word`, or nil to leave it.
    ///
    /// - Parameters:
    ///   - context: the document before the cursor, ending with `word`.
    ///   - word: the word being committed, as typed, which the space bar keeps.
    ///   - anchor: the document before the cursor right after the space bar committed the
    ///     word before. The revision is refused unless the text before `word` is that text:
    ///     equal outright when either is shorter than `anchorLength`, else the same last
    ///     `anchorLength` characters. A caret moved elsewhere, a host that changed the text or a
    ///     word that was not committed by this keyboard's space bar all fail it, and nothing
    ///     is deleted.
    ///   - scope: the language both words were decided in, the switch and the field, the
    ///     model, and whether the word before may change (`Scope`).
    ///
    /// Only an apostrophe-less word of a group is revised, never one typed in capitals, and
    /// only into its contraction: a word the user typed with its apostrophe stays.
    public static func revision(
        context: String,
        word: String,
        anchor: String?,
        scope: Scope
    ) -> Revision? {
        guard let model = scope.englishModel, !word.isEmpty, context.hasSuffix(word), let anchor else { return nil }
        let before = context.dropLast(word.count)
        // Two long readings may be windows that start at different places: their last
        // `anchorLength` characters must agree. A short one is the whole text before the caret
        // (a field's start), and must be equal outright: "Well " typed at the start of a field
        // says nothing about a caret moved after another "Well ".
        let shared = min(anchorLength, anchor.count, before.count)
        if anchor.count < anchorLength || before.count < anchorLength {
            guard before == Substring(anchor) else { return nil }
        } else {
            guard before.suffix(shared) == anchor.suffix(shared) else { return nil }
        }
        // The spaces between the two words, then the word before.
        var head = before
        while head.last == " " { head = head.dropLast() }
        let spaces = before.count - head.count
        guard spaces > 0 else { return nil }
        var target = ""
        while let c = head.last, c.isLetter || c == "'" || c == "\u{2019}" {
            target.insert(c, at: target.startIndex)
            head = head.dropLast()
        }
        guard target.count >= 2, target.count + spaces <= shared,
              !target.contains("'"), !target.contains("\u{2019}"), !isAllCaps(target),
              isGroupWord(target), scope.mayChange(target.lowercased()) else { return nil }
        let targetContext = String(head) + target
        guard let next = word.split(separator: " ").first.map({ $0.lowercased() }),
              let choice = choice(
                for: target, previous: previousWord(before: targetContext, token: target), next: next,
                startsSentence: ProperNounGuard.isAtSentenceStart(context: targetContext, word: target), model: model
              ), choice.contains("'")
        else { return nil }
        // Hex :1382: a field that adds no capitals gets none the user did not type.
        let revised = scope.conditions.hostAddsCapitals || target.first?.isUppercase == true ? choice : choice.lowercased()
        guard revised != target else { return nil }
        let separator = String(repeating: " ", count: spaces)
        return Revision(span: target + separator + word, replacement: revised + separator + word, revisedWord: revised)
    }

    /// Characters of the anchor the text before the committed word must end with: as many
    /// as the rejection memory's position key reads (`AutocorrectRejectionMemory.keyLength`).
    public static let anchorLength = AutocorrectRejectionMemory.keyLength
}
