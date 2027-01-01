// DictusAppTests/UnreadableCorrectionWordTests.swift
import XCTest

/// A correction dictionary holding a word that is not valid text (#1471): the word is skipped
/// and the others are still offered. It used to raise an `NSInvalidArgumentException`, which
/// ends the keyboard; here XCTest catches it and fails the test.
///
/// Same bridge as `UnreadableNextWordTests`, whose sources this target compiles.
final class UnreadableCorrectionWordTests: XCTestCase {
    private let readable: UInt16 = 0x00E9 // é
    /// « é » with its high byte damaged: half of a surrogate pair, which is no character.
    private let unreadable: UInt16 = 0xD8E9

    func testAnUnreadableWordIsSkippedAmongTheAlternatives() throws {
        func alternatives(with letter: UInt16) throws -> [String] {
            let result = try loadedBridge(letter: letter).spellCheck("thx", maxEditDistance: 2)
            XCTAssertEqual(result?.correction, "the")
            return try XCTUnwrap(result).alternatives
        }

        // The control: this request does read the word at that place in the dictionary.
        XCTAssertEqual(try alternatives(with: readable), ["thé", "tho"])
        XCTAssertEqual(try alternatives(with: unreadable), ["tho"])
    }

    func testAnUnreadableWordIsSkippedAmongTheNearbyWords() throws {
        func nearbyWords(with letter: UInt16) throws -> [String] {
            try loadedBridge(letter: letter).nearbyWords("thx", maxEditDistance: 2, maxResults: 5)
        }

        // The control, as above.
        XCTAssertEqual(try nearbyWords(with: readable), ["the", "thé", "tho"])
        XCTAssertEqual(try nearbyWords(with: unreadable), ["the", "tho"])
    }

    /// A dictionary of « the », « th » + `letter` and « tho », the most frequent first, in the
    /// real format (`dictus_trie_format.h`, `tools/dict_builder.py`).
    private func loadedBridge(letter: UInt16) throws -> AOSPTrieBridge {
        let words: [(last: UInt16, frequency: UInt16)] = [(0x65, 30_000), (letter, 20_000), (0x6F, 10_000)]
        var file = Data("DTRI".utf8)
        file.append(contentsOf: [1, 0, 0, 0]) // version, flags
        file.append(contentsOf: [4, 0, 0, 0, 3, 0, 0, 0]) // nodes, words
        file.append(contentsOf: [0x30, 0x75, 0, 0]) // highest count: 30,000
        file.append(1) // children of the root
        file.append(Data(count: 11)) // reserved
        // « th »: several letters, children at a 2-byte offset, which is the end of this node.
        file.append(contentsOf: [0x60, 2, 0x74, 0, 0x68, 0, UInt8(words.count), 41, 0])
        XCTAssertEqual(file.count, 41)
        for word in words {
            file.append(0x10) // the end of a word
            for value in [word.last, word.frequency] {
                file.append(contentsOf: [UInt8(value & 0xFF), UInt8(value >> 8)])
            }
        }

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(UUID().uuidString)_spellcheck.dict")
        try file.write(to: url)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        let bridge = AOSPTrieBridge()
        XCTAssertTrue(bridge.loadDictionary(atPath: url.path), "the file is refused at load")
        return bridge
    }
}
