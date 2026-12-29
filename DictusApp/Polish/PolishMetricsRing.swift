// DictusApp/Polish/PolishMetricsRing.swift
import Foundation
import DictusCore

/// DictusApp's view of the polish debug ring: what the debug screen and the export read,
/// plus the retention and clearing the app alone performs.
///
/// The file itself, its format and its append primitive live in
/// `PolishEventStore` (DictusCore), because since #361 the keyboard extension
/// appends to the same file. What stayed here is everything the keyboard must not
/// do: read the seven-day window, prune, and clear. Keeping the
/// destructive operations single-writer is what lets two processes share the file
/// without a locking story beyond the coordinated append.
///
/// It keeps no entry in memory: the screen and the export read the file, so a line the store
/// refused, or a clear deleted, is nowhere else (#1448).
public actor PolishMetricsRing: PolishEventSink {

    /// Cap for the UI snapshot. The full 7-day window stays on disk.
    private static let snapshotLimit = 200

    private var pruned = false

    public init() {}

    // MARK: - PolishEventSink

    public func record(_ entry: PolishDebugEntry) async {
        pruneIfNeeded()
        // A dictation in DictusApp still running at a clear counts as a new one (#1441). A
        // voice note does not: its run says which number it started under (#1448).
        let number = AppendOnlyPolishEventSink.clearNumber ?? ClearHistory.currentNumber()
        guard !ClearHistory.isFromBeforeAClear(number) else { return }
        PolishEventStore.append(entry.numbered(number))
    }

    // MARK: - Debug screen

    /// Most recent entries (capped at `snapshotLimit`) for the debug UI.
    ///
    /// Read from disk since #361: the keyboard's events never pass through this process, so
    /// what the app itself recorded would show an empty screen on a device where every
    /// dictation goes through the keyboard — which is every normal device.
    public func snapshot() async -> [PolishDebugEntry] {
        pruneIfNeeded()
        return Array(PolishEventStore.readAll(applyingRetention: true).suffix(Self.snapshotLimit))
    }

    /// All entries within the 7-day retention window — used by the JSON export.
    public func allEntries() async -> [PolishDebugEntry] {
        pruneIfNeeded()
        return PolishEventStore.readAll(applyingRetention: true)
    }

    /// Total entries within the retention window. Cheap-enough disk read.
    public func storedCount() async -> Int {
        pruneIfNeeded()
        return PolishEventStore.readAll(applyingRetention: true).count
    }

    public func clear() async {
        PolishEventStore.clear()
    }

    // MARK: - Retention

    /// Once per process, before the first read or write.
    private func pruneIfNeeded() {
        guard !pruned else { return }
        pruned = true
        PolishEventStore.pruneOldEntries()
    }
}
