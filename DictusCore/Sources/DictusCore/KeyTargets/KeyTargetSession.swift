// DictusCore/Sources/DictusCore/KeyTargets/KeyTargetSession.swift
// Key-target resizing (#949) between the model and the keyboard: the word read for the touch
// under way, the loads a switch turned off must not complete, and the letter keys kept while
// the drawn key plane stays the same. In DictusCore so they are tested; the keyboard target
// has no test bundle.
import CoreGraphics
import Foundation

/// The word being typed, read once per touch and reused while that finger moves.
///
/// Every new touch forgets the word of the one before, whatever key it went down on: a touch
/// that went down on space and slides onto a border between two letters must read the text
/// as it is now (`temp`), not the word the previous letter touch read (`tem`).
public struct KeyTargetTouch {
    /// The model the touches are resolved with; nil is today's hit test.
    public let model: KeyTargetModel?
    /// The word read for the touch under way, nil until the model asks for it.
    public private(set) var prefix: [UInt16]?

    public init(model: KeyTargetModel?) {
        self.model = model
    }

    /// `KeyTargetModel.resolve` for a touch: `newTouch` for a finger going down, false for a
    /// move. `contextBefore` is the host's text before the cursor, read at most once per
    /// touch and only when the model weighs two keys.
    public mutating func resolve(
        point: CGPoint, plain: KeyTargetModel.Hit, targets: [KeyTarget], newTouch: Bool, contextBefore: () -> String?
    ) -> (hit: KeyTargetModel.Hit, pick: KeyTargetModel.Pick?) {
        if newTouch { prefix = nil }
        var read = prefix
        defer { prefix = read }
        return KeyTargetModel.resolve(model, point: point, plain: plain, targets: targets) {
            if let read { return read }
            let word = KeyTargetModel.prefix(before: contextBefore())
            read = word
            return word
        }
    }
}

/// Tells a load that finished in time from one the switch overtook.
///
/// The keyboard builds a language's prior off the main thread. If the switch goes off (or
/// the request is replaced) before that load completes, its completion must neither install a
/// picker nor keep the dictionary mapped. Each request takes a ticket; turning the feature
/// off, or a newer request, makes every earlier ticket stale. Main thread only.
public struct KeyTargetLoadGate {
    private var generation = 0

    public init() {}

    /// A ticket for a new load. Any earlier ticket is stale from now on.
    public mutating func begin() -> Int {
        generation += 1
        return generation
    }

    /// The feature went off: every outstanding ticket is stale.
    public mutating func cancel() {
        generation += 1
    }

    /// Whether a load started with `ticket` may still complete.
    public func isCurrent(_ ticket: Int) -> Bool {
        ticket == generation
    }
}

/// The letter keys of a page, kept while what they were built from is unchanged.
///
/// WHY the key plane is part of the key and not only the size, the page and the row count:
/// a Debug switch (the iPhone Duo key plane, #1157) can redraw the keys at the same size, on
/// the same page, with the same rows. Targets kept on those three alone would score taps
/// against keycap centres that are no longer where the keys are drawn.
public struct KeyTargetCache<Page: Equatable, Value> {

    /// What the targets depend on.
    public struct Signature: Equatable {
        public let size: CGSize
        public let page: Page
        public let rows: Int
        /// The keycaps the targets were measured on, or nil when the page has no Apple key
        /// plane and the collection view's frames (which `size` and `rows` decide) are used.
        public let keycaps: [[CGRect]]?

        public init(size: CGSize, page: Page, rows: Int, keycaps: [[CGRect]]?) {
            self.size = size
            self.page = page
            self.rows = rows
            self.keycaps = keycaps
        }
    }

    private var stored: (signature: Signature, value: Value)?

    public init() {}

    /// The value for `signature`: the one kept when it was built for the same signature,
    /// otherwise `build()`'s, kept when it is not nil.
    public mutating func value(for signature: Signature, build: () -> Value?) -> Value? {
        if let stored, stored.signature == signature { return stored.value }
        let built = build()
        stored = built.map { (signature, $0) }
        return built
    }

    /// Forget the kept value (the picker changed).
    public mutating func clear() {
        stored = nil
    }
}
