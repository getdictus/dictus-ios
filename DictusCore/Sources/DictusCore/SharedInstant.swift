// DictusCore/Sources/DictusCore/SharedInstant.swift
// A moment two processes can measure from, whatever happens to the clock (#1441).
import Foundation

/// The date, and the time since the iPhone started, sleep included. The second is the same
/// in DictusApp and in the keyboard, and does not move when the clock is set.
public struct SharedInstant: Equatable, Sendable {
    /// Seconds since 1970.
    public let date: TimeInterval
    /// Seconds since the iPhone started.
    public let uptime: TimeInterval

    public init(date: TimeInterval, uptime: TimeInterval) {
        self.date = date
        self.uptime = uptime
    }

    /// Seconds from an earlier moment to this one, the longer of the two measures: the clock
    /// can be set back, and the time since the start begins again at a restart. A clock set
    /// forward therefore ends a wait early: it cannot be told from a restart. Infinite when
    /// the iPhone has started again since, or when only the clock is known and it was set back.
    func elapsed(sinceDate date: TimeInterval, uptime: TimeInterval?) -> TimeInterval {
        let byDate = self.date - date
        guard let uptime else { return byDate < 0 ? .infinity : byDate }
        let byUptime = self.uptime - uptime
        return byUptime < 0 ? .infinity : max(byDate, byUptime)
    }

    public static var now: SharedInstant {
        SharedInstant(date: Date().timeIntervalSince1970,
                      uptime: TimeInterval(clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)) / 1_000_000_000)
    }
}
