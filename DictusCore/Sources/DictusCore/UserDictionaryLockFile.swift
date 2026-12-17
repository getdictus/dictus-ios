// DictusCore/Sources/DictusCore/UserDictionaryLockFile.swift
// The file both processes lock around a learned-words write, and the stamp it carries (#1293).
import Foundation

/// The cross-process lock of the learned-words store, and the stamp of its last commit.
///
/// WHY a file lock (#1293): DictusApp and the keyboard each write the whole dictionary to
/// the App Group. With both on screen (iPad split view or Slide Over) one process's save
/// could write its stale copy over the other's change. Every write is therefore a
/// transaction: take this lock, read the store again if the other process committed since,
/// apply the change, commit, release. `flock(2)` and not `NSFileCoordinator`: TN2408 asks
/// extensions not to use file coordination, which "does not have a mechanism for handling
/// process suspensions", and names "open(O_EXLOCK) or flock()" as working. It also costs
/// 0.02 ms where a coordinated write costs 1.7 ms (`UserDictionaryReloadCostTests`, Mac).
///
/// WHY never a blocking wait: a process suspended while holding the lock is killed
/// (0xdead10cc), but not at once, and a keyboard blocked on the main thread meanwhile would
/// hang. `tryLock` polls with `LOCK_NB` a few times and gives up. The caller then keeps
/// the change in memory and commits it with the next write that gets the lock.
///
/// WHAT THE STAMP IS: 24 bytes at the start of the file, written by the process that holds
/// the lock, read by the next one: a magic number, the generation (one more per commit)
/// and a digest of the four stored maps (`UserDictionaryDigest`). The generation tells a
/// process whether the store moved since its last read, so the common case (one process
/// writing, as on every iPhone) reads nothing back. The digest tells it whether the
/// UserDefaults it just read are the ones the stamp describes: nothing documents when a
/// write by another process reaches this one's UserDefaults. The stamp lives here and not
/// in a UserDefaults key, so the stored format of the dictionary is unchanged.
///
/// Not thread-safe: `UserDictionary` calls it under its own transaction lock. The
/// descriptor stays open for the life of the object. A `flock` belongs to the open file,
/// so two threads of one process sharing it would not exclude each other: that is the
/// transaction lock's job.
final class UserDictionaryLockFile {

    /// What the last commit left in the file.
    struct Stamp: Equatable {
        /// One more on every commit, from either process. 0 before any.
        let generation: UInt64
        /// `UserDictionaryDigest` of the four maps that commit wrote, nil before any.
        let digest: UInt64?

        static let none = Stamp(generation: 0, digest: nil)
    }

    /// "DCT1293L", to tell a stamp from an empty or foreign file.
    private static let magic: UInt64 = 0x4443_5431_3239_334C

    /// The lock file in the App Group container, or nil when there is none (a Mac test
    /// host or tool, see `AppGroup.containerURL`): nothing to coordinate with there.
    ///
    /// WHY the container's root and not `Library/Caches`: the system may purge caches, and
    /// a lock file deleted while the other process holds it open would leave the two
    /// processes locking two different files.
    static var defaultURL: URL? {
        AppGroup.containerURL?.appendingPathComponent("dictus.userDictionary.lock")
    }

    let url: URL
    private let descriptor: Int32

    /// Opens (or creates) the lock file. Nil if it cannot be opened: the dictionary then
    /// writes as it did before #1293.
    init?(url: URL) {
        let descriptor = open(url.path, O_RDWR | O_CREAT | O_CLOEXEC, 0o644)
        guard descriptor >= 0 else { return nil }
        self.url = url
        self.descriptor = descriptor
    }

    deinit {
        close(descriptor)
    }

    /// Takes the lock without ever blocking: `attempts` tries `interval` apart. False when
    /// another process kept it the whole time.
    ///
    /// WHY 5 × 1 ms by default: a commit holds it about 1 ms on a Mac, so a write that lands
    /// during the other process's commit gets it on the second or third try, and a process
    /// that cannot (the other one was suspended holding it) loses at most 5 ms on the main
    /// thread before keeping its change in memory.
    func tryLock(attempts: Int = 5, interval: useconds_t = 1_000) -> Bool {
        for attempt in 0..<max(attempts, 1) {
            if flock(descriptor, LOCK_EX | LOCK_NB) == 0 { return true }
            if attempt < attempts - 1 { usleep(interval) }
        }
        return false
    }

    func unlock() {
        flock(descriptor, LOCK_UN)
    }

    /// The stamp of the last commit. `.none` for a new, empty or unreadable file.
    func readStamp() -> Stamp {
        var words: [UInt64] = [0, 0, 0]
        let size = MemoryLayout<UInt64>.size * words.count
        let read = words.withUnsafeMutableBytes { pread(descriptor, $0.baseAddress, size, 0) }
        guard read == size, UInt64(littleEndian: words[0]) == Self.magic else { return .none }
        return Stamp(generation: UInt64(littleEndian: words[1]), digest: UInt64(littleEndian: words[2]))
    }

    /// Records a commit. Called with the lock held, after the UserDefaults it describes.
    func writeStamp(_ stamp: Stamp) {
        var words: [UInt64] = [Self.magic.littleEndian, stamp.generation.littleEndian, (stamp.digest ?? 0).littleEndian]
        let size = MemoryLayout<UInt64>.size * words.count
        _ = words.withUnsafeMutableBytes { pwrite(descriptor, $0.baseAddress, size, 0) }
    }
}
