// DictusCore/Tests/DictusCoreTests/SpatialDecoderContextTests.swift
import CoreGraphics
import XCTest
@testable import DictusCore

/// The word before against a closer key (#1109), on the French model and the AZERTY grid of
/// `SpatialDecoderTests`. The trie proposes "vie" in both of Pierre's cases (2026-11-28,
/// grouped test build 2.1.0 (45)): b and v are neighbours.
final class SpatialDecoderContextTests: XCTestCase {
    private static func decoder() throws -> SpatialDecoder {
        let path = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("DictusKeyboard/Resources/fr.hextm").path
        return SpatialDecoder(model: try XCTUnwrap(SpatialDecoderModel(path: path), "no fr.hextm"))
    }

    /// The space bar's correction of `word` after `previous`, the trie proposing `trie`.
    /// `letters` are the keys tapped, one per character of `word` (the accent key keeps the
    /// vowel's tap: "bié" is tapped b, i, e); `offsets` nudge taps by index, in key units.
    private static func correct(
        _ word: String, letters: String, previous: String, trie: String?, isKnown: Bool = false,
        offsets: [Int: CGVector] = [:]
    ) throws -> String? {
        let keys = SpatialDecoderTests.keys(SpatialDecoderTests.azerty)
        return SpatialCorrection.correct(
            word, previousWord: previous,
            input: SpatialCorrection.Input(taps: SpatialDecoderTests.taps(letters, on: keys, offsets: offsets), keys: keys),
            with: try decoder(),
            facts: SpatialCorrection.Facts(isKnown: isKnown, isLearned: false, trieCorrection: trie)
        )?.correction
    }

    /// The b on its left edge, next to v.
    private static let bTowardV: [Int: CGVector] = [0: CGVector(dx: -0.45, dy: 0)]

    func testAFollowerTheSearchCutComesInForTheWordBefore() throws {
        // "bien" (a letter added) ties with "baie" and "bief" on the taps, and the search
        // kept five words before "j'aime" was read. "J'aime bien" is a frequent pair.
        XCTAssertEqual(try Self.correct("bié", letters: "bie", previous: "J'aime", trie: "vie"), "bien")
        XCTAssertEqual(try Self.correct("bié", letters: "bie", previous: "J'aime", trie: "vie", offsets: Self.bTowardV),
                       "bien")
    }

    func testAStrongPairBeatsAnUnseenOneOnACloserKey() throws {
        // "vie" costs 2 nats less on these taps; "plutôt vie" is never seen, "plutôt bien" often.
        XCTAssertEqual(try Self.correct("bir", letters: "bir", previous: "plutôt", trie: "vie", offsets: Self.bTowardV),
                       "bien")
    }

    func testACorrectRareWordStays() throws {
        // "bio" is two edits from "bien", the likeliest word after "plutôt", and typed right.
        XCTAssertNil(try Self.correct("bio", letters: "bio", previous: "plutôt", trie: nil, isKnown: true))
        XCTAssertNil(try Self.correct("vie", letters: "vie", previous: "la", trie: nil, isKnown: true))
    }

    func testNoWordBeforeIsHexsDecision() throws {
        let decoder = try Self.decoder()
        let keys = SpatialDecoderTests.keys(SpatialDecoderTests.azerty)
        let taps = SpatialDecoderTests.taps("bir", on: keys, offsets: Self.bTowardV)
        let hex = decoder.decide(taps: taps, typed: "bir", previous: nil, literalIsValid: false, keys: keys)
        let context = decoder.decide(taps: taps, typed: "bir", previous: nil, literalIsValid: false, keys: keys, context: true)
        XCTAssertEqual(hex, context)
    }

    func testFollowersAreTheLikeliestFirst() throws {
        let decoder = try Self.decoder()
        let model = decoder.model
        let prev = try XCTUnwrap(model.index(of: "plutôt"))
        let followers = model.followers(of: prev, limit: 32)
        XCTAssertEqual(followers.count, 32)
        XCTAssertTrue(followers.map(model.word).contains("bien"))
        let costs = followers.compactMap { model.bigramCost(prev, $0) }
        XCTAssertEqual(costs, costs.sorted())
    }

    func testEditDistanceStopsPastItsLimit() {
        func distance(_ a: String, _ b: String, _ limit: Int = 9) -> Int {
            SpatialDecoder.editDistance(Array(a), Array(b), atMost: limit)
        }
        XCTAssertEqual(distance("bir", "bien"), 2)
        XCTAssertEqual(distance("bie", "bien"), 1)
        XCTAssertEqual(distance("", "abc"), 3)
        XCTAssertEqual(distance("abcdef", "uvwxyz", 2), 3)
    }
}
