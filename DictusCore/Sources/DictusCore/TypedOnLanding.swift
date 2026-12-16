// DictusCore/Sources/DictusCore/TypedOnLanding.swift
// A letter typed when another finger landed stays typed once, until its finger lifts (#1089).
import Foundation

/// The keys typed for fingers still down, because another finger landed in the same touch
/// event (« Doigts simultanés », #1089).
///
/// With the switch on, the key of the first of two fingers landing in one event is typed as
/// the second lands (`PendingKey.isTyped(byLandingOf:typesEveryFinger:)`), while the first
/// finger is still on the glass. Until that finger lifts, nothing may type its key again:
/// - a hold read on that key opens no accent popup, whose lift would type it a second time
///   (`allowsHold(on:)`);
/// - the finger leaves the swipe candidates, as every finger already down does when a finger
///   lands a frame later: a swipe would type a word on top of its letter and drop the other
///   finger's key. The keyboard view retires it (`SwipeTypingController.forget`) when it
///   records the key here.
///
/// Switch off, nothing is ever recorded, so a hold opens its popup as on develop.
///
/// Generic over the finger (`UITouch` in the keyboard, plain values in the tests) and the
/// key, so the rule runs on the Mac.
public struct TypedOnLanding<Finger: Hashable, Key: Equatable> {
    private var keys: [Finger: Key] = [:]

    public init() {}

    /// Whether no finger still down had its key typed on landing.
    public var isEmpty: Bool { keys.isEmpty }

    /// `finger`'s `key` was typed as another finger landed in the same event.
    public mutating func record(_ key: Key, typedFor finger: Finger) {
        keys[finger] = key
    }

    /// Whether a hold read on `key` may open its popup: not while a finger whose `key` was
    /// typed on landing is still down. Another key's hold, and every hold with nothing
    /// recorded, opens as before.
    public func allowsHold(on key: Key) -> Bool {
        !keys.values.contains(key)
    }

    /// `fingers` lifted: their keys were typed once, and nothing of theirs is left to guard.
    public mutating func lifted<Fingers: Sequence>(_ fingers: Fingers) where Fingers.Element == Finger {
        for finger in fingers { keys[finger] = nil }
    }

    /// The touches were cancelled, or the keyboard is going away.
    public mutating func removeAll() {
        keys.removeAll()
    }
}
