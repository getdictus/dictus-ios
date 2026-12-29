// DictusCore/Sources/DictusCore/FirstSampleProbe.swift
// How long a recording took to deliver its first samples, for the log (#1327).
import Foundation

/// Waits for the first samples of one recording, and of that one only: the engine can stop and
/// start again while the probe sleeps, and the next recording's samples say nothing about
/// this start.
public enum FirstSampleProbe {
    /// How long a start may stay silent before it is logged as such.
    public static let deadlineMs = 5000

    public enum Outcome: Equatable, Sendable {
        /// Samples arrived: how many, and how long after the start.
        case live(samples: Int, elapsedMs: Int)
        /// Still none at the deadline.
        case timedOut(elapsedMs: Int)
        /// The recording ended or was replaced first: nothing to log.
        case abandoned
    }

    /// Same polling as `StopPostRoll.wait`, for the same reason: samples are appended on the
    /// main thread, where this runs.
    ///
    /// - Parameters:
    ///   - samples: how many samples the engine holds.
    ///   - isStillThisRecording: false once the recording that started the probe is over.
    @MainActor
    public static func wait(
        samples: () -> Int,
        isStillThisRecording: () -> Bool,
        elapsedMs: () -> Int,
        sleep: () async -> Void = { try? await Task.sleep(nanoseconds: 20_000_000) }
    ) async -> Outcome {
        while true {
            guard isStillThisRecording(), !Task.isCancelled else { return .abandoned }
            let count = samples()
            if count > 0 { return .live(samples: count, elapsedMs: elapsedMs()) }
            let elapsed = elapsedMs()
            if elapsed >= deadlineMs { return .timedOut(elapsedMs: elapsed) }
            await sleep()
        }
    }
}
