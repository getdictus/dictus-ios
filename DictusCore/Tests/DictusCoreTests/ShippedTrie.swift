// DictusCore/Tests/DictusCoreTests/ShippedTrie.swift
import Foundation
@testable import DictusCore

/// A trie the keyboard ships (`DictusKeyboard/Resources/<lang>_spellcheck.dict`), read
/// in Swift for the tests: the C++ reader is in the keyboard target, which `swift test`
/// does not build. Answers what `AOSPTrieEngine` answers for a word: whether the trie has
/// it and its stored frequency, through the same `traverse` walk as `dictus_trie.cpp`.
///
/// The DTRI format is `tools/dict_builder.py`'s: a 32-byte header, then the nodes in
/// breadth-first order, siblings contiguous. A node is a flags byte, a character count
/// when it holds several characters, its UTF-16 characters, a frequency when it ends a
/// word, and, when it has children, their count and the offset of the first.
struct ShippedTrie: FrequencyProvider {
    private let data: [UInt8]

    init?(language: String) {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("DictusKeyboard/Resources/\(language)_spellcheck.dict")
        guard let bytes = try? Data(contentsOf: url), bytes.count > 32, bytes.starts(with: Array("DTRI".utf8)) else {
            return nil
        }
        data = Array(bytes)
    }

    /// The header's largest corpus count, which the stored frequencies are scaled to.
    var maxCount: UInt32 { u32(16) }
    private var rootChildCount: Int { Int(data[20]) }

    private struct Node {
        var chars: [UInt16] = []
        var isTerminal = false
        var frequency: UInt16 = 0
        var childCount = 0
        var childrenOffset = 0
        var size = 0
    }

    private func u16(_ at: Int) -> UInt16 { UInt16(data[at]) | UInt16(data[at + 1]) << 8 }
    private func u32(_ at: Int) -> UInt32 {
        UInt32(data[at]) | UInt32(data[at + 1]) << 8 | UInt32(data[at + 2]) << 16 | UInt32(data[at + 3]) << 24
    }

    private func node(at offset: Int) -> Node {
        var node = Node()
        let flags = data[offset]
        var p = offset + 1
        let count: Int
        if flags & 0x20 != 0 {
            count = Int(data[p])
            p += 1
        } else {
            count = 1
        }
        node.chars = (0..<count).map { u16(p + 2 * $0) }
        p += 2 * count
        if flags & 0x10 != 0 {
            node.isTerminal = true
            node.frequency = u16(p)
            p += 2
        }
        let pointerSize = [0, 2, 3, 4][Int(flags >> 6)]
        if pointerSize > 0 {
            node.childCount = Int(data[p])
            p += 1
            node.childrenOffset = (0..<pointerSize).reduce(0) { $0 | Int(data[p + $1]) << (8 * $1) }
            p += pointerSize
        }
        node.size = p - offset
        return node
    }

    /// The stored frequency of `word`, 0 when the trie does not have it: `Trie::traverse`.
    func frequency(of word: String) -> UInt16 {
        let chars = Array(word.utf16)
        guard !chars.isEmpty else { return 0 }
        var offset = 32
        var siblings = rootChildCount
        var position = 0
        while position < chars.count {
            var found = false
            for _ in 0..<siblings {
                let candidate = node(at: offset)
                if candidate.chars.first == chars[position] {
                    let end = position + candidate.chars.count
                    guard end <= chars.count, Array(chars[position..<end]) == candidate.chars else { return 0 }
                    position = end
                    if position == chars.count { return candidate.isTerminal ? candidate.frequency : 0 }
                    guard candidate.childCount > 0 else { return 0 }
                    offset = candidate.childrenOffset
                    siblings = candidate.childCount
                    found = true
                    break
                }
                offset += candidate.size
            }
            if !found { return 0 }
        }
        return 0
    }

    var isReady: Bool { true }
    func wordExists(_ word: String) -> Bool { frequency(of: word) > 0 }
    var frequencyScale: FrequencyScale { .logNormalized(maxCount: maxCount) }
}
