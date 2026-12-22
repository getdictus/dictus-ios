// DictusCore/Sources/DictusCore/PendingMicrophoneChange.swift
// A microphone picked in Settings while the warm engine was in use (#1327).
import Foundation

/// The warm engine takes a new microphone choice only when nothing uses it and DictusApp is in
/// the foreground: iOS refuses the session change from the background. Until both hold, the
/// change waits here. Dropping it would leave the engine set up for the earlier choice, and the
/// next keyboard tap would be refused and open DictusApp.
public struct PendingMicrophoneChange: Equatable, Sendable {
    public private(set) var isWaiting = false

    public init() {}

    public mutating func choiceChanged() { isWaiting = true }

    /// - Returns: `true` once per change, when it can be applied now.
    public mutating func takeIfDue(engineIsFree: Bool, foreground: Bool) -> Bool {
        guard isWaiting, engineIsFree, foreground else { return false }
        isWaiting = false
        return true
    }
}
