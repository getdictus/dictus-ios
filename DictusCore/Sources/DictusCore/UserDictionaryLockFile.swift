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
/// WHAT THE STAMP IS: 56 bytes at the start of the file, written by the process that holds
/// the lock, read by the next one: a magic number, the generation (one more per commit), a
/// digest of the four stored maps (`UserDictionaryDigest`), then two notes for the next
/// process. The first is the "writing" mark: set before a commit touches UserDefaults,
/// cleared by its final stamp, so finding it means a commit was cut short. The second is
/// the late read being watched (`LateRead`). A 24-byte file has neither. The generation tells a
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
        /// A commit started writing UserDefaults after this stamp and never finished.
        var isWriting = false
        /// Contents that do not match `digest`, and since when they have been read.
        var lateRead: LateRead?

        static let none = Stamp(generation: 0, digest: nil)
    }

    /// What UserDefaults showed instead of the stamped contents, first seen at `since`. Kept
    /// in the file and not in memory: a keyboard may live a few seconds only, and the next
    /// one has to go on counting from there (`UserDictionary.lateReadLimit`).
    struct LateRead: Equatable {
        let digest: UInt64
        /// Milliseconds since 1970: the one clock two processes share.
        let since: UInt64
    }

    /// Words of the file: magic, generation, digest, writing mark, then the late read's
    /// digest, date and generation. That last one is there for a build of this branch that
    /// stamps 24 bytes and would leave an older note behind.
    private static let wordCount = 7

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
        var words = [UInt64](repeating: 0, count: Self.wordCount)
        let read = words.withUnsafeMutableBytes { pread(descriptor, $0.baseAddress, $0.count, 0) }
        // The first three words are enough: what a shorter file lacks stays 0, "no note".
        guard read >= 3 * MemoryLayout<UInt64>.size, UInt64(littleEndian: words[0]) == Self.magic else { return .none }
        words = words.map(UInt64.init(littleEndian:))
        var stamp = Stamp(generation: words[1], digest: words[2], isWriting: words[3] != 0)
        if words[5] != 0, words[6] == stamp.generation {
            stamp.lateRead = LateRead(digest: words[4], since: words[5])
        }
        return stamp
    }

    /// Writes `stamp`, in one write. False if it did not reach the file whole. Called with
    /// the lock held.
    func writeStamp(_ stamp: Stamp) -> Bool {
        let words = [
            Self.magic, stamp.generation, stamp.digest ?? 0, stamp.isWriting ? 1 : 0,
            stamp.lateRead?.digest ?? 0, stamp.lateRead?.since ?? 0, stamp.lateRead == nil ? 0 : stamp.generation
        ].map(\.littleEndian)
        return words.withUnsafeBytes { pwrite(descriptor, $0.baseAddress, $0.count, 0) == $0.count }
    }
}
