// DictusCore/Sources/DictusCore/TextCorrection/ParticipleContext.swift
// Where a language expects an accented past participle, read from the previous word (#994).
import Foundation

/// Where a language expects an accented past participle, so that the accent pass reads
/// `est arrive` as `arrivé` but leaves `il arrive` alone (#994).
///
/// WHY a word list and not the n-gram data: the n-gram file keeps the 16 most frequent
/// words after each word. After `est` those are `un`, `le`, `très`…, and no participle
/// is among them, so the bigram score of `arrivé` after `est` is 0, the same as `arrive`.
public struct ParticipleContext: Sendable {

    /// The previous words, without accents, after which a participle is expected.
    public let triggers: Set<String>

    /// The endings of an accented participle, longest first.
    public let endings: [String]

    /// The previous words, without accents, after which a conjugated verb comes and not a
    /// participle: the subject pronouns and the pronouns between a subject and its verb
    /// (#1265). `je trouce` is `trouve`, `chapitre intitume` is `intitulé`.
    public let verbTriggers: Set<String>

    public init(triggers: [String], endings: [String], verbTriggers: [String] = []) {
        self.triggers = Set(triggers.map(Self.withoutAccents))
        self.endings = endings.sorted { $0.count > $1.count }
        self.verbTriggers = Set(verbTriggers.map(Self.withoutAccents))
    }

    /// Whether `previousWord` calls for a participle. For a contraction only the part
    /// after the apostrophe counts: `j'ai`, `s'est`. Accents are ignored, so a previous
    /// word typed without its accent (`deja`) still counts.
    public func expectsParticiple(after previousWord: String?) -> Bool {
        Self.bare(previousWord).map { triggers.contains($0) } ?? false
    }

    /// Whether `previousWord` calls for a conjugated verb: a word read the same with or
    /// without an accent is then the verb (`trouve`), not the participle (`trouvé`).
    public func expectsConjugatedVerb(after previousWord: String?) -> Bool {
        Self.bare(previousWord).map { verbTriggers.contains($0) } ?? false
    }

    /// `word` lowercase, without accents, and only its part after an apostrophe.
    private static func bare(_ word: String?) -> String? {
        guard let lowered = word?.lowercased() else { return nil }
        let last = lowered.split(whereSeparator: { $0 == "'" || $0 == "\u{2019}" }).last.map(String.init) ?? lowered
        return withoutAccents(last)
    }

    /// Whether `spelling` is an accented participle ending of the letters `typed` has
    /// there without the accent: `arrivé` for `arrive`, `couchés` for `couches`.
    public func isParticiple(_ spelling: String, of typed: String) -> Bool {
        guard let ending = endings.first(where: { spelling.hasSuffix($0) }) else { return false }
        return typed.hasSuffix(Self.withoutAccents(ending))
    }

    private static func withoutAccents(_ word: String) -> String {
        word.folding(options: .diacriticInsensitive, locale: nil)
    }
}
