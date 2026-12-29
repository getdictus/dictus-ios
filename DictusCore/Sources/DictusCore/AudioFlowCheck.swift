// DictusCore/Sources/DictusCore/AudioFlowCheck.swift
// Whether a dictation that just started really receives audio, and the one engine restart
// it gets when it does not.
import Foundation

/// An engine can report that it runs while its tap receives nothing. Two seconds after the
/// start with no samples, the engine is restarted once. Two more seconds of silence end the
/// dictation.
///
/// WHY each silence is reported here (#1327): the restart is a new recording for the engine,
/// so `FirstSampleProbe` gives up on the first one and its deadline never comes. These are
/// the only two moments that see the silence of the whole dictation.
public enum AudioFlowCheck {
    /// What a silence led to. Raw values go into the log.
    public enum Silence: String, Equatable, Sendable {
        /// First silence: the engine is about to restart.
        case restarting
        /// The restart threw: the dictation fails.
        case restartFailed
        /// Still silent after the restart: the dictation fails.
        case failed
    }

    public enum Outcome: Equatable, Sendable {
        /// Samples arrive, on this attempt.
        case flowing(attempt: Int)
        /// No samples, and no attempt left.
        case failed
        /// The recording ended first: nothing to say about it.
        case abandoned
    }

    /// - Parameters:
    ///   - samples: how many samples the engine holds for the current attempt.
    ///   - isRecording: false once the dictation left the recording stage.
    ///   - onSilence: called at each silence, with the attempt that was silent.
    ///   - restart: stops the engine and records again. Runs once at most.
    ///   - sleep: throws when the dictation's task is cancelled.
    @MainActor
    public static func run(
        samples: () -> Int,
        isRecording: () -> Bool,
        onSilence: (Silence, _ attempt: Int) -> Void,
        restart: () throws -> Void,
        sleep: () async throws -> Void = { try await Task.sleep(nanoseconds: 2_000_000_000) }
    ) async -> Outcome {
        for attempt in 1...2 {
            do { try await sleep() } catch { return .abandoned }
            guard isRecording() else { return .abandoned }
            if samples() > 0 { return .flowing(attempt: attempt) }
            guard attempt == 1 else { break }
            onSilence(.restarting, attempt)
            do {
                try restart()
            } catch {
                onSilence(.restartFailed, attempt + 1)
                return .failed
            }
        }
        onSilence(.failed, 2)
        return .failed
    }
}
