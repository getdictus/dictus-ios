// DictusCore/Sources/DictusCore/DictationFailureStage.swift
// Where in a dictation a failure happened, as its log line names it (#1247).
import Foundation

/// The part of a dictation a failure belongs to, for the `dictationFailed` log line.
///
/// WHY (#1247): a Cohere Nano dictation that produced nothing could not be found in the
/// log. Errors thrown by the transcription itself are written by `TranscriptionService`
/// as `transcriptionFailed`; every other error reached the user with no persistent line.
/// The stage tells the two apart, so the coordinator writes only the missing one.
public enum DictationFailureStage: String, Sendable {
    /// Collecting the samples, waiting for the engine, loading the model.
    case beforeTranscription
    /// The engine's transcription: `TranscriptionService` logs its own failures.
    case transcription
    /// Spoken numbers, the hand-off to the keyboard, the in-app polish.
    case afterTranscription

    /// The model a failure line names: the one the dictation asked for, else the loaded one,
    /// else the active one. `requested` comes first because the previous model stays loaded
    /// until the new one is ready: a failed switch from A to B must name B.
    public static func modelLabel(requested: String?, loaded: String?, active: String?) -> String {
        requested ?? loaded ?? active ?? "unknown"
    }
}
