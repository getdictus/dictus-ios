// DictusCore/Sources/DictusCore/Stats/DictationLanguageDetector.swift
// The language a dictation's text is written in, measured on the device (#728).
import Foundation
import NaturalLanguage

/// Which language a dictation was spoken in, read from its text with Apple's
/// `NLLanguageRecognizer`, on the device.
///
/// WHY measure instead of reading `TranscriptionRecord.language`: that field is the
/// language *setting* the dictation ran under, and with Parakeet or automatic detection
/// it is the keyboard language or `"auto"`, not what the user said (Pierre, 2026-12-10).
/// The stats screen's « Languages » must say what was spoken.
///
/// Any language the recognizer knows is kept, not only Dictus's four: a dictation in
/// Italian is Italian. A text too short to tell (`minimumWords`), or one the recognizer
/// is unsure of (`minimumConfidence`), is `undetermined` and left out of the shares.
public enum DictationLanguageDetector {

    /// Under this many words a recognizer guesses more than it measures: « OK merci »
    /// reads as several languages at once.
    public static let minimumWords = 3

    /// The dominant hypothesis's probability, 0 to 1, below which the text is undetermined.
    public static let minimumConfidence = 0.5

    /// What `measure` returns when it cannot tell: BCP 47's own « undetermined ».
    /// Stored as is, so a record measured once is never measured again.
    public static let undetermined = NLLanguage.undetermined.rawValue

    /// The language code of `text` (`"fr"`, `"en"`, `"it"`…), or `undetermined`.
    ///
    /// Synchronous and a few milliseconds per dictation: callers on the main actor run it
    /// in a detached task (`TranscriptionHistoryStore.recordMeasuredLanguage`).
    public static func measure(_ text: String) -> String {
        guard DictationTally.wordCount(of: text) >= minimumWords else { return undetermined }
        let recognizer = NLLanguageRecognizer()
        recognizer.processString(text)
        // A dictionary, so unordered: the best hypothesis is the max, not the first.
        guard let best = recognizer.languageHypotheses(withMaximum: 3).max(by: { $0.value < $1.value }),
              best.key != .undetermined,
              best.value >= minimumConfidence else { return undetermined }
        return best.key.rawValue
    }
}
