// DictusCore/Sources/DictusCore/CohereNanoLanguage.swift
// The language a Cohere Nano dictation is forced to (#1164).
import Foundation

/// The language a Cohere Transcribe 2 Nano dictation is forced to (#1164).
///
/// Nano takes the language as one token of its decoder prompt, or `<|unklang|>` to detect it
/// (FluidAudio's `language: nil`). Dictus forces the dictation language, as it does for
/// Whisper and Nemotron: `TranscriptionLanguagePolicy.sttLanguageCode` is the keyboard
/// language in `.followKeyboard`, the chosen one in `.explicit`, and `nil` only in
/// `.autoDetect`, the Settings choice of a user who dictates in more than one language.
///
/// WHY A TYPE: a code the model does not know cannot be forced. FluidAudio's
/// `CohereAsrConfig.Language(rawValue:)` would return `nil` for it, which reads exactly like
/// the user's auto-detect choice. Naming the mapping here keeps that case visible
/// (`isSupported`) and tested.
public enum CohereNanoLanguage {

    /// The 14 languages of the model card (`CohereLabs/cohere-transcribe-2.0-nano`, read
    /// 2026-12-09), the raw values of FluidAudio 0.18.6's `CohereAsrConfig.Language`.
    public static let supportedCodes: Set<String> = [
        "en", "fr", "de", "es", "it", "pt", "nl", "pl", "el", "ar", "ja", "zh", "ko", "vi"
    ]

    /// The code handed to `CohereAsrConfig.Language(rawValue:)`, or `nil` for the model's
    /// own detection.
    ///
    /// - Parameter sttLanguageCode: `TranscriptionLanguagePolicy.sttLanguageCode`, `nil` for
    ///   auto-detection.
    /// - Returns: the code when Nano knows it; `nil` for auto-detection and for a language
    ///   Nano does not transcribe (the engine logs that second case).
    public static func code(forSTTLanguageCode sttLanguageCode: String?) -> String? {
        guard let sttLanguageCode, isSupported(sttLanguageCode) else { return nil }
        return sttLanguageCode
    }

    /// Whether Nano can be forced to `code`.
    public static func isSupported(_ code: String) -> Bool {
        supportedCodes.contains(code)
    }
}
