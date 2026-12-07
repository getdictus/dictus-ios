// DictusCore/Tests/DictusCoreTests/TranspositionTests.swift
import CoreGraphics
import XCTest
@testable import DictusCore

/// Two adjacent letters typed in the wrong order (#1110): one cheap edit, cheaper than a
/// neighbouring key, in the trie's costs and in the spatial decoder. Pierre's device case
/// (grouped test build 2.1.0 (45), 2026-11-28): `desgin` came out `destin`.
///
/// The spatial cases type on the key centres of `SpatialDecoderTests`' grid, the trie
/// proposing what it proposes on develop for the same letters.
final class TranspositionTests: XCTestCase {

    // MARK: - The trie's cost

    /// The scorer charges a swap less than a substitution between any two keys of any
    /// layout: 0.70 was dearer than a neighbouring key, so `desgin` reached `destin`
    /// (g for t, 0.41) for less than `design`.
    func testASwapCostsLessThanAnyNeighbouringKey() {
        for layout in LayoutType.allCases {
            let table = KeyboardProximity.costTable(for: layout)
            var cheapest = Float.infinity
            for row in 0..<table.count {
                for column in 0..<table.count where row != column {
                    cheapest = min(cheapest, table.distances[row * table.count + column])
                }
            }
            XCTAssertLessThan(KeyboardProximity.transpositionCost, cheapest, "\(layout)")
        }
        XCTAssertGreaterThan(KeyboardProximity.transpositionCost, 0)
    }

    // MARK: - The spatial decoder

    private static func decoder(_ language: String) throws -> SpatialDecoder {
        let path = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("DictusKeyboard/Resources/\(language).hextm").path
        return SpatialDecoder(model: try XCTUnwrap(SpatialDecoderModel(path: path), "no \(language).hextm"))
    }

    /// The space bar's correction of `word` typed on its key centres, or nil when the word
    /// is left to the rest of the engine.
    private static func correct(
        _ word: String, previous: String?, trie: String?, isKnown: Bool = false, language: String = "fr"
    ) throws -> String? {
        let keys = SpatialDecoderTests.keys(language == "fr" ? SpatialDecoderTests.azerty : SpatialDecoderTests.qwerty)
        return SpatialCorrection.correct(
            word, previousWord: previous,
            input: SpatialCorrection.Input(taps: SpatialDecoderTests.taps(word, on: keys), keys: keys),
            with: try decoder(language),
            facts: SpatialCorrection.Facts(isKnown: isKnown, isLearned: false, trieCorrection: trie)
        )?.correction
    }

    func testDesginIsDesign() throws {
        // After "le", "le destin" is the commoner pair, and a swap at 5 nats did not make up
        // for it against g read as t: the decoder agreed with the trie's "destin".
        XCTAssertEqual(try Self.correct("desgin", previous: "le", trie: "destin"), "design")
        XCTAssertEqual(try Self.correct("desgin", previous: nil, trie: "destin"), "design")
        XCTAssertEqual(try Self.correct("desgin", previous: "nouveau", trie: "destin"), "design")
        XCTAssertEqual(try Self.correct("desgin", previous: "my", trie: "design", language: "en"), "design")
    }

    func testTmepsIsTemps() throws {
        XCTAssertEqual(try Self.correct("tmeps", previous: "le", trie: "temps"), "temps")
        XCTAssertEqual(try Self.correct("tmeps", previous: nil, trie: "temps"), "temps")
    }

    func testCmomeIsComme() throws {
        XCTAssertEqual(try Self.correct("cmome", previous: "beau", trie: "comme"), "comme")
        XCTAssertEqual(try Self.correct("cmome", previous: nil, trie: "comme"), "comme")
    }

    /// Only a reading that is the typed keys with one pair swapped is a lone swap: "chères"
    /// for "cheese" adds an accent, changes a key and swaps, and keeps Hex's price.
    func testOnlyALoneSwapIsCheap() throws {
        let decoder = try Self.decoder("fr")
        let keys = SpatialDecoderTests.keys(SpatialDecoderTests.azerty)
        func discount(_ reading: String, typed: String) throws -> Double {
            let costs = SpatialDecoderTests.taps(typed, on: keys).map { decoder.tapCosts(at: $0, keys: keys) }
            return decoder.loneSwapDiscount(try XCTUnwrap(decoder.model.encode(reading)), costs: costs)
        }
        let saved = decoder.parameters.transpositionCost - decoder.parameters.loneTranspositionCost
        XCTAssertGreaterThan(saved, 0)
        XCTAssertEqual(try discount("design", typed: "desgin"), saved)
        XCTAssertEqual(try discount("temps", typed: "tmeps"), saved)
        XCTAssertEqual(try discount("crème", typed: "cerme"), saved, "an accent put in is no change")
        XCTAssertEqual(try discount("chères", typed: "cheese"), 0)
        XCTAssertEqual(try discount("destin", typed: "desgin"), 0)
        XCTAssertEqual(try discount("desgin", typed: "desgin"), 0)
    }

    /// A word typed right whose two letters swapped make a commoner word stays as typed:
    /// "lion" is not "loin", "form" is not "from".
    func testATypedWordIsNotSwappedForACommonerOne() throws {
        XCTAssertNil(try Self.correct("lion", previous: "le", trie: nil, isKnown: true))
        XCTAssertNil(try Self.correct("form", previous: "the", trie: nil, isKnown: true, language: "en"))
    }

    func testMoreTypedWordsAreNotSwapped() throws {
        XCTAssertNil(try Self.correct("maire", previous: "le", trie: nil, isKnown: true))
        XCTAssertNil(try Self.correct("mine", previous: "la", trie: nil, isKnown: true))
        XCTAssertNil(try Self.correct("trial", previous: "the", trie: nil, isKnown: true, language: "en"))
        XCTAssertNil(try Self.correct("quiet", previous: "a", trie: nil, isKnown: true, language: "en"))
        XCTAssertNil(try Self.correct("sign", previous: "can", trie: nil, isKnown: true, language: "en"))
    }
}
