// DictusCore/Sources/DictusCore/ShiftDoubleTap.swift
import Foundation

/// Tells a double tap on shift, which locks the capitals, from two taps with a key typed between
/// them (#1355).
public struct ShiftDoubleTap: Sendable {
    /// 300 ms, iOS's own.
    public static let threshold: TimeInterval = 0.3

    private var lastTap: TimeInterval?

    public init() {}

    /// Shift was tapped at `time`. True when it is the second tap of a double tap; the next tap
    /// is then a first one again.
    public mutating func isSecondTap(at time: TimeInterval) -> Bool {
        if let lastTap, time - lastTap < Self.threshold {
            self.lastTap = nil
            return true
        }
        lastTap = time
        return false
    }

    /// Any other key was used, or the capitals were locked another way: the next tap on shift is
    /// a first one.
    public mutating func reset() {
        lastTap = nil
    }
}
