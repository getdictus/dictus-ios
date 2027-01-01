// DictusAppTests/UnreadableNextWordTests.swift
import XCTest

/// A next-word file holding a word that is not valid UTF-8 (#1471): the word is skipped and
/// the others are still suggested. It used to raise an `NSInvalidArgumentException`, which
/// ends the keyboard; here XCTest catches it and fails the test.
///
/// `AOSPTrieBridge` belongs to the keyboard extension, which a unit test cannot import, so
/// this target compiles its sources.
final class UnreadableNextWordTests: XCTestCase {
    private typealias Prediction = (word: [UInt8], score: UInt16)

    private let readable = Array("cédé".utf8)
    /// « cédé » in Latin-1: in UTF-8, 0xE9 announces two more bytes that are not there.
    private let unreadable: [UInt8] = [0x63, 0xE9, 0x64, 0xE9]

    func testAnUnreadableWordIsSkippedAfterOneWord() throws {
        func predictions(with word: [UInt8]) throws -> [String] {
            let bridge = try loadedBridge(
                bigrams: ["bonjour": [(Array("madame".utf8), 300), (word, 200), (Array("monsieur".utf8), 100)]],
                trigrams: [:]
            )
            return bridge.predict(afterWord: "bonjour", maxResults: 3)
        }

        // The control: this request does read the word at that place in the file.
        XCTAssertEqual(try predictions(with: readable), ["madame", "cédé", "monsieur"])
        XCTAssertEqual(try predictions(with: unreadable), ["madame", "monsieur"])
    }

    func testAnUnreadableWordIsSkippedAfterTwoWords() throws {
        func predictions(with word: [UInt8]) throws -> [String] {
            let bridge = try loadedBridge(
                bigrams: ["suis": [(Array("content".utf8), 100)]],
                trigrams: ["je\0suis": [(Array("parti".utf8), 300), (word, 200)]]
            )
            return bridge.predict(afterWord1: "je", word2: "suis", maxResults: 3)
        }

        // The control, as above; « content » comes from the pair of the last word alone.
        XCTAssertEqual(try predictions(with: readable), ["parti", "cédé", "content"])
        XCTAssertEqual(try predictions(with: unreadable), ["parti", "content"])
    }

    // MARK: - A tiny file in the real format (`dictus_ngram_format.h`, `tools/ngram_builder.py`)

    private func loadedBridge(
        bigrams: [String: [Prediction]],
        trigrams: [String: [Prediction]]
    ) throws -> AOSPTrieBridge {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(UUID().uuidString)_ngrams.dict")
        try ngramFile(bigrams: bigrams, trigrams: trigrams).write(to: url)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        let bridge = AOSPTrieBridge()
        XCTAssertTrue(bridge.loadNgrams(atPath: url.path), "the file is refused at load")
        return bridge
    }

    private func ngramFile(bigrams: [String: [Prediction]], trigrams: [String: [Prediction]]) -> Data {
        var strings = Data()
        let bigramSection = section(bigrams, strings: &strings)
        let trigramSection = section(trigrams, strings: &strings)
        let headerSize = 32

        var file = Data("NGRM".utf8)
        file.append(littleEndian: UInt16(1)) // version
        file.append(littleEndian: UInt16(0)) // flags
        file.append(littleEndian: UInt32(bigrams.count))
        file.append(littleEndian: UInt32(trigrams.count))
        file.append(littleEndian: UInt32(headerSize))
        file.append(littleEndian: UInt32(headerSize + bigramSection.count))
        file.append(littleEndian: UInt32(headerSize + bigramSection.count + trigramSection.count))
        file.append(littleEndian: UInt32(strings.count))
        return file + bigramSection + trigramSection + strings
    }

    /// Entries sorted by key hash, their words added to the string table.
    private func section(_ entries: [String: [Prediction]], strings: inout Data) -> Data {
        var data = Data()
        for (hash, predictions) in entries.map({ (fnv1a($0.key), $0.value) }).sorted(by: { $0.0 < $1.0 }) {
            data.append(littleEndian: hash)
            data.append(UInt8(predictions.count))
            for prediction in predictions {
                data.append(littleEndian: UInt32(strings.count))
                data.append(littleEndian: prediction.score)
                strings.append(contentsOf: prediction.word + [0])
            }
        }
        return data
    }

    private func fnv1a(_ key: String) -> UInt32 {
        key.utf8.reduce(0x811c_9dc5) { ($0 ^ UInt32($1)) &* 0x0100_0193 }
    }
}

private extension Data {
    mutating func append<Value: FixedWidthInteger>(littleEndian value: Value) {
        Swift.withUnsafeBytes(of: value.littleEndian) { append(contentsOf: $0) }
    }
}
