import XCTest
@testable import DictusCore

/// #1276: a decoder stuck in a loop must never write a wall of repeated words, and a real
/// dictation must come out exactly as decoded.
final class DecodeLoopGuardTests: XCTestCase {

    private let rate = CohereNanoCapRecovery.sampleRate

    /// The phrase of the device log, repeated until `words` words.
    private func loop(words: Int) -> String {
        let phrase = ["qu'est-ce", "qu'il", "est"]
        return (0..<words).map { phrase[$0 % phrase.count] }.joined(separator: " ")
    }

    /// `count` words, none repeated.
    private func distinctWords(_ count: Int) -> String {
        (0..<count).map { "mot\($0)" }.joined(separator: " ")
    }

    private func capped(
        _ text: String, seconds: Double, language: String? = nil
    ) -> (text: String, cut: DecodeLoopGuard.Cut?) {
        DecodeLoopGuard.guarded(text, audioSeconds: seconds, isCapped: true, language: language)
    }

    /// A decode the model ended by itself (EOS).
    private func ended(
        _ text: String, seconds: Double, language: String? = nil
    ) -> (text: String, cut: DecodeLoopGuard.Cut?) {
        DecodeLoopGuard.guarded(text, audioSeconds: seconds, isCapped: false, language: language)
    }

    // MARK: - Through the recovery, as the engine calls it

    /// Build 74, 2026-12-16: 108868 samples, one capped window, 124 words inserted.
    func testTheDeviceLoopKeepsOneOccurrence() async throws {
        let looped = loop(words: 124)
        let outcome = try await CohereNanoCapRecovery.transcribe([Float](repeating: 0, count: 108_868)) { _ in
            .init(text: looped, cappedWindows: 1)
        }
        XCTAssertEqual(outcome.text, "qu'est-ce qu'il est")
        XCTAssertEqual(outcome.loopCuts, [.init(cause: .repetition, wordsBefore: 124, wordsAfter: 3)])
        // Still said to be incomplete, as before.
        XCTAssertEqual(outcome.cappedWindows, 1)
    }

    /// A decoder that loops on one stretch of a long dictation: only that stretch is cut, the
    /// words before and after it stay.
    func testALoopInTheMiddleOfALongDictationIsCutThereOnly() async throws {
        // Sample values are their own indices, so the decoder knows what it is given.
        let audio = (0..<(40 * rate)).map { Float($0) }
        let loopAt = Float(20 * rate)
        let looped = loop(words: 124)
        let outcome = try await CohereNanoCapRecovery.transcribe(audio) { samples in
            guard let first = samples.first, let last = samples.last, (first...last).contains(loopAt) else {
                return .init(text: "parole", cappedWindows: 0)
            }
            return .init(text: looped, cappedWindows: 1)
        }
        XCTAssertEqual(outcome.loopCuts, [.init(cause: .repetition, wordsBefore: 124, wordsAfter: 3)])
        XCTAssertTrue(outcome.text.hasPrefix("parole "), outcome.text)
        XCTAssertTrue(outcome.text.hasSuffix(" parole"), outcome.text)
        XCTAssertEqual(outcome.text.components(separatedBy: "qu'est-ce qu'il est").count, 2, outcome.text)
    }

    /// The same, with the budget ending inside a word.
    func testTheDeviceLoopStoppedInsideAWordKeepsOneOccurrence() async throws {
        let looped = loop(words: 123) + " qu"
        let outcome = try await CohereNanoCapRecovery.transcribe([Float](repeating: 0, count: 108_868)) { _ in
            .init(text: looped, cappedWindows: 1)
        }
        XCTAssertEqual(outcome.text, "qu'est-ce qu'il est")
        XCTAssertEqual(outcome.loopCuts, [.init(cause: .repetition, wordsBefore: 124, wordsAfter: 3)])
    }

    /// FluidAudio returns the windows of a long dictation already stitched: the first one looped
    /// and ended by itself, the second is clean, nothing is capped and the whole is under the
    /// ceiling. The pieces decoded again say which stretch looped.
    func testAWindowThatLoopedAndEndedBeforeACleanOneIsDecodedAgain() async throws {
        let looped = loop(words: 123)
        let clean = distinctWords(20)
        let audio = (0..<(60 * rate)).map { Float($0) }
        func transcribe(loopsAgain: Bool) async throws -> CohereNanoCapRecovery.Outcome {
            try await CohereNanoCapRecovery.transcribe(audio) { samples in
                if samples.count == audio.count { return .init(text: "\(looped) \(clean)", cappedWindows: 0) }
                guard samples.first == 0 else { return .init(text: "parole", cappedWindows: 0) }
                return .init(text: loopsAgain ? looped : "début", cappedWindows: 0)
            }
        }
        let healed = try await transcribe(loopsAgain: false)
        XCTAssertTrue(healed.text.hasPrefix("début parole"), healed.text)
        XCTAssertEqual(healed.loopCuts, [])

        let cut = try await transcribe(loopsAgain: true)
        XCTAssertTrue(cut.text.hasPrefix("qu'est-ce qu'il est parole"), cut.text)
        XCTAssertEqual(cut.loopCuts, [.init(cause: .repetition, wordsBefore: 123, wordsAfter: 3)])
        XCTAssertEqual(cut.firstPassCappedWindows, 0)
    }

    /// A code dictated in the middle of a long dictation: the pieces say it again, it stays.
    func testARepetitionThePiecesConfirmIsKept() async throws {
        let code = "Le code est" + String(repeating: " zéro", count: 12) + "."
        let audio = (0..<(60 * rate)).map { Float($0) }
        let outcome = try await CohereNanoCapRecovery.transcribe(audio) { samples in
            if samples.count == audio.count { return .init(text: "\(code) Merci.", cappedWindows: 0) }
            return .init(text: samples.first == 0 ? code : "Merci.", cappedWindows: 0)
        }
        XCTAssertTrue(outcome.text.hasPrefix(code + " Merci."), outcome.text)
        XCTAssertEqual(outcome.loopCuts, [])
    }

    /// The second decode is an attempt to do better: when it throws or finds nothing, the first
    /// pass, code included, is what the user gets.
    func testTheFirstPassStaysWhenTheRetryThrowsOrIsEmpty() async throws {
        struct DecodeFailure: Error {}
        let first = "Le code est" + String(repeating: " zéro", count: 12) + ". Merci."
        let audio = [Float](repeating: 0, count: 60 * rate)
        for cappedWindows in [0, 1] {
            let thrown = try await CohereNanoCapRecovery.transcribe(audio) { samples in
                guard samples.count == audio.count else { throw DecodeFailure() }
                return .init(text: first, cappedWindows: cappedWindows)
            }
            XCTAssertEqual(thrown.text, first)
            XCTAssertEqual(thrown.cappedWindows, cappedWindows)
            let empty = try await CohereNanoCapRecovery.transcribe(audio) { samples in
                .init(text: samples.count == audio.count ? first : " ", cappedWindows: samples.count == audio.count ? cappedWindows : 0)
            }
            XCTAssertEqual(empty.text, first)
            XCTAssertEqual(empty.cappedWindows, cappedWindows)
            XCTAssertGreaterThan(empty.decodes, 1)
        }
    }

    func testACancelledRetryIsNotAResult() async {
        let audio = [Float](repeating: 0, count: 60 * rate)
        do {
            _ = try await CohereNanoCapRecovery.transcribe(audio) { samples in
                guard samples.count == audio.count else { throw CancellationError() }
                return .init(text: "Bonjour", cappedWindows: 1)
            }
            XCTFail("the cancellation was swallowed")
        } catch {
            XCTAssertTrue(error is CancellationError)
        }
    }

    /// FluidAudio joins the pieces of these languages with nothing between them.
    func testRetriedPiecesOfJapaneseAndChineseAreJoinedWithoutSpaces() async throws {
        let audio = (0..<(40 * rate)).map { Float($0) }
        for (language, separator) in [("ja", ""), ("zh", ""), ("fr", " ")] {
            let outcome = try await CohereNanoCapRecovery.transcribe(audio, language: language) { samples in
                let text = samples.count == audio.count ? String(repeating: "零", count: 24) : "零零"
                return .init(text: text, cappedWindows: 0)
            }
            let pieces = outcome.decodes - 1
            XCTAssertGreaterThan(pieces, 1)
            XCTAssertEqual(outcome.text, Array(repeating: "零零", count: pieces).joined(separator: separator))
        }
    }

    /// Two minutes at 3 words per second, with the repetitions people do make, a line break and
    /// a double space: returned character for character.
    func testANormalLongDictationIsUntouched() async throws {
        let sentences = [
            "Bonjour, je vous appelle au sujet du rendez-vous de mardi ; est-ce qu'il est maintenu ?",
            "Non, non, non, ce n'est pas ce que je voulais dire.\n",
            "Il y a très, très longtemps que je n'y suis pas allé  et je ne sais pas si c'est ouvert.",
            "Qu'est-ce qu'il est beau, qu'est-ce qu'il est grand, ce bâtiment !"
        ]
        let text = (0..<24).map { "Point \($0). " + sentences[$0 % sentences.count] }.joined(separator: " ")
        XCTAssertGreaterThan(text.split(whereSeparator: \.isWhitespace).count, 300)
        let audio = [Float](repeating: 0, count: 120 * rate)
        let outcome = try await CohereNanoCapRecovery.transcribe(audio) { _ in .init(text: text, cappedWindows: 0) }
        XCTAssertEqual(outcome.text, text)
        XCTAssertEqual(outcome.loopCuts, [])
        XCTAssertEqual(outcome.decodes, 1)
    }

    // MARK: - Repetition

    func testTheWordsAroundTheLoopAreKept() {
        let before = capped("Bonjour à tous, " + loop(words: 60), seconds: 20)
        XCTAssertEqual(before.text, "Bonjour à tous, qu'est-ce qu'il est")
        XCTAssertEqual(before.cut, .init(cause: .repetition, wordsBefore: 63, wordsAfter: 6))
        let around = capped("Bonjour, " + loop(words: 60) + " merci beaucoup.", seconds: 5)
        XCTAssertEqual(around.text, "Bonjour, qu'est-ce qu'il est merci beaucoup.")
    }

    /// The budget ran out on the loop at the end, not on the code dictated before it.
    func testACodeDictatedBeforeTheLoopIsKept() {
        let code = "Le code est" + String(repeating: " zéro", count: 12)
        let result = capped(code + ", " + loop(words: 60), seconds: 6.8)
        XCTAssertEqual(result.text, code + ", qu'est-ce qu'il est")
        XCTAssertEqual(result.cut, .init(cause: .repetition, wordsBefore: 75, wordsAfter: 18))
    }

    func testAMiddleCutKeepsTheClosingQuote() {
        let result = ended("彼は「" + String(repeating: "そうだ", count: 20) + "」と言った。", seconds: 3)
        XCTAssertEqual(result.text, "彼は「そうだ」と言った。")
        XCTAssertEqual(result.cut?.cause, .repetition)
    }

    func testCaseAndPunctuationDoNotHideALoop() {
        let result = capped(String(repeating: "Je ne sais pas, je ne sais pas. ", count: 10), seconds: 30)
        XCTAssertEqual(result.text, "Je ne sais pas.")
        XCTAssertEqual(result.cut?.cause, .repetition)
    }

    func testALoopInAScriptWithoutSpacesIsCut() {
        for (separator, ending) in [("、", ""), ("", "・"), ("・", ""), ("", "")] {
            let text = String(repeating: "これは何ですか" + separator, count: 20) + ending
            let result = capped(text, seconds: 20)
            XCTAssertEqual(result.text, "これは何ですか", text)
            XCTAssertEqual(result.cut?.cause, .repetition, text)
        }
    }

    /// "・" is punctuation: where it falls does not break the run.
    func testAnIrregularMiddleDotDoesNotHideALoop() {
        let text = (0..<20).map { "これは何ですか" + ([1, 4, 9, 16].contains($0) ? "・" : "") }.joined()
        let result = capped(text, seconds: 20)
        XCTAssertEqual(result.text, "これは何ですか")
        XCTAssertEqual(result.cut?.cause, .repetition)
    }

    /// More words than the audio can hold is a loop even when the model ended by itself.
    func testALoopThatEndedByItselfAboveTheCeilingIsCut() {
        let result = ended(loop(words: 60) + " merci", seconds: 5)
        XCTAssertEqual(result.text, "qu'est-ce qu'il est merci")
        XCTAssertEqual(result.cut, .init(cause: .repetition, wordsBefore: 61, wordsAfter: 4))
    }

    /// Dictated on purpose: the model ended by itself, at a rate people speak at.
    func testIntentionalRepetitionsAreKept() {
        for text in [
            "Le code est zéro zéro zéro zéro zéro zéro zéro zéro zéro zéro zéro zéro.",
            "Un deux trois, un deux trois, un deux trois, un deux trois, un deux trois, un deux trois."
        ] {
            let result = ended(text, seconds: 5)
            XCTAssertEqual(result.text, text)
            XCTAssertNil(result.cut, text)
        }
    }

    func testAFewRepetitionsAreNotALoopEvenInACappedDecode() {
        for text in ["Non non non non non.", "Je sais pas, je sais pas, je sais pas, je sais pas."] {
            XCTAssertNil(capped(text, seconds: 5).cut, text)
        }
    }

    // MARK: - Duration cap

    func testACappedDecodeStopsAtTheCeiling() {
        let result = capped(distinctWords(124), seconds: 6.8)
        // 6.8 s at 8 words per second, rounded up.
        XCTAssertEqual(result.text, distinctWords(55))
        XCTAssertEqual(result.cut, .init(cause: .durationCap, wordsBefore: 124, wordsAfter: 55))
    }

    func testADecodeThatEndedByItselfIsNeverCutOnItsLengthAlone() {
        let text = distinctWords(124)
        let result = ended(text, seconds: 6.8)
        XCTAssertEqual(result.text, text)
        XCTAssertNil(result.cut)
    }

    /// Vietnamese writes a space between syllables: 85 in 10 s are about 55 words.
    func testFastVietnameseIsKept() {
        let text = distinctWords(85)
        XCTAssertNil(ended(text, seconds: 10, language: "vi").cut)
        XCTAssertNil(ended(text, seconds: 10).cut, "language detected")
        XCTAssertNil(capped(text, seconds: 10, language: "vi").cut)
        XCTAssertNotNil(capped(text, seconds: 10, language: "fr").cut)
    }

    /// The language reaches the guard from the engine's call.
    func testTheRecoveryPassesTheLanguageToTheGuard() async throws {
        let text = distinctWords(60)
        for (language, cuts) in [("vi", 0), ("fr", 1)] {
            let outcome = try await CohereNanoCapRecovery.transcribe(
                [Float](repeating: 0, count: 7 * rate), language: language
            ) { _ in .init(text: text, cappedWindows: 1) }
            XCTAssertEqual(outcome.loopCuts.count, cuts, language)
        }
    }

    func testVeryFastSpeechIsUnderTheCeiling() {
        XCTAssertNil(capped(distinctWords(60), seconds: 10).cut, "6 words per second")
        // Chinese at 10 characters per second.
        let chinese = String(String.UnicodeScalarView((0..<100).compactMap { UnicodeScalar(0x4E00 + $0) }))
        XCTAssertNil(capped(chinese, seconds: 10).cut)
    }

    func testAnEmptyTextIsUntouched() {
        let result = capped("", seconds: 0)
        XCTAssertEqual(result.text, "")
        XCTAssertNil(result.cut)
    }
}
