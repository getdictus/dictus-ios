// DictusCore/Tests/DictusCoreTests/FirstSampleProbeTests.swift
// The log's first-sample time belongs to the recording that started the probe (#1327).
import XCTest
@testable import DictusCore

@MainActor
final class FirstSampleProbeTests: XCTestCase {

    /// A fake engine whose state changes at each poll.
    private final class Engine {
        var epoch = 1
        var samples = 0
        var elapsedMs = 0
    }

    private func probe(_ engine: Engine, onSleep: @escaping (Engine) -> Void) async -> FirstSampleProbe.Outcome {
        let epoch = engine.epoch
        return await FirstSampleProbe.wait(
            samples: { engine.samples },
            isStillThisRecording: { engine.epoch == epoch },
            elapsedMs: { engine.elapsedMs },
            sleep: { engine.elapsedMs += 20; onSleep(engine) }
        )
    }

    func testReportsTheFirstSamplesOfItsRecording() async {
        let outcome = await probe(Engine()) { if $0.elapsedMs == 60 { $0.samples = 1600 } }
        XCTAssertEqual(outcome, .live(samples: 1600, elapsedMs: 60))
    }

    /// The engine stopped and started again while the probe slept: the new recording already
    /// has samples, and they must not be timed from the old start.
    func testAnotherRecordingsSamplesAreNotReported() async {
        let outcome = await probe(Engine()) {
            $0.epoch += 1
            $0.samples = 1600
        }
        XCTAssertEqual(outcome, .abandoned)
    }

    func testNoSamplesAtTheDeadlineIsATimeoutNotLive() async {
        let outcome = await probe(Engine()) { _ in }
        XCTAssertEqual(outcome, .timedOut(elapsedMs: FirstSampleProbe.deadlineMs))
    }
}
