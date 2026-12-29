// DictusAppTests/ScreenWait.swift
// How the tests that draw the real app wait for what is on screen (#1402).
import XCTest

/// One test's waits. They share one limit in time, so a test always ends by itself, with the
/// step it was on, before the 2 minutes after which CI kills it without naming anything.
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

    /// How long after `limit` a step that has still not ended is reported from another thread.
    private static let blockedGrace: Duration = .seconds(10)

    private let limit: Duration
    private let start = ContinuousClock.now

    /// - Parameter limit: for all the waits together. The default leaves 45 s under CI's
    ///   2 minutes for the last look, the report of a blocked main thread and tearDown.
    init(limit: Duration = .seconds(75)) {
        self.limit = limit
    }

    /// Returns once `condition` holds. Fails the test and throws when it still does not after
    /// `looks` looks, or once the test's waits have used up `limit`.
    func until(_ step: String, looks maxLooks: Int = looksPerStep,
               file: StaticString = #filePath, line: UInt = #line, _ condition: () -> Bool) async throws {
        let stepStart = ContinuousClock.now
        let blocked = reportIfBlocked(on: step, file: file, line: line)
        defer { blocked.cancel() }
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

    /// Names the step when the main thread is blocked for good: `until` then never gets the
    /// turn it needs to fail. Off the main actor, on stderr, as a line CI's log filter keeps.
    private func reportIfBlocked(on step: String, file: StaticString, line: UInt) -> Task<Void, Error> {
        let deadline = start.advanced(by: limit + Self.blockedGrace)
        return Task.detached {
            try await Task.sleep(until: deadline, clock: .continuous)
            let report = "\n\(file):\(line): error: main thread blocked while waiting: \(step)\n"
            FileHandle.standardError.write(Data(report.utf8))
        }
    }

    private static func seconds(_ duration: Duration) -> String {
        duration.formatted(.units(allowed: [.seconds], fractionalPart: .show(length: 1)))
    }
}
