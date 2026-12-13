// DictusKeyboard/TouchHandling/KeyTargetPicker.swift
// Key-target resizing (#949) on the keystroke path: what `GiellaKeyboardView.hitIndexPath`
// asks when its Experiments switch is on, and the per-language prior it asks with.
import DictusCore
import Foundation
import QuartzCore

/// Chooses the key a touch types from the cell under it and DictusCore's `KeyTargetModel`.
///
/// The view holds one only while the feature acts; without one its hit test is today's.
/// Space, shift, delete, return, 123, the accent key: their cell is returned untouched, the
/// model never sees them. The point it scores is the touch's own, not the clamped one, so
/// a tap in a gap between two cells (#954's dead bands) types a letter. Where the finger
/// landed still reaches the spatial decoder and the typing journal as it does today: this
/// only decides which key that point belongs to.
final class KeyTargetPicker {

    /// The letter keys of a letter page, with the cell of each.
    struct Targets {
        let targets: [KeyTarget]
        let paths: [IndexPath]
        let index: [IndexPath: Int]

        init(targets: [KeyTarget], paths: [IndexPath]) {
            self.targets = targets
            self.paths = paths
            self.index = Dictionary(uniqueKeysWithValues: zip(paths, paths.indices))
        }
    }

    let language: SupportedLanguage
    /// The host's text before the cursor. Read at most once per touch, and only when the
    /// model has to weigh two keys: a tap inside a key's core never reads it.
    private let contextBefore: () -> String?
    /// The word read for the touch under way, reused while that finger moves, and forgotten
    /// by every new touch, whatever key it goes down on (`KeyTargetTouch`).
    private var touch: KeyTargetTouch

    init(language: SupportedLanguage, model: KeyTargetModel, contextBefore: @escaping () -> String?) {
        self.language = language
        self.touch = KeyTargetTouch(model: model)
        self.contextBefore = contextBefore
    }

    func resolve(_ point: CGPoint, plain: IndexPath?, in targets: Targets, newTouch: Bool) -> IndexPath? {
        let hit: KeyTargetModel.Hit
        if let plain {
            hit = targets.index[plain].map { .letter($0) } ?? .other
        } else {
            hit = .none
        }

        let signpost = KeyTapSignposter.beginKeyTarget()
        #if DEBUG
        let started = CACurrentMediaTime()
        var readSeconds = 0.0
        #endif
        let result = touch.resolve(point: point, plain: hit, targets: targets.targets, newTouch: newTouch) {
            #if DEBUG
            let readStarted = CACurrentMediaTime()
            defer { readSeconds = CACurrentMediaTime() - readStarted }
            #endif
            return self.contextBefore()
        }
        KeyTapSignposter.endKeyTarget(signpost)
        #if DEBUG
        if let pick = result.pick, pick.consulted {
            AutocorrectDebugLog.keyTarget(
                keys: (Self.letter(hit, targets), Self.letter(result.hit, targets)),
                prefix: String(decoding: touch.prefix ?? [], as: UTF16.self),
                time: ((CACurrentMediaTime() - started) * 1_000_000, readSeconds * 1_000_000),
                nodes: pick.visited
            )
        }
        #endif

        switch result.hit {
        case .letter(let index): return targets.paths[index]
        case .none: return nil
        case .other: return plain
        }
    }

    #if DEBUG
    private static func letter(_ hit: KeyTargetModel.Hit, _ targets: Targets) -> String {
        guard case .letter(let index) = hit else { return "none" }
        return String(decoding: [targets.targets[index].letter], as: UTF16.self)
    }
    #endif
}

/// The prior of the active language, built once off the main thread and kept while the
/// language stays. Main thread only.
///
/// WHY cached here and not per view: the view is rebuilt on every layout or language change
/// and the controller on app switches, but the dictionary only changes with the language.
/// Building it maps the file and walks the trie once (`NextLetterPrior`), a few
/// milliseconds that have no place on the keystroke path.
enum KeyTargetPriors {
    private static var cached: (language: SupportedLanguage, prior: NextLetterPrior)?
    /// A load still running when the feature goes off must not map the dictionary again.
    private static var loads = KeyTargetLoadGate()
    private static let queue = DispatchQueue(label: "com.pivi.dictus.keytargets-load", qos: .userInitiated)

    /// Calls `completion` on the main thread with the language's prior, or nil when it
    /// ships no `<lang>_spellcheck.dict`.
    static func prior(for language: SupportedLanguage, completion: @escaping (NextLetterPrior?) -> Void) {
        if let cached, cached.language == language {
            completion(cached.prior)
            return
        }
        let ticket = loads.begin()
        queue.async {
            let path = Bundle.main.path(forResource: "\(language.rawValue)_spellcheck", ofType: "dict")
            let prior = path.flatMap { NextLetterPrior(path: $0) }
            DispatchQueue.main.async {
                if let prior, loads.isCurrent(ticket) { cached = (language, prior) }
                completion(prior)
            }
        }
    }

    /// Drops the mapping, when the feature is off: memory is then what it was without it.
    static func release() {
        loads.cancel()
        cached = nil
    }
}
