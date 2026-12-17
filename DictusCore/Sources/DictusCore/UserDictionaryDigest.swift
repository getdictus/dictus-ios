// DictusCore/Sources/DictusCore/UserDictionaryDigest.swift
// A digest of the four stored learned-words maps, the same in both processes (#1293).
import Foundation

/// A 64-bit digest of the learned-words store, which the committing process writes into
/// the lock file and the next reader compares with what UserDefaults gave it
/// (`UserDictionaryLockFile`).
///
/// WHY not `Hasher`: it is seeded per process, and the whole point is that two processes
/// compute the same number. This one depends on the bytes only.
///
/// WHY a wrapping sum of per-entry hashes: a dictionary has no order, and sorting a
/// thousand keys on every commit would cost more than hashing them. A sum does not depend
/// on the order, and an entry that changes, appears or goes changes it.
///
/// WHY eight bytes at a time: the committing process computes it on every write, at every
/// word boundary. Byte by byte over `String.utf8` cost 3.7 ms on a full store in a Debug
/// build on a Mac; eight bytes at a time over the contiguous UTF-8, 0.4 ms. It is a
/// checksum against a stale read, not a cryptographic hash: a multiply-xorshift mix per
/// word is enough.
enum UserDictionaryDigest {

    private static let prime: UInt64 = 0x0000_0100_0000_01b3

    static func digest(
        words: [String: Int],
        lastUsed: [String: Int],
        pending: [String: Int],
        casings: [String: String]
    ) -> UInt64 {
        // A different seed per map, so the same entry in two maps does not cancel out.
        var digest = map(words, seed: 1)
        digest = mix(digest, map(lastUsed, seed: 2))
        digest = mix(digest, map(pending, seed: 3))
        digest = mix(digest, map(casings, seed: 4))
        return digest
    }

    @inline(__always)
    private static func mix(_ hash: UInt64, _ word: UInt64) -> UInt64 {
        var mixed = (hash ^ word) &* prime
        mixed ^= mixed >> 29
        return mixed
    }

    private static func map(_ map: [String: Int], seed: UInt64) -> UInt64 {
        var sum = mix(seed, UInt64(truncatingIfNeeded: map.count))
        for (key, value) in map {
            sum &+= mix(hash(key, seed: seed), UInt64(bitPattern: Int64(value)))
        }
        return sum
    }

    private static func map(_ map: [String: String], seed: UInt64) -> UInt64 {
        var sum = mix(seed, UInt64(truncatingIfNeeded: map.count))
        for (key, value) in map {
            sum &+= hash(value, seed: hash(key, seed: seed))
        }
        return sum
    }

    /// The bytes of `string`'s UTF-8, eight at a time, and its length (so "ab" + "c" and
    /// "a" + "bc" differ once chained).
    private static func hash(_ string: String, seed: UInt64) -> UInt64 {
        var string = string
        return string.withUTF8 { utf8 in
            let bytes = UnsafeRawBufferPointer(utf8)
            var hash = mix(seed, UInt64(bytes.count))
            var offset = 0
            while offset + 8 <= bytes.count {
                hash = mix(hash, bytes.loadUnaligned(fromByteOffset: offset, as: UInt64.self))
                offset += 8
            }
            var tail: UInt64 = 0
            var shift: UInt64 = 0
            while offset < bytes.count {
                tail |= UInt64(bytes[offset]) << shift
                shift += 8
                offset += 1
            }
            return mix(hash, tail)
        }
    }
}
