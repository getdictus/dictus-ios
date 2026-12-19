// DictusCore/Tests/DictusCoreTests/StageHeartbeatTests.swift
// DictusApp's heartbeat during a post-recording stage (#1152).

import XCTest
@testable import DictusCore

/// The timer DictusApp arms with its stage watchdog. What the keyboard needs from it:
/// beats while armed, at least once per keyboard threshold, and none once disarmed.
final class StageHeartbeatTests: XCTestCase {

    /// Thread-safe beat counter: beats land on the heartbeat's own queue.
    private final class BeatCounter: @unchecked Sendable {
        private let lock = NSLock()
        private var value = 0
        func increment() { lock.lock(); value += 1; lock.unlock() }
        var count: Int { lock.lock(); defer { lock.unlock() }; return value }
    }

    func testANewHeartbeatIsNotArmed() {
        XCTAssertFalse(StageHeartbeat(stageIsRunning: { true }, beat: {}).isArmed)
    }

    /// The first beat is immediate: a stage entered right after an interruption must
    /// not start with a heartbeat already as old as the engine's last write.
    func testArmingBeatsAtOnceAndKeepsBeating() {
        let counter = BeatCounter()
        let heartbeat = StageHeartbeat(interval: 0.05, stageIsRunning: { true }, beat: { counter.increment() })

        heartbeat.arm()
        XCTAssertTrue(heartbeat.isArmed)

        let beats = expectation(description: "three beats")
        DispatchQueue.global().asyncAfter(deadline: .now() + 0.4) {
            if counter.count >= 3 { beats.fulfill() }
        }
        wait(for: [beats], timeout: 2)
        heartbeat.disarm()
    }

    /// No beat after `disarm` returns: the coordinator removes the key right after a
    /// stage ends, and a late beat would revive a heartbeat for a finished session.
    func testDisarmingStopsTheBeats() {
        let counter = BeatCounter()
        let heartbeat = StageHeartbeat(interval: 0.02, stageIsRunning: { true }, beat: { counter.increment() })
        heartbeat.arm()
        Thread.sleep(forTimeInterval: 0.1)

        heartbeat.disarm()
        let afterDisarm = counter.count
        Thread.sleep(forTimeInterval: 0.15)

        XCTAssertFalse(heartbeat.isArmed)
        XCTAssertEqual(counter.count, afterDisarm, "a beat landed after disarm")
    }

    /// A stage watchdog re-arm (suspension, `.transcribing -> .processing`) arms
    /// again; it must not stack a second writer.
    func testArmingTwiceKeepsOneTimer() {
        let counter = BeatCounter()
        let heartbeat = StageHeartbeat(interval: 10, stageIsRunning: { true }, beat: { counter.increment() })

        heartbeat.arm()
        heartbeat.arm()
        Thread.sleep(forTimeInterval: 0.1)

        XCTAssertEqual(counter.count, 1, "the second arm started a second timer")
        heartbeat.disarm()
    }

    /// Disarm then arm, which is what `startStageWatchdog` does on every re-arm,
    /// leaves the heartbeat running.
    func testDisarmThenArmBeatsAgain() {
        let counter = BeatCounter()
        let heartbeat = StageHeartbeat(interval: 10, stageIsRunning: { true }, beat: { counter.increment() })
        heartbeat.arm()
        heartbeat.disarm()
        let beforeRearm = counter.count

        heartbeat.arm()
        Thread.sleep(forTimeInterval: 0.1)

        XCTAssertTrue(heartbeat.isArmed)
        XCTAssertEqual(counter.count, beforeRearm + 1, "the re-arm did not beat at once")
        heartbeat.disarm()
    }

    /// The keyboard reads the heartbeat against a 5 s threshold
    /// (`KeyboardState.startWatchdog`); the cadence has to leave room for lost beats.
    func testTheCadenceIsWellUnderTheKeyboardThreshold() {
        XCTAssertLessThanOrEqual(StageHeartbeat.interval * 4, 5)
    }

    /// The success paths set `.ready` without disarming (they bypass `updateStatus`):
    /// the first beat that finds no stage running stops the heartbeat by itself.
    func testABeatThatFindsNoStageDisarmsInsteadOfWriting() {
        let counter = BeatCounter()
        let running = BeatCounter()  // 0 = a stage runs, anything else = it ended
        let heartbeat = StageHeartbeat(
            interval: 0.02,
            stageIsRunning: { running.count == 0 },
            beat: { counter.increment() }
        )
        heartbeat.arm()
        Thread.sleep(forTimeInterval: 0.1)

        running.increment()
        Thread.sleep(forTimeInterval: 0.1)
        let afterStageEnded = counter.count
        Thread.sleep(forTimeInterval: 0.1)

        XCTAssertGreaterThan(afterStageEnded, 0)
        XCTAssertEqual(counter.count, afterStageEnded, "it kept beating after the stage ended")
        XCTAssertFalse(heartbeat.isArmed)
    }

    /// Only the post-recording stages: recording has the engine's 1 Hz heartbeat, and
    /// a beat in any other status would describe a dictation that is not running.
    func testItCoversExactlyThePostRecordingStages() {
        XCTAssertTrue(StageHeartbeat.covers(.transcribing))
        XCTAssertTrue(StageHeartbeat.covers(.processing))
        for status in [DictationStatus.idle, .requested, .recording, .ready, .failed] {
            XCTAssertFalse(StageHeartbeat.covers(status), "\(status)")
        }
        XCTAssertFalse(StageHeartbeat.covers(nil))
    }
}
