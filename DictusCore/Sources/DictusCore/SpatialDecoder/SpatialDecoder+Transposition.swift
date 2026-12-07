// DictusCore/Sources/DictusCore/SpatialDecoder/SpatialDecoder+Transposition.swift
//
// #1110: two letters typed in the wrong order, and nothing else. Not in Hex, whose decoder
// charges every swap `transpositionCost` (5 nats).
import Foundation

extension SpatialDecoder {
    /// Nats a reading saves for being the keys the taps hit with one adjacent pair swapped
    /// and nothing else changed ("design" for the taps of "desgin"): the search reached it by
    /// its swap at `transpositionCost`, and it is charged `loneTranspositionCost` instead.
    /// Zero for any other reading. Accents and apostrophes the reading adds don't count as a
    /// change, as the search puts them in for free or nearly.
    ///
    /// WHY a lone swap only: at 5 nats "le desgin" read as "le destin", g on its key read as
    /// the t above, because the word pair "le destin" is commoner. A flat swap of 4 fixed it
    /// and broke "cheese" on the #954 bench's French keyboard typing English ("chères": a
    /// swap, an accent and a neighbouring key), and the two flip at the same price. A swap
    /// alone keeps every letter typed, one slip of the thumbs; a swap among other changes is
    /// a reading that moved further from the taps, and keeps Hex's price. The trie draws the
    /// same line (`KeyboardProximity.transpositionCost`).
    func loneSwapDiscount(_ codes: [UInt8], costs: [[Double]]) -> Double {
        let discount = parameters.transpositionCost - parameters.loneTranspositionCost
        guard discount > 0 else { return 0 }
        let letters = codes.filter { $0 != model.apostropheCode }.map { model.baseCodes[Int($0)] }
        guard letters.count == costs.count, letters.count >= 2 else { return 0 }
        // The key each tap landed on: its cheapest letter, as a base letter.
        let hit = costs.map { row -> UInt8 in
            let code = row.indices.dropFirst().min { row[$0] < row[$1] } ?? 0
            return model.baseCodes[code]
        }
        let changed = letters.indices.filter { letters[$0] != hit[$0] }
        guard changed.count == 2, changed[1] == changed[0] + 1,
              letters[changed[0]] == hit[changed[1]], letters[changed[1]] == hit[changed[0]] else { return 0 }
        return discount
    }
}
