// DictusCore/Sources/DictusCore/VoiceNotes/VoiceNoteEngineRule.swift
// Which engine reads a shared voice note in DictusApp (#1084).
import Foundation

/// The engine DictusApp transcribes a shared voice note with.
///
/// WHY not simply the dictation's engine: Apple's model takes one language and cannot detect
/// one, so a note read by it comes out in the dictation language, whatever was spoken (#1084).
/// A downloaded model (Parakeet, Whisper) detects. The rule, Pierre's (2026-12-01):
///
/// - a downloaded model is on the device → it reads the note, even when Apple's model dictates;
/// - none → Apple's model reads it, in the dictation language under automatic detection, and
///   the card says so (`TranscriptionLanguagePolicy.languageIsAssumed`).
///
/// Simplified from #1095's engine choice: no fixed-language branch and no cold-cache
/// branch. A cold downloaded model compiles when the note loads it, as it already does for a
/// user who dictates with that model; sending the note to Apple's model meanwhile is the
/// wrong-language text this rule exists to avoid.
public enum VoiceNoteEngineRule {
    /// The downloaded model a voice note must load in place of the dictation's engine, or nil
    /// to keep the dictation's engine (`ensureEngineReady()`, unchanged).
    ///
    /// - Parameters:
    ///   - choice: the engine picked on the Models screen (`SpeechEngineChoice`).
    ///   - modelReady: a downloaded model is on the device (`SharedKeys.modelReady`).
    ///   - activeModel: `SharedKeys.activeModel`, the downloaded model's identifier.
    public static func downloadedModelToLoad(choice: SpeechEngineChoice, modelReady: Bool,
                                             activeModel: String?) -> String? {
        // Downloaded model picked: its own engine reads the note, as before this rule.
        guard choice == .apple else { return nil }
        // Apple picked and nothing downloaded: Apple's model reads it (#1065's path).
        guard modelReady, let activeModel, !activeModel.isEmpty else { return nil }
        return activeModel
    }
}
