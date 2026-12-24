// DictusCore/Tests/DictusCoreTests/AudioFlowCheckTests.swift
// A silent start is reported at the engine restart and at the failure (#1327).
import XCTest
@testable import DictusCore

@MainActor
final class AudioFlowCheckTests: XCTestCase {

    private struct RestartRefused: Error {}

    /// A fake engine: the clock is the dictation's, the epoch is the recording's.
    private final class Engine {
        var epoch = 1
        var samples = 0
        var elapsedMs = 0
        var isRecording = true
        var log: [String] = []
    }

    private func check(
        _ engine: Engine, restart: @escaping (Engine) throws -> Void = { _ in },
        onSleep: @escaping (Engine) throws -> Void = { _ in }
    ) async -> AudioFlowCheck.Outcome {
        await AudioFlowCheck.run(
            samples: { engine.samples },
            isRecording: { engine.isRecording },
            onSilence: { engine.log.append("\($0.rawValue) attempt=\($1) waitedMs=\(engine.elapsedMs)") },
            restart: {
                engine.epoch += 1
                try restart(engine)
            },
            sleep: {
                engine.elapsedMs += 2000
                try onSleep(engine)
            }
        )
    }

    /// The sequence that lost the diagnostic: the restart ends the first probe and starts a
    /// fresh one, and the dictation fails before either reaches its deadline.
    func testSilenceIsReportedAtTheRestartAndAtTheFailure() async {
        let engine = Engine()
        var probes: [FirstSampleProbe.Outcome] = []
        func probe(_ epoch: Int) async {
            probes.append(await FirstSampleProbe.wait(
                samples: { engine.samples },
                isStillThisRecording: { engine.isRecording && engine.epoch == epoch },
                elapsedMs: { engine.elapsedMs },
                sleep: { await Task.yield() }
            ))
        }

        let first = Task { await probe(1) }
        await Task.yield()
        var second: Task<Void, Never>?
        let outcome = await check(engine, restart: { _ in second = Task { await probe(2) } })
        engine.isRecording = false
        await first.value
        await second?.value

        XCTAssertEqual(outcome, .failed)
        XCTAssertEqual(engine.log, ["restarting attempt=1 waitedMs=2000", "failed attempt=2 waitedMs=4000"])
        XCTAssertEqual(probes, [.abandoned, .abandoned])
    }

    func testARefusedRestartIsReportedAsTheFailure() async {
        let engine = Engine()
        let outcome = await check(engine, restart: { _ in throw RestartRefused() })
        XCTAssertEqual(outcome, .failed)
        XCTAssertEqual(engine.log, ["restarting attempt=1 waitedMs=2000", "restartFailed attempt=2 waitedMs=2000"])
    }

    func testSamplesAfterTheRestartEndTheCheck() async {
        let engine = Engine()
        let outcome = await check(engine, restart: { $0.samples = 1600 })
        XCTAssertEqual(outcome, .flowing(attempt: 2))
        XCTAssertEqual(engine.log, ["restarting attempt=1 waitedMs=2000"])
    }

    func testAHealthyStartNeverRestarts() async {
        let engine = Engine()
        engine.samples = 1600
        let outcome = await check(engine, restart: { _ in XCTFail("Samples were flowing") })
        XCTAssertEqual(outcome, .flowing(attempt: 1))
        XCTAssertEqual(engine.log, [])
    }

    /// A stop or a cancel is not a silence, before the restart or after it.
    func testAnEndedRecordingReportsNothingMore() async {
        let stopped = Engine()
        let stoppedOutcome = await check(stopped, onSleep: { $0.isRecording = false })
        XCTAssertEqual(stoppedOutcome, .abandoned)
        XCTAssertEqual(stopped.log, [])

        let cancelled = Engine()
        let cancelledOutcome = await check(cancelled, onSleep: { if $0.epoch == 2 { throw CancellationError() } })
        XCTAssertEqual(cancelledOutcome, .abandoned)
        XCTAssertEqual(cancelled.log, ["restarting attempt=1 waitedMs=2000"])
    }
}
