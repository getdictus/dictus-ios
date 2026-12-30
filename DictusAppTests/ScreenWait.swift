// DictusAppTests/ScreenWait.swift
// How the tests that draw the real app wait for what is on screen (#1402).
import XCTest

/// One test's waits. They share one limit in time, so a test whose screen never comes fails
/// by itself, with the step it was on, before the 2 minutes after which CI kills it without
/// naming anything. A screen that comes late, after a stall of the main thread, still passes.
///
/// Create one per test, at its first wait (`lazy var`): the clock starts then.
@MainActor
final class ScreenWait {
    struct TimedOut: Error {}

    /// How many times one step looks by default, 50 ms apart: 10 s on an idle Mac.
    ///
    /// WHY looks and not only a deadline (#1411): on a loaded host the main thread can stall
    /// for seconds in one block, and a deadline of 10 s then ends the wait before SwiftUI had
    /// a turn to draw what is waited for.
    static let looksPerStep = 200

    /// How long after `limit` a step that is still waiting is reported from another thread.
    private static let reportGrace: Duration = .seconds(10)

    private let limit: Duration
    private let start = ContinuousClock.now

    /// - Parameter limit: for all the waits together. The default leaves 45 s under CI's
    ///   2 minutes for the last look, the report of a step still waiting and tearDown.
    init(limit: Duration = .seconds(75)) {
        self.limit = limit
    }

    /// Returns once `condition` holds. Fails the test and throws when it still does not after
    /// `looks` looks, or once the test's waits have used up `limit`.
    ///
    /// `limit` is only checked when `condition` is still false: a step that succeeds passes
    /// even beyond it, and the next step can then be the one that fails.
    func until(_ step: String, looks maxLooks: Int = looksPerStep,
               file: StaticString = #filePath, line: UInt = #line, _ condition: () -> Bool) async throws {
        let stepStart = ContinuousClock.now
        let report = reportIfStillWaiting(on: step, file: file, line: line)
        defer { report.cancel() }
        var looks = 1
        while !condition() {
            guard looks < maxLooks, start.duration(to: .now) < limit else {
                XCTFail("timed out: \(step) (\(looks) looks in \(Self.seconds(stepStart.duration(to: .now))), "
                    + "\(Self.seconds(start.duration(to: .now))) since the test's first wait)",
                        file: file, line: line)
                throw TimedOut()
            }
            looks += 1
            try await Task.sleep(for: .milliseconds(50))
        }
    }

    /// Names the step still waiting at the deadline. `until` should have failed by then, but it
    /// needs a turn on the main thread, which it never gets if that thread is blocked for good.
    /// Off the main actor, on stderr, as a line CI's log filter keeps.
    private func reportIfStillWaiting(on step: String, file: StaticString, line: UInt) -> Task<Void, Error> {
        let delay = limit + Self.reportGrace
        let deadline = start.advanced(by: delay)
        let report = "\n\(file):\(line): error: still waiting past \(Self.seconds(delay)) "
            + "since the test's first wait: \(step)\n"
        return Task.detached {
            try await Task.sleep(until: deadline, clock: .continuous)
            // The step may have ended just as the sleep did.
            try Task.checkCancellation()
            FileHandle.standardError.write(Data(report.utf8))
        }
    }

    private static func seconds(_ duration: Duration) -> String {
        duration.formatted(.units(allowed: [.seconds], fractionalPart: .show(length: 1)))
    }
}
