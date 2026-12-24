// DictusCore/Sources/DictusCore/Vocabulary/DictationTranscript.swift
// The two texts one dictation produces, since #80 made them two.
import Foundation

/// What a dictation produced: the text everything downstream uses, and — only when
/// they differ — the engine's own words.
///
/// ### Why this is a type and not two parameters
///
/// The same reason `PolishService.Request` is one: threading a second text through
/// `finishInApp` and `handOffToKeyboard` put both over the parameter-count limit,
/// and a pair that must always travel together is a pair that should be one value.
/// It also makes the invariant unforgeable — `engineRaw` is *computed*, so no call
/// site can set it to something that is not the text the engine returned, and none
/// can forget to set it to nil when nothing changed.
///
/// ### Which one is which
///
/// `text` is what the keyboard types, what the polish runs on, and what the
/// deterministic floor falls back to. It is the **corrected** text: the user asked
/// for their spelling and must get it even when the model refuses.
///
/// `engineRaw` is carried to be **recorded and nothing else**. The polish debug
/// export's `raw` field has to keep meaning "what the engine produced" — #80's own
/// corpus is mined from those exports, and a feature that rewrote them would erase
/// the evidence its validation depends on. Nil is the ordinary case and reads as
/// "the two are the same", so nothing extra is carried, written to the App Group, or
/// recorded for a user who has stored no terms.
public struct DictationTranscript: Equatable, Sendable {

    /// The text every stage after transcription works on.
    public let text: String

    /// The engine's own output when the vocabulary, spoken-number or hesitation pass rewrote
    /// it, else nil.
    public let engineRaw: String?

    /// The parts of `text` the vocabulary pass wrote (`VocabularyReplacer.Outcome.writtenRanges`):
    /// the user's own spellings, which `withSpokenNumbers` leaves alone.
    private let vocabularyRanges: [Range<Int>]

    /// The words in `vocabularyRanges`, which `withoutHesitations` keeps. As words and not as
    /// offsets, because the number pass that runs first moves the offsets.
    private let vocabularyWords: Set<String>

    /// Build the pair from the engine's output, running the custom-vocabulary pass
    /// on it (#80 decision 5).
    ///
    /// This is the seam the issue names: the consumer of
    /// `TranscriptionService.transcribe()`, never inside it — that function returns
    /// from more than one branch depending on the active engine, so a pass added to
    /// one would be silently skipped by the other.
    public static func corrected(_ engineText: String) -> DictationTranscript {
        DictationTranscript(engine: engineText, vocabulary: CustomVocabulary.outcome(engineText))
    }

    /// The same dictation with its spoken numbers written in digits (`SpokenNumbers`,
    /// #1068), run on the corrected text. `engineRaw` stays what the engine returned, so
    /// the record keeps the words the model wrote.
    ///
    /// What the vocabulary wrote is never converted: « Studio Vingt-Trois » is the spelling
    /// the user saved, not a number they dictated (#1328 review). Called once per dictation;
    /// the result no longer says where those words are, only which (`vocabularyWords`).
    ///
    /// - Parameter languageCode: the dictation's language; any language other than French
    ///   or English leaves the transcript as it is.
    public func withSpokenNumbers(languageCode: String?) -> DictationTranscript {
        let converted = SpokenNumbers.converted(text, languageCode: languageCode, protecting: vocabularyRanges)
        guard converted != text else { return self }
        return DictationTranscript(engine: engineRaw ?? text, corrected: converted,
                                   vocabularyRanges: [], vocabularyWords: vocabularyWords)
    }

    /// The same dictation without its hesitation sounds (`HesitationSounds`, #1376), run after
    /// `withSpokenNumbers`. `engineRaw` stays what the engine returned, and a word the
    /// vocabulary wrote stays too. `text` is empty when nothing but sounds was dictated.
    ///
    /// - Parameter languageCode: the dictation's language; any language other than French
    ///   or English leaves the transcript as it is.
    public func withoutHesitations(languageCode: String?) -> DictationTranscript {
        let cleaned = HesitationSounds.removed(from: text, languageCode: languageCode, keeping: vocabularyWords)
        guard cleaned != text else { return self }
        return DictationTranscript(engine: engineRaw ?? text, corrected: cleaned,
                                   vocabularyRanges: [], vocabularyWords: vocabularyWords)
    }

    /// - Parameters:
    ///   - engine: what the speech engine returned.
    ///   - corrected: what the vocabulary pass made of it.
    public init(engine: String, corrected: String) {
        self.init(engine: engine, corrected: corrected, vocabularyRanges: [], vocabularyWords: [])
    }

    /// - Parameters:
    ///   - engine: what the speech engine returned.
    ///   - vocabulary: what the vocabulary pass did to it.
    init(engine: String, vocabulary: VocabularyReplacer.Outcome) {
        let start = vocabulary.text.startIndex
        let words = vocabulary.writtenRanges.flatMap { range -> [String] in
            let bounds = [range.lowerBound, range.upperBound].map { vocabulary.text.utf8.index(start, offsetBy: $0) }
            return SpokenNumberSentence(String(vocabulary.text[bounds[0]..<bounds[1]])).words.map(\.text)
        }
        self.init(engine: engine, corrected: vocabulary.text,
                  vocabularyRanges: vocabulary.writtenRanges, vocabularyWords: Set(words))
    }

    private init(engine: String, corrected: String, vocabularyRanges: [Range<Int>], vocabularyWords: Set<String>) {
        self.text = corrected
        self.engineRaw = corrected == engine ? nil : engine
        self.vocabularyRanges = vocabularyRanges
        self.vocabularyWords = vocabularyWords
    }
}
