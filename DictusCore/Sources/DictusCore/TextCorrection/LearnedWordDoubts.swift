// DictusCore/Sources/DictusCore/TextCorrection/LearnedWordDoubts.swift
// Stub for the red tests of #1297: the API, no behaviour.
import Foundation

public final class LearnedWordDoubts: @unchecked Sendable {

    public static let shared = LearnedWordDoubts(dictionary: .shared, shippedLists: { [] })

    public init(dictionary: UserDictionary, shippedLists: @escaping @Sendable () -> [Data]) {}

    public func prepare(language: String, commonWords: @escaping @Sendable () -> [(String, Int)]) {}

    public func nearWord(for word: String) -> String? { nil }

    public func proposal(forLearned word: String) -> CorrectionProposal? { nil }

    @discardableResult
    public func correctionPicked(typed: String, picked: String) -> Bool { false }

    public static func learnedKey(of typed: String) -> String { typed.lowercased() }

    func waitUntilIdle() {}
}

extension LearnedWordReview {
    static func knownFolded(among words: Set<String>, inFrequencyFiles files: [Data]) -> Set<String> { [] }

    static func forEachKey(in data: Data, _ body: (String) -> Void) {}
}
