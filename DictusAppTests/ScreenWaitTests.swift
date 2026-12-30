// DictusAppTests/ScreenWaitTests.swift
// A wait that cannot succeed ends the test by itself and says where it was (#1402).
import XCTest

@MainActor
final class ScreenWaitTests: XCTestCase {
    /// 200 looks alone have no limit in time when the
    /// main thread is slow. Here they would take 50 s.
    func testSlowLooksEndAtTheTimeLimitWithTheStepAndTheLooks() async {
        let wait = ScreenWait(limit: .seconds(1))
        let start = ContinuousClock.now
        await assertTimesOut(wait, "the slow step", expecting: #"timed out: the slow step \(\d+ looks in "#) {
            Thread.sleep(forTimeInterval: 0.2)
            return false
        }
        XCTAssertLessThan(start.duration(to: .now), .seconds(20))
    }

    func testTheStepsOfOneTestShareTheLimit() async throws {
        let wait = ScreenWait(limit: .seconds(1))
        try await wait.until("a first step that uses it up") {
            Thread.sleep(forTimeInterval: 1)
            return true
        }
        await assertTimesOut(wait, "the next step", expecting: #"timed out: the next step \(1 looks in "#) { false }
    }

    private func assertTimesOut(_ wait: ScreenWait, _ step: String, expecting pattern: String,
                                _ condition: () -> Bool) async {
        let options = XCTExpectedFailure.Options()
        options.issueMatcher = { $0.compactDescription.range(of: pattern, options: .regularExpression) != nil }
        XCTExpectFailure("The wait must fail with its step.", options: options)
        do {
            try await wait.until(step, condition)
            XCTFail("the wait must throw")
        } catch {
            XCTAssertTrue(error is ScreenWait.TimedOut)
        }
    }
}
