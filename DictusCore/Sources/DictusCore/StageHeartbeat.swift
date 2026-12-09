// DictusCore/Sources/DictusCore/StageHeartbeat.swift
// DictusApp's heartbeat while it transcribes or polishes, independent of the audio engine (#1152).

import Foundation

/// Writes `SharedKeys.recordingHeartbeat` once a second while DictusApp is in a
/// post-recording stage (`transcribing`, `processing`).
///
/// ### Why it exists
///
/// The keyboard's watchdog declares a dictation abandoned once neither waveform data
/// nor the heartbeat has moved for 5 s, `transcribing` included. Until #1152 the only
/// writer of the heartbeat was the audio engine's tap callback, so the heartbeat
/// stood for "the engine is running", not "DictusApp is alive". After an interruption
/// (Siri, a call) the engine is stopped and the captured audio is still transcribed
/// (#851): nothing wrote the heartbeat, and a Whisper Medium transcription of 15 s was
/// reconciled as dead at second 6, measured on device (build 63). The text arrived
/// eleven seconds after the keyboard said "Recording interrupted".
///
/// ### Why a `DispatchSourceTimer` on a utility queue
///
/// Not a `Timer` on the main run loop: the stage being watched runs a model, and a
/// main thread busy with its callbacks would delay the very beat that says the app is
/// alive. A dispatch source on its own queue keeps beating while the process runs at
/// all, and stops when iOS suspends it, which is exactly when the keyboard should stop
/// believing in the dictation.
///
/// Armed and disarmed with DictusApp's stage watchdog, so it covers the same stages
/// and nothing else: a heartbeat outliving its stage would describe a session that has
/// ended (#261).
///
/// ### Why it also stops itself
///
/// Not every exit from a stage goes through the coordinator's `updateStatus`, which is
/// where the stage watchdog is disarmed: the success paths (`handOffToKeyboard`,
/// `finishInApp`) assign `.ready` directly, and the watchdog's own timer then fires
/// into a status it no longer matches and returns. A heartbeat tied to that disarm
/// alone would beat on after every successful dictation. So each beat first reads the
/// shared status, and a beat that finds no stage in flight disarms instead of writing.
///
/// In DictusCore, not DictusApp, because DictusApp has no test bundle.
public final class StageHeartbeat: @unchecked Sendable {

    /// One beat a second: the keyboard's threshold is 5 s, so four beats can be lost
    /// to scheduling or cross-process lag before the keyboard reads the stage as dead.
    public static let interval: TimeInterval = 1

    private let queue: DispatchQueue
    private let interval: TimeInterval
    private let beat: @Sendable () -> Void
    private let stageIsRunning: @Sendable () -> Bool
    /// Read and written only on `queue`. `arm` and `disarm` reach it with `sync`, which
    /// cannot deadlock: `queue` is private and runs nothing but the beat.
    private var timer: DispatchSourceTimer?

    /// - Parameters:
    ///   - interval: seconds between beats.
    ///   - stageIsRunning: read before every beat; false disarms. The default reads
    ///     the status DictusApp shares with the keyboard.
    ///   - beat: the write. The default writes the current time to the App Group key
    ///     the keyboard reads; tests pass their own.
    public init(
        interval: TimeInterval = StageHeartbeat.interval,
        queue: DispatchQueue = DispatchQueue(label: "solutions.pivi.dictus.stageHeartbeat", qos: .utility),
        stageIsRunning: @escaping @Sendable () -> Bool = { StageHeartbeat.sharedStatusIsAStage() },
        beat: @escaping @Sendable () -> Void = { StageHeartbeat.writeToAppGroup() }
    ) {
        self.interval = interval
        self.queue = queue
        self.stageIsRunning = stageIsRunning
        self.beat = beat
    }

    deinit {
        timer?.cancel()
    }

    /// The default beat: the same key, in the same unit, as the audio engine writes.
    public static func writeToAppGroup() {
        AppGroup.defaults.set(Date().timeIntervalSince1970, forKey: SharedKeys.recordingHeartbeat)
    }

    /// The default stage check: the shared status is one the stage heartbeat covers.
    public static func sharedStatusIsAStage() -> Bool {
        let raw = AppGroup.defaults.string(forKey: SharedKeys.dictationStatus)
        return covers(raw.flatMap(DictationStatus.init(rawValue:)))
    }

    /// The statuses the heartbeat beats for: the post-recording stages, the ones the
    /// stage watchdog covers. Recording has the audio engine's own heartbeat.
    public static func covers(_ status: DictationStatus?) -> Bool {
        switch status {
        case .transcribing, .processing:
            return true
        case .idle, .requested, .recording, .ready, .failed, nil:
            return false
        }
    }

    /// Start beating, the first beat immediately. Arming an armed heartbeat keeps the
    /// one timer, so a stage re-arm never stacks writers.
    public func arm() {
        queue.sync {
            guard timer == nil else { return }
            let source = DispatchSource.makeTimerSource(queue: queue)
            source.schedule(deadline: .now(), repeating: interval, leeway: .milliseconds(100))
            source.setEventHandler { [weak self] in self?.tick() }
            timer = source
            source.resume()
        }
    }

    /// Stop beating. Synchronous, so no beat lands after it returns: the coordinator's
    /// `cleanupRecordingKeys` removes the key right after a stage ends, and a late beat
    /// would put back a heartbeat for a session that is over (#261).
    public func disarm() {
        queue.sync {
            timer?.cancel()
            timer = nil
        }
    }

    /// One beat, on `queue`: write while a stage runs, disarm once none does.
    private func tick() {
        guard stageIsRunning() else {
            timer?.cancel()
            timer = nil
            return
        }
        beat()
    }

    /// Whether the timer is running.
    public var isArmed: Bool {
        queue.sync { timer != nil }
    }
}
