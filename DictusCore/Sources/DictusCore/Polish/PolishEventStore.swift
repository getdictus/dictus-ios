// DictusCore/Sources/DictusCore/Polish/PolishEventStore.swift
// The polish debug ring's file, shared by the two processes that now write it (#361).
import Foundation

/// One observable polish event for the debug screen and export pipeline.
///
/// `polished` is `nil` when the engine never produced an output (skipped,
/// cancelled, engine failure). When the guardrail rejected the polished
/// output, `polished` still carries the engine's response so the developer
/// can see *what* was rejected.
public struct PolishDebugEntry: Identifiable, Sendable, Codable {
    public let id: UUID
    public let timestamp: Date
    /// **The speech engine's own output**, before anything in this app touched it.
    ///
    /// Not the polish's input since #80: the custom-vocabulary pass rewrites the
    /// transcript before the polish sees it, and for a while this field carried the
    /// rewritten text. That mattered beyond readability — #80's corpus has to be
    /// mined from these exports, so the more the feature was used the less the
    /// export said about what the engines actually produce. A feature must not
    /// corrupt the record its own validation depends on.
    public let raw: String

    /// What the polish actually ran on, when the vocabulary pass changed something
    /// (#80). Nil when it changed nothing, which is every event written before that
    /// feature and every dictation by a user who has stored no terms — so an export
    /// with no vocabulary in play is byte-identical to what it always was.
    public let vocabularyCorrected: String?

    public let polished: String?
    public let metrics: PolishMetrics

    /// Which process produced this event: `"<KBD>"` or `"<APP>"` (#361 decision 8).
    ///
    /// WHY it is not cosmetic: the whole #315 investigation rested on being able to
    /// read `appState` in the captures. After polish moved into the keyboard, an
    /// export with no `rateLimited` in it could equally mean the keyboard is not
    /// rate-limited or that little dictating happened, and nothing on the event
    /// would say which. The marker is what makes decision 13's acceptance
    /// criterion — zero `rateLimited` marked `<KBD>` over a dense session — a
    /// thing a reader can check rather than infer.
    ///
    /// WHY the angle brackets are stored rather than added at render time: the
    /// persistent log already writes `<KBD>` / `<APP>`, and one spelling across
    /// both artefacts means one grep answers the question in either of them.
    ///
    /// Optional because the ring holds seven days of events and the ones written
    /// before this build carry no key. Absent means "written by a build where only
    /// the app could write", which is `<APP>` — but it is left absent rather than
    /// backfilled, so an export never claims a fact it did not record.
    public let writer: String?

    /// The clear number the dictation was handed over under (`SharedKeys.clearNumber`), absent
    /// for 0. "Clear history" empties the journal, and a keyboard can write the line of an
    /// earlier dictation after that: its number is what tells (#1441).
    public internal(set) var clearNumber: Int?

    /// The same event under a clear number; 0 is written as none.
    public func numbered(_ number: Int?) -> PolishDebugEntry {
        var entry = self
        entry.clearNumber = number.flatMap { $0 > 0 ? $0 : nil }
        return entry
    }

    /// The marker for the process calling this, read off `PersistentLog.source` so
    /// the two artefacts cannot disagree about who wrote what.
    public static var currentWriter: String { "<\(PersistentLog.source)>" }

    public init(raw: String,
                vocabularyCorrected: String? = nil,
                polished: String?,
                metrics: PolishMetrics,
                writer: String = PolishDebugEntry.currentWriter) {
        self.id = UUID()
        self.timestamp = Date()
        self.raw = raw
        self.vocabularyCorrected = vocabularyCorrected
        self.polished = polished
        self.metrics = metrics
        self.writer = writer
    }
}

/// The on-disk half of the polish debug ring: one JSON Lines file in the App Group
/// container, and the primitives that read and write it.
///
/// The original sketch kept events in memory only on the assumption that
/// round-1 iteration would happen within a single session. Real-device testing
/// killed that assumption: an app kill (deliberate, or iOS terminating a
/// backgrounded extension host) wipes every event Pierre is trying to ship for
/// analysis — defeating the iteration loop. Persisting locally matches what
/// `PersistentLog` already does for debug logs.
///
/// ### Two writers, one destructive owner (#361 decision 8)
///
/// Since polish moved into the keyboard, both processes append here. Only DictusApp
/// prunes, rewrites, clears and exports, so every destructive operation stays
/// single-writer and the concurrency story does not change. The keyboard's whole
/// interaction with this file is `append`, which deliberately does not bootstrap:
/// a read of the seven-day window would pull the entire file into a process living
/// under a memory ceiling (~177 MB measured on iPhone 15 Pro Max (#992), varies by device), which is the one thing the extension cannot afford.
///
/// Appends go through `NSFileCoordinator`, for the reason `PersistentLog` does:
/// `FileHandle(forWritingTo:)` seeks and writes as two steps, and two processes
/// doing that on the same file can interleave a line into the middle of another.
///
/// Privacy stance: `raw` and `polished` are user dictation text. They never
/// leave the device — the file lives in the App Group container, and the
/// export-to-share flow is explicitly user-triggered. Behavior is identical to
/// `PersistentLog`, which already stores transcription metadata in the same
/// container.
public enum PolishEventStore {

    public static let retentionPeriod: TimeInterval = 7 * 24 * 3600
    static let fileName = "polish_events.jsonl"

    public static var fileURL: URL? {
        AppGroup.containerURL?.appendingPathComponent(fileName)
    }

    // MARK: - Append (both processes)

    /// Append one event. Never reads the file, never prunes it, never allocates
    /// more than the one encoded line — the contract the keyboard depends on.
    ///
    /// Nothing is written for a dictation from before the last "Clear history". The number is
    /// read once the file is ours: a clear moves it before it empties the file, so the line is
    /// either refused here or emptied with the rest (#1448).
    public static func append(_ entry: PolishDebugEntry) {
        guard let url = fileURL else { return }
        append(entry, to: url)
    }

    static func append(_ entry: PolishDebugEntry, to url: URL, defaults: UserDefaults = AppGroup.defaults) {
        guard let data = try? encoder.encode(entry),
              let json = String(data: data, encoding: .utf8),
              let payload = (json + "\n").data(using: .utf8) else { return }

        let coordinator = NSFileCoordinator()
        var error: NSError?
        coordinator.coordinate(writingItemAt: url, options: .forMerging, error: &error) { coordURL in
            guard !ClearHistory.isFromBeforeAClear(entry.clearNumber, in: defaults) else { return }
            if !FileManager.default.fileExists(atPath: coordURL.path) {
                FileManager.default.createFile(atPath: coordURL.path, contents: nil)
            }
            guard let handle = try? FileHandle(forWritingTo: coordURL) else { return }
            defer { try? handle.close() }
            try? handle.seekToEnd()
            try? handle.write(contentsOf: payload)
        }
    }

    // MARK: - Read and destructive operations (DictusApp only)

    /// Every decodable event in the file, optionally dropping those outside the
    /// retention window.
    ///
    /// Never one from before the last "Clear history" (#1441).
    public static func readAll(applyingRetention: Bool) -> [PolishDebugEntry] {
        guard let url = fileURL else { return [] }
        return readAll(applyingRetention: applyingRetention, from: url)
    }

    static func readAll(applyingRetention: Bool, from url: URL,
                        defaults: UserDefaults = AppGroup.defaults) -> [PolishDebugEntry] {
        let coordinator = NSFileCoordinator()
        var error: NSError?
        var out: [PolishDebugEntry] = []
        coordinator.coordinate(readingItemAt: url, options: [], error: &error) { coordURL in
            out = decodeAll(applyingRetention: applyingRetention, at: coordURL)
        }
        return out.filter { !ClearHistory.isFromBeforeAClear($0.clearNumber, in: defaults) }
    }

    /// Rewrite the file dropping entries older than the retention window, and those from
    /// before the last "Clear history" (#1441).
    ///
    /// **Read and write inside one coordination block.** They used to be two
    /// uncoordinated steps, which is a lost-write race now that the ring has two
    /// writers: the keyboard's `append` takes the coordinator, so it can land on the
    /// old file between this read and its replacement and vanish with it. That
    /// `append` is coordinated and this was not is exactly the shape of the bug —
    /// coordination only serialises against other coordinated access.
    ///
    /// Decision 8's "only the app performs destructive operations" is what makes the
    /// two-writer ring safe, and this is what makes that sentence true rather than
    /// merely intended.
    ///
    /// **No rewrite when nothing is past retention.** DictusApp calls this on every
    /// activation (#946), so the common case must cost one read. It also means a file
    /// this process cannot read (before the first unlock, say) decodes to nothing and
    /// is left as it is instead of being replaced with an empty one.
    public static func pruneOldEntries() {
        guard let url = fileURL else { return }
        pruneOldEntries(at: url)
    }

    static func pruneOldEntries(at url: URL, defaults: UserDefaults = AppGroup.defaults) {
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        let coordinator = NSFileCoordinator()
        var error: NSError?
        coordinator.coordinate(writingItemAt: url, options: .forReplacing, error: &error) { coordURL in
            let cutoff = Date().addingTimeInterval(-retentionPeriod)
            let all = decodeAll(applyingRetention: false, at: coordURL)
            let kept = all.filter {
                $0.timestamp >= cutoff && !ClearHistory.isFromBeforeAClear($0.clearNumber, in: defaults)
            }
            guard kept.count < all.count else { return }
            var rewritten = ""
            for entry in kept {
                guard let data = try? encoder.encode(entry),
                      let json = String(data: data, encoding: .utf8) else { continue }
                rewritten += json + "\n"
            }
            try? rewritten.write(to: coordURL, atomically: true, encoding: .utf8)
        }
    }

    public static func clear() {
        guard let url = fileURL else { return }
        clear(at: url)
    }

    /// Whether the file holds anything, read off its size so the check never loads
    /// the seven-day window. Entries past retention but not yet pruned count: they
    /// are still dictated text on the device.
    static func hasEntries(at url: URL) -> Bool {
        let size = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int) ?? 0
        return size > 0
    }

    /// Returns false when the file may still hold dictated text (#1278).
    @discardableResult
    static func clear(at url: URL) -> Bool {
        let coordinator = NSFileCoordinator()
        var error: NSError?
        var written = false
        coordinator.coordinate(writingItemAt: url, options: .forReplacing, error: &error) { coordURL in
            written = (try? "".write(to: coordURL, atomically: true, encoding: .utf8)) != nil
        }
        // A file that could not be replaced, but was empty or not there, held nothing.
        return written || (!FileManager.default.isUnreadable(url) && !hasEntries(at: url))
    }

    /// Decode without coordinating. Only ever called from inside a coordination
    /// block — re-entering the coordinator on the same file from the same process
    /// deadlocks.
    private static func decodeAll(applyingRetention: Bool, at url: URL) -> [PolishDebugEntry] {
        guard let raw = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        let cutoff = Date().addingTimeInterval(-retentionPeriod)
        var out: [PolishDebugEntry] = []
        for line in raw.split(separator: "\n", omittingEmptySubsequences: true) {
            guard let data = line.data(using: .utf8),
                  let entry = try? decoder.decode(PolishDebugEntry.self, from: data) else { continue }
            if applyingRetention && entry.timestamp < cutoff { continue }
            out.append(entry)
        }
        return out
    }

    // MARK: - Coding

    /// Encode and decode one line. Shared so the writer and the reader cannot
    /// drift on the date strategy, which is what would silently drop every event.
    static var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.withoutEscapingSlashes]
        return encoder
    }

    static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}

/// Where a `PolishService` sends the events it produces.
///
/// WHY a protocol rather than a direct call to `PolishEventStore` (#361): the two
/// processes need different behaviour on the same event. DictusApp keeps a memory
/// cache for its debug screen and owns retention, so it records through
/// `PolishMetricsRing`; the keyboard appends and forgets. The service does the
/// same work either way and does not know which side it is on.
public protocol PolishEventSink: Sendable {
    func record(_ entry: PolishDebugEntry) async
}

/// The keyboard's sink: straight to disk, nothing retained, nothing read.
public struct AppendOnlyPolishEventSink: PolishEventSink {
    /// The number of the dictation being polished in this task. Its line is not written when
    /// "Clear history" came after its hand-off: the text would be back in the journal for seven
    /// days (#1441).
    ///
    /// Task-local because the line is written deep inside `PolishService`, which has no other
    /// use for the number.
    @TaskLocal public static var clearNumber: Int?

    private let url: URL?
    /// `UserDefaults` is documented as thread-safe but not marked Sendable.
    private nonisolated(unsafe) let defaults: UserDefaults

    public init() { self.init(url: PolishEventStore.fileURL, defaults: AppGroup.defaults) }

    init(url: URL?, defaults: UserDefaults) {
        self.url = url
        self.defaults = defaults
    }

    public func record(_ entry: PolishDebugEntry) async {
        let number = Self.clearNumber
        guard let url, !ClearHistory.isFromBeforeAClear(number, in: defaults) else { return }
        PolishEventStore.append(entry.numbered(number), to: url, defaults: defaults)
    }
}
