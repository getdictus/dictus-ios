// DictusCore/Sources/DictusCore/SpatialDecoder/SpatialDecoder+Context.swift
//
// #1109: the word before, weighed against a closer key. Not in Hex: its decoder ranks the
// five spatially cheapest words by the word pairs and stops there, which is what this adds to.
import Foundation

extension SpatialDecoder {
    /// The previous word's likeliest followers (`Parameters.contextFollowers`) within
    /// `contextEditDistance` edits of `literal`, accents aside, each scored as a search
    /// reading is. They let "bien" in for "bié" after "j'aime" and for "bir" after "plutôt":
    /// the search cuts at five words on the taps alone, before the word before is read.
    func followerReadings(of prev: Int, costs: [[Double]], literal: String, literalIndex: Int?) -> [Reading] {
        let typed = Array(Self.withoutAccents(literal))
        var out: [Reading] = []
        for word in model.followers(of: prev, limit: parameters.contextFollowers) where word != literalIndex {
            let text = model.word(word)
            guard abs(text.count - typed.count) <= parameters.contextEditDistance,
                  Self.editDistance(Array(Self.withoutAccents(text)), typed,
                                    atMost: parameters.contextEditDistance) <= parameters.contextEditDistance,
                  let codes = model.encode(text),
                  let cost = readingCost(word, codes: codes, costs: costs, after: prev) else { continue }
            out.append(Reading(text: text, cost: cost))
        }
        return out
    }

    /// What `decide(context: true)` ranks `reading` by after the word `prev`: its cost, plus
    /// `contextMargin` unless the model has the pair at `strongPairCost` nats or less. A
    /// split reading ("a b") is seen with the word before by its first word.
    func contextRank(_ reading: Reading, after prev: Int) -> Double {
        let first = reading.text.split(separator: " ", maxSplits: 1).first.map(String.init) ?? reading.text
        let seen = model.index(of: first).flatMap { model.bigramCost(prev, $0) }
            .map { $0 <= parameters.strongPairCost } ?? false
        return seen ? reading.cost : reading.cost + parameters.contextMargin
    }

    /// `contextRank` for a word and its cost from `cost(of:taps:previous:keys:)`, both
    /// lowercase: the space bar weighs the trie's correction against the decoder's with it.
    /// The cost itself when there is no word before or the model lacks it.
    public func contextRank(of text: String, cost: Double, previous: String?) -> Double {
        guard let prev = previous.flatMap({ model.index(of: $0) }) else { return cost }
        return contextRank(Reading(text: text, cost: cost), after: prev)
    }

    /// Levenshtein distance between `a` and `b`, or `limit + 1` once it is sure to exceed `limit`.
    static func editDistance(_ a: [Character], _ b: [Character], atMost limit: Int) -> Int {
        if a.isEmpty || b.isEmpty { return max(a.count, b.count) }
        var previous = Array(0...b.count)
        var current = [Int](repeating: 0, count: b.count + 1)
        for i in 1...a.count {
            current[0] = i
            var rowBest = i
            for j in 1...b.count {
                let substitution = previous[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1)
                current[j] = min(substitution, previous[j] + 1, current[j - 1] + 1)
                rowBest = min(rowBest, current[j])
            }
            if rowBest > limit { return limit + 1 }
            swap(&previous, &current)
        }
        return previous[b.count]
    }
}
