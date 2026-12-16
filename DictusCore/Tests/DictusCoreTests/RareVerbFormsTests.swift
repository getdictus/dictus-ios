// DictusCore/Tests/DictusCoreTests/RareVerbFormsTests.swift
import CoreGraphics
import XCTest
@testable import DictusCore

/// #1261, on the French trie and the French spatial model the keyboard ships. Typed
/// right, `visualises` and `visualisez` became `visualisée`, and `visualisee` became
/// `visualises`: the trie knew `visualisée` (#1016's accented forms below Lexique's
/// 40,000-word cut) but no other form of the verb, and the spatial decoder read
/// `visualisee`, which is no word, as a commoner sibling.
///
/// The space bar's chain is in the keyboard target, which `swift test` does not build.
/// These tests check the pieces of it DictusCore holds, on the shipped data: the trie's
/// `already-valid` lookup (`ShippedTrie`), the accent pass, and the spatial decoder.
/// The keyboard bench (`tools/keyboard-bench/run.sh --langs fr-1261`) types the words
/// through the whole chain.
final class RareVerbFormsTests: XCTestCase {
    private static let trie = ShippedTrie(language: "fr")

    private func trie() throws -> ShippedTrie {
        try XCTUnwrap(Self.trie, "no fr_spellcheck.dict")
    }

    // MARK: - Cases 1 and 2: a verb form typed right is a word

    func testEveryFormOfARareVerbIsAWord() throws {
        let trie = try trie()
        // What the keyboard's `already-valid` guard asks: these forms are kept as typed.
        for word in ["visualise", "visualises", "visualisez", "visualiser", "visualisé", "visualisée", "visualisées"] {
            XCTAssertTrue(trie.hasWord(word), word)
        }
    }

    func testARegularEndingLexiqueDoesNotListIsAWord() throws {
        let trie = try trie()
        // Lexique only lists the forms its corpora saw: it has `visualises` but not
        // `temporises`. The curation script derives the regular -er endings.
        for word in ["temporises", "temporisent", "temporisez", "squattes", "verbalisées"] {
            XCTAssertTrue(trie.hasWord(word), word)
        }
    }

    func testTheAccentPassKeepsAFormTypedRight() throws {
        let trie = try trie()
        // The accent pass runs before the `already-valid` guard: it must not trade a form
        // typed right for an accented sibling.
        for word in ["visualises", "visualisez"] {
            XCTAssertEqual(restoreAccents(profile: frenchProfile, word: word, provider: trie), .keepTyped, word)
        }
    }

    // MARK: - Case 3 and #1016: a form typed without its accents gets them back

    func testAFormTypedWithoutItsAccentsGetsThemBack() throws {
        let trie = try trie()
        XCTAssertEqual(restoreAccents(profile: frenchProfile, word: "visualisee", provider: trie),
                       .restore("visualis\u{00E9}e"))
        XCTAssertEqual(restoreAccents(profile: frenchProfile, word: "visualisee", previousWord: "est", provider: trie),
                       .restore("visualis\u{00E9}e"))
        // #1016's case, which must keep working.
        XCTAssertEqual(restoreAccents(profile: frenchProfile, word: "decalee", previousWord: "été", provider: trie),
                       .restore("d\u{00E9}cal\u{00E9}e"))
    }

    // MARK: - Case 3: the spatial decoder leaves the restored accent alone

    private static func decoder() throws -> SpatialDecoder {
        let path = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("DictusKeyboard/Resources/fr.hextm").path
        return SpatialDecoder(model: try XCTUnwrap(SpatialDecoderModel(path: path), "no fr.hextm"))
    }

    /// What the decoder writes for `visualisee` typed with its last e nudged by `offset`
    /// (key units), the trie having restored `visualisée`; nil leaves the trie's word.
    private static func spatial(lastTap offset: CGVector, isKnown: Bool) throws -> String? {
        let keys = SpatialDecoderTests.keys(SpatialDecoderTests.azerty)
        return SpatialCorrection.correct(
            "visualisee", previousWord: "est",
            input: SpatialCorrection.Input(taps: SpatialDecoderTests.taps("visualisee", on: keys, offsets: [9: offset]),
                                           keys: keys),
            with: try decoder(),
            facts: SpatialCorrection.Facts(isKnown: isKnown, isLearned: false, trieCorrection: "visualis\u{00E9}e")
        )?.correction
    }

    /// The last e on its right edge, toward r; on its left edge, toward z.
    private static let towardR = CGVector(dx: 0.45, dy: 0)
    private static let towardZ = CGVector(dx: -0.45, dy: 0)

    func testAnAccentOnlyRestorationMakesTheWordKnown() {
        XCTAssertTrue(SpatialCorrection.isKnown("visualisee", dictionaryKnows: false, trieCorrection: "visualis\u{00E9}e"))
        XCTAssertTrue(SpatialCorrection.isKnown("Visualisee", dictionaryKnows: false, trieCorrection: "Visualis\u{00E9}e"))
        XCTAssertTrue(SpatialCorrection.isKnown("visualisez", dictionaryKnows: true, trieCorrection: nil))
        // A trie correction that changes a letter is a typo's correction: the word is unknown.
        XCTAssertFalse(SpatialCorrection.isKnown("visualisrz", dictionaryKnows: false, trieCorrection: "visualisez"))
        XCTAssertFalse(SpatialCorrection.isKnown("visualisee", dictionaryKnows: false, trieCorrection: nil))
    }

    func testTheDecoderKeepsTheRestoredAccentOnAnOffCentreTap() throws {
        // Before #1261 the word was unknown to the decoder, which read a tap near the r as
        // `visualiser` and one near the z as `visualisez`.
        XCTAssertEqual(try Self.spatial(lastTap: Self.towardR, isKnown: false), "visualiser")
        XCTAssertEqual(try Self.spatial(lastTap: Self.towardZ, isKnown: false), "visualisez")
        // Known once its accent is back, it stays the trie's `visualisée`.
        let isKnown = SpatialCorrection.isKnown("visualisee", dictionaryKnows: false, trieCorrection: "visualis\u{00E9}e")
        XCTAssertNil(try Self.spatial(lastTap: Self.towardR, isKnown: isKnown))
        XCTAssertNil(try Self.spatial(lastTap: Self.towardZ, isKnown: isKnown))
    }
}
