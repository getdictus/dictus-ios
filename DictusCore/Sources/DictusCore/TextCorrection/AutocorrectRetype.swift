// DictusCore/Sources/DictusCore/TextCorrection/AutocorrectRetype.swift
// What a refused autocorrection says about the word typed in its place (#1264).
import Foundation

/// A word typed where the user refused one or more corrections.
///
/// A value, not a question to `AutocorrectRejectionMemory`: the suggestion bar reads it on
/// the main thread, where the memory lives, and uses it on its background queue.
public struct AutocorrectRetype: Equatable, Sendable {
    /// The word is the one that was corrected here: the user insists on it, so nothing
    /// corrects it.
    public let isIdentical: Bool
    /// The corrections refused here, lowercased. None of them is written again here.
    public let excluded: Set<String>

    public init(isIdentical: Bool, excluded: Set<String>) {
        self.isIdentical = isIdentical
        self.excluded = excluded
    }

    /// `proposal`, the corrector's answer for `word`, never writing a refused correction.
    ///
    /// An autocorrection toward a refused word becomes the corrector's next reading, in its
    /// own order: the ranking is not redone here. That reading is written only when it is as
    /// close to the typed letters as the refused one, accents aside: `troce` gives `trouve`
    /// for `trouvé`, but `maisom` does not become `maisons` because `maison` was refused.
    /// Otherwise the word is kept. The bar still offers the refused word, for a tap, as
    /// Apple's keyboard does (docs/research/1264-undo-retype).
    ///
    /// An insisted word's proposal is returned as is: the memory needs it to tell that a
    /// correction is being refused again (`AutocorrectRejectionMemory.commit`).
    public func applied(to proposal: CorrectionProposal?, typed word: String) -> CorrectionProposal? {
        guard !isIdentical, case let .autocorrect(correction, alternatives) = proposal, isExcluded(correction)
        else { return proposal }
        guard let next = alternatives.first(where: { !isExcluded($0) }),
              Self.distance(word, next) <= Self.distance(word, correction)
        else { return .suggest([correction] + alternatives) }
        return .autocorrect(next, alternatives: alternatives.filter { $0 != next } + [correction])
    }

    private func isExcluded(_ word: String) -> Bool {
        excluded.contains(word.lowercased())
    }

    private static func distance(_ lhs: String, _ rhs: String) -> Int {
        let fold = { (word: String) in
            Array(word.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil))
        }
        let (left, right) = (fold(lhs), fold(rhs))
        return SpellingSimilarity.editDistance(left, right, atMost: max(left.count, right.count))
    }
}

extension AutocorrectRejectionMemory {
    /// `proposal`, the corrector's answer for `word` committed after `prefix`, writing none
    /// of the corrections refused there. The same value everywhere else.
    public func withoutRefusals(
        _ proposal: CorrectionProposal?, prefix: Substring, word: String
    ) -> CorrectionProposal? {
        guard let retype = retype(prefix: prefix, word: word) else { return proposal }
        #if DEBUG
        AutocorrectDebugLog.undoRetype(identical: retype.isIdentical, excluded: retype.excluded)
        #endif
        return retype.applied(to: proposal, typed: word)
    }
}

extension UserDictionary {
    /// Teaches `word`, kept because the user insisted on it where its correction was refused.
    ///
    /// A tap on Undo teaches at once (#287 decision 4). Typing the word again is weaker
    /// evidence: it counts as one use, and the word is learned at `repetitionThreshold`,
    /// like a word that was never corrected (#1264). No dictionary check: a refused
    /// correction says the user means the word, whatever the dictionary holds. Any other
    /// decision teaches nothing here.
    ///
    /// The word typed again is learned with `insistedWordOrigin` (#1297).
    public func noteInsistence(on word: String, _ decision: AutocorrectRejectionMemory.Decision) {
        switch decision {
        case .keepAndLearn: learn(word)
        case .keepInsisted(countUsage: true): recordUsage(word, origin: Self.insistedWordOrigin)
        case .keepInsisted(countUsage: false), .keep, .correct: break
        }
    }

    /// What a word typed again where its correction was erased is learned as (#1297).
    ///
    /// `.choice`: the refusal protects it, as Undo does, even when it comes while the word
    /// is still pending. Its count stays #1264's (one use, learned at the second). Decided
    /// here and nowhere else, so the choice can change alone: `.repetition` would let the
    /// bar question such a word as any word learned by repetition.
    public static let insistedWordOrigin = LearnedWordOrigin.choice
}
