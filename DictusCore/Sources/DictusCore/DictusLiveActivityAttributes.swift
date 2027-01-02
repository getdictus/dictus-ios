#if os(iOS)
// DictusCore/Sources/DictusCore/DictusLiveActivityAttributes.swift
// Data model for Dictus Live Activity (Dynamic Island + Lock Screen).
import ActivityKit
import Foundation

/// Attributes for the Dictus Live Activity displayed in the Dynamic Island.
///
/// WHY in DictusCore (not DictusWidgets):
/// Both DictusApp (to start/update the activity) and DictusWidgets (to render it)
/// need access to this type. DictusCore is the shared framework imported by both.
///
/// WHY no mutable attributes (only ContentState):
/// ActivityAttributes properties are set at creation time and never change.
/// Dictus has no per-activity metadata — the same app, same branding, same behavior.
/// All dynamic data lives in ContentState, updated via Activity.update().
public struct DictusLiveActivityAttributes: ActivityAttributes {
    /// Phase of the Live Activity, as displayed by ActivityKit.
    ///
    /// WHY a sibling of ContentState rather than nested inside it: two levels of
    /// nesting is one more than the project lints for, and the type is the same
    /// type either way. Unqualified `Phase` still resolves from inside
    /// ContentState through the enclosing scope, and the raw values are unchanged,
    /// so the Codable wire format ActivityKit persists is identical.
    public enum Phase: String, Codable, Hashable {
        /// App is in background, ready to record. Static "On" display.
        case standby
        /// Actively recording audio. Shows waveform + timer.
        case recording
        /// Processing audio through WhisperKit/Parakeet. Shows pulsing animation.
        case transcribing
        /// Running the LLM stage on the transcript (#267). Distinct from
        /// `transcribing` because it is the longer of the two waits and the one
        /// the user is most likely to read as a hang.
        case processing
        /// Transcription result available. Shows preview + checkmark.
        case ready
        /// An error occurred during recording or transcription.
        case failed
    }

    public struct ContentState: Codable, Hashable {
        /// Current phase of the Live Activity.
        public var phase: Phase

        /// Recording start date for auto-updating timer display.
        /// WHY Date instead of TimeInterval: SwiftUI's `Text(date, style: .timer)`
        /// auto-increments without consuming ActivityKit's update budget (~1/sec cap).
        /// nil in standby mode, set when recording starts.
        public var recordingStartDate: Date?

        /// Audio waveform levels for Dynamic Island visualization.
        /// WHY 5 levels: Dynamic Island compact is ~36pt wide. More bars would be
        /// invisible. Also, ActivityKit has a 4KB payload limit per update —
        /// 5 Float values = 20 bytes, well within budget.
        /// Empty array in standby mode.
        public var waveformLevels: [Float]

        /// Short preview of the transcription result (~100 chars).
        /// nil except in .ready phase.
        public var transcriptionPreview: String?

        /// The shared voice note queue (#620), shown only while `phase` is
        /// `.standby` — a dictation's own phases replace it while they run. Optional,
        /// so content an older build persisted still decodes. See
        /// `VoiceNoteActivityContent` for why this is content and not a phase.
        public var voiceNote: VoiceNoteActivityContent?

        /// The standby pill is paused by an audio interruption, a phone call (#353):
        /// the engine is stopped until the interruption ends. Read only in `.standby`.
        /// Optional for the same reason as `voiceNote`; nil reads as not paused.
        public var paused: Bool?

        /// Whether to draw the paused standby.
        public var isPaused: Bool { phase == .standby && paused == true }

        /// The keyboard refused to type this dictation, and its text is kept in
        /// DictusApp (#532). Read only in `.ready`. Optional for the same reason as
        /// `voiceNote`; nil reads as the ordinary result. See `LiveActivityReadyEnding`.
        public var notInserted: Bool?

        /// Whether to draw the "kept in Dictus, not inserted" notice instead of "Done".
        public var isNotInserted: Bool { phase == .ready && notInserted == true }

        /// `notInserted`, and "Clear history" has deleted the text since (#1441). Read only
        /// with `notInserted`. Optional for the same reason as `voiceNote`.
        public var historyCleared: Bool?

        /// Whether the notice says the history was cleared, not that Dictus keeps the text.
        public var isTextGone: Bool { isNotInserted && historyCleared == true }

        public init(
            phase: Phase,
            recordingStartDate: Date? = nil,
            waveformLevels: [Float] = [],
            transcriptionPreview: String? = nil,
            voiceNote: VoiceNoteActivityContent? = nil,
            paused: Bool? = nil,
            notInserted: Bool? = nil,
            historyCleared: Bool? = nil
        ) {
            self.phase = phase
            self.recordingStartDate = recordingStartDate
            self.waveformLevels = waveformLevels
            self.transcriptionPreview = transcriptionPreview
            self.voiceNote = voiceNote
            self.paused = paused
            self.notInserted = notInserted
            self.historyCleared = historyCleared
        }

        /// The `.ready` content for a finished dictation. One constructor for the
        /// manager and the tests, so what a test checks is what the Island receives.
        public static func ready(
            preview: String?,
            ending: LiveActivityReadyEnding,
            voiceNote: VoiceNoteActivityContent?
        ) -> ContentState {
            ContentState(
                phase: .ready,
                transcriptionPreview: preview.map { String($0.prefix(100)) },
                voiceNote: voiceNote,
                notInserted: ending.notInsertedFlag,
                historyCleared: ending.historyClearedFlag
            )
        }
    }

    public init() {}
}
#endif
