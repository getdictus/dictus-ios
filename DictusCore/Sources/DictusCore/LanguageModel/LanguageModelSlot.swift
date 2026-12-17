// DictusCore/Sources/DictusCore/LanguageModel/LanguageModelSlot.swift
// The keyboard's language model as one prediction engine holds it (#996).
import Foundation

/// The language model a prediction engine asks, with the weight its verdict gets (#996).
/// Empty unless a Debug build's switch or the bench fills it, and then the engine decides
/// exactly as without a model.
///
/// WHY a lock: it is set on the main thread (the keyboard's appearance) and read there by
/// the space bar and on the suggestion queue by the bar.
public final class LanguageModelSlot: @unchecked Sendable {

    private let lock = NSLock()
    // Guarded by `lock`.
    private var model: KeyboardLanguageModel?
    private var weight: Double = 0
    private var source = ""

    public init() {}

    /// Puts `model` in the slot, or empties it with nil. `file` is where it came from.
    public func set(_ model: KeyboardLanguageModel?, weight: Double, file: String = "") {
        lock.lock()
        self.model = model
        self.weight = weight
        source = model == nil ? "" : file
        lock.unlock()
    }

    /// The model and its weight, nil when the slot is empty.
    public var current: (model: KeyboardLanguageModel, weight: Double)? {
        lock.lock()
        defer { lock.unlock() }
        return model.map { ($0, weight) }
    }

    /// The file the model in the slot came from, empty when there is none.
    public var file: String {
        lock.lock()
        defer { lock.unlock() }
        return source
    }
}
