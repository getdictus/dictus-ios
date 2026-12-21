// DictusCore/Sources/DictusCore/BluetoothHold.swift
// The short window a background Bluetooth dictation keeps the HFP route for (#1327).
import Foundation

/// One armed Bluetooth hold: the engine stays on HFP until `deadline`, then the session is
/// released so the music comes back in A2DP quality.
///
/// WHY a value with its own deadline rather than the idle timer's interval: the hold must
/// stay short whatever else re-arms the release. DictusApp keeps the armed hold and its
/// release work checks that it is still the armed one, so a hold replaced by the next
/// dictation's hold has no effect when its old deadline passes.
public struct BluetoothHold: Equatable, Sendable {
    public let armedAt: Date
    public let seconds: TimeInterval

    public init(armedAt: Date, seconds: TimeInterval = WarmEngineAction.bluetoothHoldSeconds) {
        self.armedAt = armedAt
        self.seconds = seconds
    }

    public var deadline: Date { armedAt.addingTimeInterval(seconds) }

    /// How long the release timer still has to wait, measured from `now`.
    public func remaining(at now: Date) -> TimeInterval {
        max(0, deadline.timeIntervalSince(now))
    }

    public func isDue(at now: Date) -> Bool { now >= deadline }

    /// What a shared voice note does to the armed release when it starts or moves to its
    /// next chunk in the background (#620).
    public enum VoiceNoteJoin: Equatable, Sendable {
        /// Nothing is armed: no warm state to extend.
        case nothing
        /// The user's inactivity timeout: pushed back by one full window, as before.
        case extendTimeout
        /// A Bluetooth hold: never stretched to the user's timeout, which would leave the
        /// music in call quality for minutes. The queue keeps the engine on the standby
        /// input instead, the path a dictation ending during a voice note already takes.
        case leaveBluetoothForVoiceNote
    }

    public static func voiceNoteJoins(releaseArmed: Bool, hold: BluetoothHold?) -> VoiceNoteJoin {
        guard releaseArmed else { return .nothing }
        return hold == nil ? .extendTimeout : .leaveBluetoothForVoiceNote
    }

    /// Whether a finished background dictation may keep the HFP route. The hold leaves
    /// the microphone input open to iOS unless it is muted (#430), so an input iOS refused
    /// to mute releases the session instead, as a failed interruption resume does.
    public static func canHold(engineRunning: Bool, keepingVoiceNoteEngine: Bool, inputMuted: Bool) -> Bool {
        engineRunning && !keepingVoiceNoteEngine && inputMuted
    }

    /// What an interruption resume (#353) re-arms, from the release the interruption cut
    /// short rather than from the session's category: an ordinary timeout on a Bluetooth
    /// session stays a timeout.
    public enum ResumeArm: Equatable, Sendable {
        case timeout
        case hold
        /// A voice note started while the interruption had cleared the hold, so its join
        /// found nothing to hand off. The resume hands off instead of arming a hold that
        /// would release the engine under the note.
        case leaveBluetoothForVoiceNote
    }

    public static func onResume(interruptedHold: BluetoothHold?, voiceNotesRunning: Bool) -> ResumeArm {
        guard interruptedHold != nil else { return .timeout }
        return voiceNotesRunning ? .leaveBluetoothForVoiceNote : .hold
    }
}
