// DictusCore/Sources/DictusCore/KeyTargets/NextLetterPrior.swift
// How much dictionary word frequency lies under a prefix, read from the `<lang>_spellcheck.dict`
// the keyboard already ships: the language half of key-target resizing (#949).
//
// Ported from the #949 spike (`PrefixMass` in tools/keyboard-bench/KeyTargetModel.swift,
// PR #973); the measurements are in docs/research/949-key-targets/.
import Darwin
import Foundation

/// Answers "how likely is each next letter after this prefix" from the spellcheck trie.
///
/// The file is the AOSP-style trie `DictusKeyboard/Vendored/AOSPTrie` reads (format:
/// `dictus_trie_format.h`, written by `tools/dict_builder.py`). Each word stores
/// `65535 · ln(1 + count) / ln(1 + maxCount)`; `mass` turns that back into a count before
/// summing, so a prefix weighs what its words weigh in the corpus.
///
/// WHY a second read-only mapping of the file and not a pointer into the C++ engine's:
/// the engine unmaps its trie on every language switch, on a background queue, so a
/// borrowed pointer could outlive the pages under it. Two `MAP_PRIVATE`, `PROT_READ`
/// mappings of the same file share the same clean, file-backed pages: iOS does not count
/// them against the keyboard's memory limit (~177 MB measured on iPhone 15 Pro Max (#992), varies by device), and no byte of the dictionary is copied. The only
/// heap this adds is `firstLetter`, a few dozen numbers.
///
/// Immutable once built, so it is read from any thread.
public final class NextLetterPrior: @unchecked Sendable {

    /// The summed frequency under a prefix, and the trie nodes the lookup visited: the
    /// device-independent cost the bench reports.
    public struct Mass: Equatable {
        public let value: Double
        public let visited: Int
    }

    private let base: UnsafeRawPointer
    private let size: Int
    private let rootCount: Int
    private let logMax: Double
    /// Mass under each one- and two-letter prefix (folded), summed once at load: a few
    /// hundred numbers. Without them the first letter of every word walks a whole
    /// first-letter subtree (up to 18 000 nodes) and the second letter its two-letter
    /// subtrees (up to 4 800 nodes on the bench), the slowest taps the spike measured.
    private var firstLetter: [UInt16: Double] = [:]
    private var twoLetters: [UInt32: Double] = [:]

    /// Nil when the file is missing, too short, or not a `DTRI` trie. A language without
    /// a dictionary therefore has no prior, and the keyboard keeps today's hit test.
    ///
    /// Walks the whole trie once, for `firstLetter`: a few milliseconds, so build it off
    /// the main thread.
    public init?(path: String) {
        let fd = open(path, O_RDONLY)
        guard fd >= 0 else { return nil }
        defer { close(fd) }
        var info = stat()
        guard fstat(fd, &info) == 0, info.st_size > 32 else { return nil }
        let size = Int(info.st_size)
        guard let mapped = mmap(nil, size, PROT_READ, MAP_PRIVATE, fd, 0), mapped != MAP_FAILED else { return nil }
        let base = UnsafeRawPointer(mapped)
        // "DTRI", little-endian.
        guard base.loadUnaligned(as: UInt32.self) == 0x4952_5444 else {
            munmap(mapped, size)
            return nil
        }
        self.base = base
        self.size = size
        let maxFreq = base.loadUnaligned(fromByteOffset: 16, as: UInt32.self)
        rootCount = Int(base.load(fromByteOffset: 20, as: UInt8.self))
        logMax = log(1 + Double(UInt32(littleEndian: maxFreq)))
        var offset = 32
        for _ in 0..<rootCount {
            guard let node = node(at: offset) else { break }
            _ = tabulate(node, path: [])
            offset += node.size
        }
    }

    /// The subtree mass of `node`, whose word so far is `path` (folded, its first two
    /// letters at most), added to the one- and two-letter tables at the node that reaches
    /// each length: every word reaches it at exactly one node, so each table holds the sum
    /// a walk under that prefix would give, added in the same order.
    private func tabulate(_ node: Node, path: [UInt16]) -> Double {
        var path = path
        var reached: [Int] = []
        for i in 0..<node.charCount where path.count < 2 {
            path.append(KeyTargetFold.fold(u16(node.charsOffset + 2 * i)))
            reached.append(path.count)
        }
        var total = node.terminal ? count(node.frequency) : 0
        var offset = node.childrenOffset
        if path.count < 2 {
            for _ in 0..<node.childCount {
                guard let child = self.node(at: offset) else { break }
                total += tabulate(child, path: path)
                offset += child.size
            }
        } else {
            var visited = 0
            for _ in 0..<node.childCount {
                guard let child = self.node(at: offset) else { break }
                total += subtree(child, &visited)
                offset += child.size
            }
        }
        if reached.contains(1) { firstLetter[path[0], default: 0] += total }
        if reached.contains(2) { twoLetters[UInt32(path[0]) << 16 | UInt32(path[1]), default: 0] += total }
        return total
    }

    deinit {
        munmap(UnsafeMutableRawPointer(mutating: base), size)
    }

    /// Summed corpus frequency of every dictionary word whose folded form starts with
    /// `prefix`, given folded (`KeyTargetFold`). Accents are folded on the dictionary side
    /// too, because the typist types `tres` for `très`.
    public func mass(_ prefix: [UInt16]) -> Mass {
        if prefix.isEmpty { return Mass(value: 0, visited: 0) }
        if prefix.count == 1 { return Mass(value: firstLetter[prefix[0]] ?? 0, visited: 0) }
        if prefix.count == 2 {
            return Mass(value: twoLetters[UInt32(prefix[0]) << 16 | UInt32(prefix[1])] ?? 0, visited: 0)
        }
        return walk(prefix)
    }

    /// `mass` without the load-time tables: the trie walked from its root. Internal, so the
    /// tests can hold the tables to it.
    func walk(_ prefix: [UInt16]) -> Mass {
        var visited = 0
        let value = prefix.withUnsafeBufferPointer { siblings(at: 32, count: rootCount, $0, 0, &visited) }
        return Mass(value: value, visited: visited)
    }

    // MARK: - Trie walk
    //
    // Written for an unoptimised build too: a Debug build (the one installed on a test
    // iPhone) compiles DictusCore at -Onone, where an array literal is a heap allocation,
    // a `for … in` range a generic iterator and an `ArraySlice` a copy. With those, the walk
    // cost ~0.8 µs a node there (#949: 420 µs for a three-letter prefix on the simulator,
    // against 12 µs at p95 for the optimised bench), so it uses `while` loops, plain
    // integers and a buffer pointer instead. A Release build reads the same.

    private struct Node {
        var charsOffset: Int
        var charCount: Int
        var terminal: Bool
        var frequency: UInt16
        var childCount: Int
        var childrenOffset: Int
        var size: Int
    }

    private func u16(_ at: Int) -> UInt16 {
        UInt16(littleEndian: base.loadUnaligned(fromByteOffset: at, as: UInt16.self))
    }

    private func byte(_ at: Int) -> UInt8 { base.load(fromByteOffset: at, as: UInt8.self) }

    /// The node at `offset`, or nil when it would run past the end of the file: a
    /// damaged dictionary types as if it had no word there, it never reads past the map.
    private func node(at offset: Int) -> Node? {
        guard offset >= 32, offset < size else { return nil }
        let flags = byte(offset)
        var cursor = offset + 1
        var count = 1
        if flags & 0x20 != 0 {
            guard cursor < size else { return nil }
            count = Int(byte(cursor))
            cursor += 1
        }
        let charsOffset = cursor
        cursor += 2 * count
        let terminal = flags & 0x10 != 0
        var frequency: UInt16 = 0
        if terminal {
            guard cursor + 2 <= size else { return nil }
            frequency = u16(cursor)
            cursor += 2
        }
        // Bits 7-6: no children, or a 2-, 3- or 4-byte pointer to them.
        let sizeBits = Int(flags & 0xC0) >> 6
        let pointerSize = sizeBits == 0 ? 0 : sizeBits + 1
        var childCount = 0
        var childrenOffset = 0
        if pointerSize > 0 {
            guard cursor + 1 + pointerSize <= size else { return nil }
            childCount = Int(byte(cursor))
            cursor += 1
            var i = 0
            while i < pointerSize {
                childrenOffset |= Int(byte(cursor + i)) << (8 * i)
                i += 1
            }
            cursor += pointerSize
        }
        guard cursor <= size else { return nil }
        return Node(charsOffset: charsOffset, charCount: count, terminal: terminal, frequency: frequency,
                    childCount: childCount, childrenOffset: childrenOffset, size: cursor - offset)
    }

    private func count(_ stored: UInt16) -> Double {
        stored == 0 ? 0 : exp(Double(stored) / 65535 * logMax) - 1
    }

    /// The mass under `prefix[from...]` among the `count` siblings at `offset`.
    private func siblings(
        at offset: Int, count: Int, _ prefix: UnsafeBufferPointer<UInt16>, _ from: Int, _ visited: inout Int
    ) -> Double {
        var total = 0.0
        var offset = offset
        var left = count
        while left > 0 {
            guard let node = node(at: offset) else { break }
            visited += 1
            total += matching(node, prefix, from, &visited)
            offset += node.size
            left -= 1
        }
        return total
    }

    private func matching(_ node: Node, _ prefix: UnsafeBufferPointer<UInt16>, _ from: Int, _ visited: inout Int) -> Double {
        var at = from
        var i = 0
        while i < node.charCount, at < prefix.count {
            if KeyTargetFold.fold(u16(node.charsOffset + 2 * i)) != prefix[at] { return 0 }
            at += 1
            i += 1
        }
        if at == prefix.count { return subtree(node, &visited) }
        return node.childCount > 0 ? siblings(at: node.childrenOffset, count: node.childCount, prefix, at, &visited) : 0
    }

    private func subtree(_ node: Node, _ visited: inout Int) -> Double {
        var total = node.terminal ? count(node.frequency) : 0
        var offset = node.childrenOffset
        var left = node.childCount
        while left > 0 {
            guard let child = self.node(at: offset) else { break }
            visited += 1
            total += subtree(child, &visited)
            offset += child.size
            left -= 1
        }
        return total
    }
}

/// Lowercase, accents removed, one UTF-16 unit in and one out, over Latin-1 and Latin
/// Extended-A, and `ẞ` to `ß`; any other unit is its own fold. `ß` stays `ß`: it folds to two letters.
public enum KeyTargetFold {
    private static let table: [UInt16] = (0..<0x180).map { (code: Int) -> UInt16 in
        guard let scalar = Unicode.Scalar(code) else { return UInt16(code) }
        let base = String(scalar).folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil).utf16
        return base.count == 1 ? base[base.startIndex] : UInt16(code)
    }

    /// Capital sharp S (U+1E9E), which a shifted long press on `s` types: outside the table,
    /// it would stay itself, and `STRAẞ` would match no `straße` of the German trie.
    private static let capitalSharpS: UInt16 = 0x1E9E
    private static let sharpS: UInt16 = 0x00DF

    public static func fold(_ unit: UInt16) -> UInt16 {
        if unit == capitalSharpS { return sharpS }
        return Int(unit) < table.count ? table[Int(unit)] : unit
    }

    public static func folded(_ text: String) -> [UInt16] {
        text.precomposedStringWithCanonicalMapping.utf16.map(fold)
    }
}
