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

    func testTheWordsBeforeTheLoopAreKept() {
        let result = DecodeLoopGuard.guarded("Bonjour à tous, " + loop(words: 60), audioSeconds: 20)
        XCTAssertEqual(result.text, "Bonjour à tous, qu'est-ce qu'il est")
        XCTAssertEqual(result.cut, .init(cause: .repetition, wordsBefore: 63, wordsAfter: 6))
    }

    func testCaseAndPunctuationDoNotHideALoop() {
        let text = String(repeating: "Je ne sais pas, je ne sais pas. ", count: 10)
        let result = DecodeLoopGuard.guarded(text, audioSeconds: 30)
        XCTAssertEqual(result.text, "Je ne sais pas")
        XCTAssertEqual(result.cut?.cause, .repetition)
    }

    func testALoopInAScriptWithoutSpacesIsCut() {
        let result = DecodeLoopGuard.guarded(String(repeating: "これは何ですか、", count: 20), audioSeconds: 20)
        XCTAssertEqual(result.text, "これは何ですか")
        XCTAssertEqual(result.cut?.cause, .repetition)
    }

    func testSpokenRepetitionsAreNotALoop() {
        for text in [
            "Non non non non non.",
            "Je sais pas, je sais pas, je sais pas, je sais pas.",
            "Un deux trois, un deux trois, un deux trois, un deux trois.",
            "Le code est 0 0 0 0 0 0 0 0."
        ] {
            let result = DecodeLoopGuard.guarded(text, audioSeconds: 5)
            XCTAssertEqual(result.text, text)
            XCTAssertNil(result.cut, text)
        }
    }

    // MARK: - Duration cap

    func testMoreWordsThanTheAudioCanHoldStopAtTheCeiling() {
        let result = DecodeLoopGuard.guarded(distinctWords(124), audioSeconds: 6.8)
        // 6.8 s at 8 words per second, rounded up.
        XCTAssertEqual(result.text, distinctWords(55))
        XCTAssertEqual(result.cut, .init(cause: .durationCap, wordsBefore: 124, wordsAfter: 55))
    }

    func testVeryFastSpeechIsUnderTheCeiling() {
        XCTAssertNil(DecodeLoopGuard.guarded(distinctWords(60), audioSeconds: 10).cut, "6 words per second")
        // Chinese at 10 characters per second.
        let chinese = String(String.UnicodeScalarView((0..<100).compactMap { UnicodeScalar(0x4E00 + $0) }))
        XCTAssertNil(DecodeLoopGuard.guarded(chinese, audioSeconds: 10).cut)
    }

    func testAnEmptyTextIsUntouched() {
        let result = DecodeLoopGuard.guarded("", audioSeconds: 0)
        XCTAssertEqual(result.text, "")
        XCTAssertNil(result.cut)
    }
}
