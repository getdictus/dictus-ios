import XCTest
@testable import DictusCore

/// #1164: a capped Cohere Nano window must never come back as a complete transcript.
final class CohereNanoCapRecoveryTests: XCTestCase {

    private let rate = CohereNanoCapRecovery.sampleRate

    /// Audio whose sample values are their own indices, so a decoded piece says which
    /// samples it covered: "first-last".
    private func indexAudio(seconds: Double) -> [Float] {
        (0..<Int(seconds * Double(rate))).map { Float($0) }
    }

    /// A decoder that caps every input longer than `capAboveSeconds`.
    private final class FakeDecoder {
        let capAboveSamples: Int
        private(set) var calls: [Int] = []

        init(capAboveSeconds: Double) {
            capAboveSamples = Int(capAboveSeconds * Double(CohereNanoCapRecovery.sampleRate))
        }

        func decode(_ samples: [Float]) -> CohereNanoCapRecovery.Decoded {
            calls.append(samples.count)
            guard let first = samples.first, let last = samples.last else {
                return .init(text: "", cappedWindows: 0)
            }
            return .init(text: "\(Int(first))-\(Int(last))",
                         cappedWindows: samples.count > capAboveSamples ? 1 : 0)
        }
    }

    /// Every sample of the audio is covered exactly once, in order.
    private func assertCoversContiguously(_ text: String, count: Int, file: StaticString = #filePath, line: UInt = #line) {
        let pieces = text.split(separator: " ").map { piece -> (Int, Int) in
            let bounds = piece.split(separator: "-").compactMap { Int($0) }
            return (bounds[0], bounds[1])
        }
        XCTAssertEqual(pieces.first?.0, 0, file: file, line: line)
        XCTAssertEqual(pieces.last?.1, count - 1, file: file, line: line)
        for (previous, next) in zip(pieces, pieces.dropFirst()) {
            XCTAssertEqual(next.0, previous.1 + 1, "gap or overlap between pieces", file: file, line: line)
        }
    }

    func testAnUncappedFirstPassIsReturnedUnchangedAfterOneDecode() async throws {
        let decoder = FakeDecoder(capAboveSeconds: 1_000)
        let audio = indexAudio(seconds: 70)
        let outcome = try await CohereNanoCapRecovery.transcribe(audio) { decoder.decode($0) }
        XCTAssertEqual(outcome.text, "0-\(audio.count - 1)")
        XCTAssertEqual(outcome.decodes, 1)
        XCTAssertEqual(outcome.cappedWindows, 0)
        XCTAssertEqual(outcome.firstPassCappedWindows, 0)
    }

    func testACappedLongDictationIsDecodedAgainInFifteenSecondPiecesWithNothingLost() async throws {
        let decoder = FakeDecoder(capAboveSeconds: 30)
        let audio = indexAudio(seconds: 70)
        let outcome = try await CohereNanoCapRecovery.transcribe(audio) { decoder.decode($0) }
        XCTAssertEqual(outcome.cappedWindows, 0)
        XCTAssertEqual(outcome.firstPassCappedWindows, 1)
        assertCoversContiguously(outcome.text, count: audio.count)
        XCTAssertTrue(decoder.calls.dropFirst().allSatisfy { $0 <= 15 * rate }, "\(decoder.calls)")
    }

    func testAPieceStillCappedIsHalvedUntilItIsNot() async throws {
        let decoder = FakeDecoder(capAboveSeconds: 6)
        let audio = indexAudio(seconds: 62)
        let outcome = try await CohereNanoCapRecovery.transcribe(audio) { decoder.decode($0) }
        XCTAssertEqual(outcome.cappedWindows, 0)
        assertCoversContiguously(outcome.text, count: audio.count)
    }

    func testAShortCappedDictationIsHalved() async throws {
        let decoder = FakeDecoder(capAboveSeconds: 7)
        let audio = indexAudio(seconds: 12)
        let outcome = try await CohereNanoCapRecovery.transcribe(audio) { decoder.decode($0) }
        XCTAssertEqual(outcome.cappedWindows, 0)
        // Under 15 s there is no retry piece to cut, so the first split is a halving.
        XCTAssertLessThanOrEqual(decoder.calls[1], 6 * rate)
        assertCoversContiguously(outcome.text, count: audio.count)
    }

    func testCappedAtTheFloorIsReportedNotHidden() async throws {
        let decoder = FakeDecoder(capAboveSeconds: 0)
        let audio = indexAudio(seconds: 40)
        let outcome = try await CohereNanoCapRecovery.transcribe(audio) { decoder.decode($0) }
        XCTAssertGreaterThan(outcome.cappedWindows, 0)
        XCTAssertFalse(outcome.text.isEmpty)
        assertCoversContiguously(outcome.text, count: audio.count)
    }

    func testPiecesEndAtTheQuietestFrameOfTheirSearchZone() {
        // Loud everywhere except a 200 ms silence at 13.0 s.
        var audio = [Float](repeating: 0.5, count: 30 * rate)
        for index in (13 * rate)..<(13 * rate + 3_200) { audio[index] = 0 }
        let pieces = CohereNanoCapRecovery.pauseAlignedRanges(
            audio, within: 0..<audio.count, maxSamples: 15 * rate, searchSamples: 5 * rate)
        let cut = pieces[0].upperBound
        XCTAssertTrue((13 * rate)...(13 * rate + 3_200) ~= cut, "cut at \(cut)")
        XCTAssertEqual(pieces.last?.upperBound, audio.count)
    }

    func testJoinDropsEmptyPieces() {
        XCTAssertEqual(CohereNanoCapRecovery.join([" Bonjour ", "", "  ", "à tous."]), "Bonjour à tous.")
    }
}
