// tools/keyboard-bench/KeyTargetModel.swift
// Key-target resizing (#949) in the replay: `run.sh --hit model` picks each letter with
// DictusCore's `KeyTargetModel` and `NextLetterPrior`, the code the keyboard ships, in
// place of the plain hit test. Only the glue from the replay's cells to the model's
// targets lives here.
//
// The #949 spike's own copy of the model (PR #973, with its n-gram option) was replaced by
// this in step 2; `git show df3b1dcf:tools/keyboard-bench/KeyTargetModel.swift` has it.
// Step 2 replayed the held-out runs through both and they typed the same letters.
import Foundation
import UIKit
import DictusCore

/// `KB_MODEL`: `sx=0.25,sy=0.25,core=0.25,w=1,floor=0.1`, every key optional; empty is
/// the shipped parameters.
func modelParameters(_ spec: String) -> KeyTargetModel.Parameters {
    var parameters = KeyTargetModel.Parameters.shipped
    for pair in spec.split(separator: ",") {
        let kv = pair.split(separator: "=", maxSplits: 1).map(String.init)
        guard kv.count == 2, let v = Double(kv[1]) else { fatalError("bad model parameter \(pair)") }
        switch kv[0] {
        case "sx": parameters.sigmaX = v
        case "sy": parameters.sigmaY = v
        case "core": parameters.coreX = v; parameters.coreY = v
        case "w": parameters.weight = v
        case "floor": parameters.floor = v
        case "ngram", "nw": fatalError("the n-gram term was the spike's and gave nothing (docs/research/949-key-targets/)")
        default: fatalError("unknown model parameter \(kv[0])")
        }
    }
    // A zero spread divides by zero in `pick`: every score is NaN or -infinity, nothing wins.
    guard parameters.sigmaX.isFinite, parameters.sigmaY.isFinite, parameters.sigmaX > 0, parameters.sigmaY > 0 else {
        fatalError("sx and sy must be positive")
    }
    return parameters
}

/// The model over one letter page of the replay's grid.
final class BenchKeyTargets {
    private let model: KeyTargetModel
    private let cells: [Cell]
    private let targets: [KeyTarget]
    /// The target of each letter cell, by its label; a cell without one is not a letter.
    private let targetOfLabel: [String: Int]
    private var cellOfTarget: [Int] = []
    /// Nodes the last `pick` visited in the trie.
    private(set) var visited = 0

    init(model: KeyTargetModel, cells: [Cell]) {
        self.model = model
        self.cells = cells
        var targets: [KeyTarget] = []
        var byLabel: [String: Int] = [:]
        var cellOfTarget: [Int] = []
        for (i, cell) in cells.enumerated() {
            guard case .input(let k, let alternate) = cell.key.type, KeyTarget.isLetter(k, alternate: alternate),
                  let letter = k.first else { continue }
            byLabel[k] = targets.count
            cellOfTarget.append(i)
            targets.append(KeyTarget(letter: letter, centre: cell.center, unitWidth: cell.unitWidth, rowHeight: cell.rowHeight))
        }
        self.targets = targets
        self.targetOfLabel = byLabel
        self.cellOfTarget = cellOfTarget
    }

    /// The cell a tap types, as the keyboard's hit test picks it with the switch on.
    /// `previous` is unused since step 2: the model reads no n-grams.
    func pick(_ point: CGPoint, plain: Cell?, cells _: [Cell], word: String, previous _: String?) -> Cell? {
        let hit: KeyTargetModel.Hit
        if let plain {
            if case .input(let k, _) = plain.key.type, let index = targetOfLabel[k] {
                hit = .letter(index)
            } else {
                hit = .other
            }
        } else {
            hit = .none
        }
        let result = KeyTargetModel.resolve(model, point: point, plain: hit, targets: targets) {
            KeyTargetModel.prefix(before: word)
        }
        visited = result.pick?.visited ?? 0
        switch result.hit {
        case .letter(let index): return cells[cellOfTarget[index]]
        case .none: return nil
        case .other: return plain
        }
    }
}
