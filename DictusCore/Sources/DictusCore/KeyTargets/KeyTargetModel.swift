// DictusCore/Sources/DictusCore/KeyTargets/KeyTargetModel.swift
// Key-target resizing (#949): the letter of a tap near the edge between two keys is chosen
// from where the finger landed and from the letter the word being typed is likely to need
// next, as Apple's keyboard does. The drawn keys never move; only the invisible boundary
// between two neighbouring letters shifts, by at most 0.15 key width.
//
// After Gunawardana, Paek and Meek, "Usability Guided Key-Target Resizing for Soft
// Keyboards" (IUI 2010). Ported from the #949 spike (tools/keyboard-bench, PR #973), whose
// replays chose these parameters: docs/research/949-key-targets/.
import CoreGraphics
import Foundation

/// A letter key as the model scores it: where its keycap's centre is, and the units the
/// distances are counted in.
public struct KeyTarget: Equatable {
    /// The key's letter, folded (`KeyTargetFold`): lowercase, no accent.
    public let letter: UInt16
    /// The keycap's centre, in the coordinates of the touch points.
    public let centre: CGPoint
    /// One key unit of the key's row (a letter key's keycap plus one gap).
    public let unitWidth: CGFloat
    /// The row pitch.
    public let rowHeight: CGFloat

    public init(letter: Character, centre: CGPoint, unitWidth: CGFloat, rowHeight: CGFloat) {
        self.letter = KeyTargetFold.folded(String(letter)).first ?? 0
        self.centre = centre
        self.unitWidth = unitWidth
        self.rowHeight = rowHeight
    }

    /// Whether `key`'s label is one the model may choose: one letter, the AZERTY accent key
    /// excepted (it types an accent or an apostrophe, not a letter), and the 13" iPad's
    /// two-symbol keys (« é 2 »), whose letters are read on their base letter's key (#1355).
    public static func isLetter(_ label: String, alternate: String?) -> Bool {
        alternate == nil && label.count == 1 && label.first?.isLetter == true
    }
}

/// Chooses the letter key a tap types (#949).
///
/// For a tap at `p` while the word typed so far is `w`, each nearby letter key `k` scores
///
/// ```
/// score(k) = −½ · ((dx_k / σx)² + (dy_k / σy)²)  +  λ · ln P(k | w)
/// P(k | w) = (M(w + k) + f · M) / (M · (1 + f · n))
/// ```
///
/// `dx`, `dy` in key units and rows from `k`'s keycap centre; `M(w + k)` the corpus mass
/// under the prefix `w + k` (`NextLetterPrior`), `M` its sum over the `n` candidates; the
/// highest score types. With no mass at all (a prefix no word continues), the touch term
/// decides alone: the nearest keycap centre.
///
/// Guardrails, both tested:
/// - a tap within `core` (0.25 key) of the centre of the key under it types that key,
///   whatever the language says;
/// - the floor `f` bounds the language term at `λ · ln((1 + f) / f)`, so no boundary between
///   two keys moves by more than `σx² · λ · ln((1 + f) / f)` = 0.15 key width
///   (`maxBoundaryShift`). With these values the core is already implied (a tap within
///   0.35 of a centre is always that key); it stays as the stated guarantee should the
///   parameters change.
public struct KeyTargetModel {

    public struct Parameters: Equatable {
        /// Spread of the touch likelihood around a keycap centre, in key widths and rows.
        public var sigmaX: Double = 0.25
        public var sigmaY: Double = 0.25
        /// A tap this close to the centre of the key under it types that key, always.
        public var coreX: Double = 0.25
        public var coreY: Double = 0.25
        /// Weight of the language term against the touch term.
        public var weight: Double = 1
        /// A next letter no dictionary word continues with, as a share of the candidates'
        /// total mass. What keeps an unknown word typable (docs/research/949-key-targets/sweep.md).
        public var floor: Double = 0.1
        /// The letter keys scored: within this many key widths and rows of the tap.
        public var reachX: Double = 1.5
        public var reachY: Double = 1.0

        /// The values the #949 spike chose on its committed runs.
        public static let shipped = Parameters()

        public init() {}

        /// How far, in key widths, the boundary between two neighbouring keys of a row can
        /// move at most: where one key holds all the mass and the other none.
        public var maxBoundaryShift: Double {
            sigmaX * sigmaX * weight * log((1 + floor) / floor)
        }
    }

    /// What one pick did.
    public struct Pick: Equatable {
        /// The chosen key, an index into the targets; nil when no letter key is near.
        public let index: Int?
        /// Whether the language was consulted: false for a tap inside the core, or with a
        /// single candidate.
        public let consulted: Bool
        /// Trie nodes the lookups visited.
        public let visited: Int
    }

    public let prior: NextLetterPrior
    public let parameters: Parameters

    public init(prior: NextLetterPrior, parameters: Parameters = .shipped) {
        self.prior = prior
        self.parameters = parameters
    }

    /// The key a tap at `point` types.
    ///
    /// - Parameters:
    ///   - plain: the key today's hit test finds under the point, as an index into
    ///     `targets`, or nil when it finds none (a gap between two keys). A tap whose key is
    ///     not a letter (space, shift, delete, the accent key) must not reach this: it keeps
    ///     today's behaviour, and the caller returns it before asking.
    ///   - targets: the letter keys of the page.
    ///   - prefix: the word typed so far before this tap, folded (`prefix(before:)`). Read
    ///     only when the language is consulted: a tap inside the core never asks the host
    ///     for its text.
    public func pick(_ point: CGPoint, plain: Int?, targets: [KeyTarget], prefix: () -> [UInt16]) -> Pick {
        if let plain, targets.indices.contains(plain) {
            let key = targets[plain]
            let dx = abs(Double(point.x - key.centre.x) / Double(key.unitWidth))
            let dy = abs(Double(point.y - key.centre.y) / Double(key.rowHeight))
            if dx <= parameters.coreX && dy <= parameters.coreY {
                return Pick(index: plain, consulted: false, visited: 0)
            }
        }
        var candidates: [Int] = []
        for (i, key) in targets.enumerated()
        where abs(Double(point.x - key.centre.x) / Double(key.unitWidth)) <= parameters.reachX
            && abs(Double(point.y - key.centre.y) / Double(key.rowHeight)) <= parameters.reachY {
            candidates.append(i)
        }
        guard candidates.count > 1 else {
            return Pick(index: candidates.first ?? plain, consulted: false, visited: 0)
        }

        var visited = 0
        var next = prefix()
        next.append(0)
        let masses = candidates.map { i -> Double in
            next[next.count - 1] = targets[i].letter
            let mass = prior.mass(next)
            visited += mass.visited
            return mass.value
        }
        let total = masses.reduce(0, +)
        let n = Double(candidates.count)

        var best: Int?
        var bestScore = -Double.infinity
        for (i, mass) in zip(candidates, masses) {
            let key = targets[i]
            let dx = Double(point.x - key.centre.x) / Double(key.unitWidth) / parameters.sigmaX
            let dy = Double(point.y - key.centre.y) / Double(key.rowHeight) / parameters.sigmaY
            var score = -0.5 * (dx * dx + dy * dy)
            if total > 0 {
                let share = (mass + parameters.floor * total) / (total * (1 + parameters.floor * n))
                score += parameters.weight * log(share)
            }
            if score > bestScore {
                best = i
                bestScore = score
            }
        }
        return Pick(index: best, consulted: true, visited: visited)
    }

    // MARK: - In the hit test

    /// What today's hit test found under a touch.
    public enum Hit: Equatable {
        /// No key: a gap between two keys.
        case none
        /// A letter key, by its index in the page's targets.
        case letter(Int)
        /// Any other key (space, shift, delete, return, 123, the accent key).
        case other
    }

    /// The key a touch types, from today's answer `plain`.
    ///
    /// With no model (the switch off, a language without a dictionary, a page without
    /// letters) and for every key that is not a letter, this is `plain`, untouched: the
    /// keyboard is then today's keyboard. Otherwise it is the model's pick.
    public static func resolve(
        _ model: KeyTargetModel?, point: CGPoint, plain: Hit, targets: [KeyTarget], prefix: () -> [UInt16]
    ) -> (hit: Hit, pick: Pick?) {
        guard let model, plain != .other else { return (plain, nil) }
        var under: Int?
        if case .letter(let index) = plain { under = index }
        let pick = model.pick(point, plain: under, targets: targets, prefix: prefix)
        return (pick.index.map { .letter($0) } ?? plain, pick)
    }

    // MARK: - The word being typed

    /// The longest word the model reads. A longer run of letters is no word the
    /// dictionary holds: its last `maxPrefixLength + 1` letters are kept, which no
    /// dictionary prefix matches, so the touch term decides alone. The cap bounds the
    /// scan of a long context, not the trie walk, which follows a single path anyway.
    public static let maxPrefixLength = 32

    /// The word being typed at the end of `context`, folded: the letters after the last
    /// character that is not one. An apostrophe starts a new word (`l'`, `j'`), as a space
    /// or a hyphen does. Empty when the text ends in anything but a letter.
    public static func prefix(before context: String?) -> [UInt16] {
        guard let context, let last = context.last, last.isLetter else { return [] }
        var letters: [Character] = []
        for character in context.reversed() {
            guard character.isLetter, letters.count <= maxPrefixLength else { break }
            letters.append(character)
        }
        return KeyTargetFold.folded(String(letters.reversed()))
    }
}
