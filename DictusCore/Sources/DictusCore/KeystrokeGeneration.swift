// DictusCore/Sources/DictusCore/KeystrokeGeneration.swift
// Which keystroke a suggestion computed in the background answers (#948, #996).
import Foundation

/// A counter the suggestion bar advances at every request it makes: each keystroke, each
/// swipe's bar, each clear. A computation takes the value of its request, and its answer
/// is published only while that value is still the latest one.
///
/// WHY thread-safe: the bar publishes on the main thread, but the language model's next
/// words come back on another one (#996). Reading the counter there drops an answer that
/// arrives after a new character was typed before it costs anything more, and the main
/// thread reads it again before publishing.
public final class KeystrokeGeneration: @unchecked Sendable {
    private let lock = NSLock()
    private var value = 0

    public init() {}

    /// Starts a new request: every value handed out before stops being current.
    @discardableResult
    public func advance() -> Int {
        lock.lock()
        defer { lock.unlock() }
        value += 1
        return value
    }

    /// Whether `ticket` is still the latest request's.
    public func isCurrent(_ ticket: Int) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return value == ticket
    }
}
