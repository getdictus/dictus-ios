// DictusCore/Sources/DictusCore/InFlightModelWork.swift
// A marker on disk around a speech model's heavy work, so a killed attempt is logged at the next launch (#1247).
import Foundation
#if canImport(UIKit)
import UIKit
#endif

/// Says which speech model was working, and at what, when a memory warning arrives or when the
/// process dies.
///
/// WHY (#1247): iOS kills an app that uses too much memory without telling it, so a Cohere Nano
/// load or decode ended that way left only an unfinished attempt in the exported log. The marker
/// is written before the work and removed after it; one found by another process means the work
/// never finished.
///
/// WHAT IT CLAIMS: `cause=memoryPressure` only when a memory warning was logged during that same
/// attempt. A force-quit, a crash or an update leaves the same marker, so anything else is
/// `cause=unknown`.
///
/// WHY A FILE and not the App Group defaults: the write is on disk when `begin` returns, and
/// before the first unlock it fails instead of landing in a store that reads empty (#868).
///
/// One marker per piece of work, all in the one file: a cancelled decode can still be running
/// while the model loads again, and the end of one says nothing about the other.
public final class InFlightModelWork: @unchecked Sendable {

    public enum Stage: String, Codable, Sendable {
        case coldLoad, warmInference, decode
    }

    /// What `begin` hands back, to give to `end`.
    public struct Token: Equatable, Sendable {
        fileprivate let id: UUID
    }

    private struct Marker: Codable {
        let id: UUID
        let process: UUID
        let model: String
        let stage: Stage
        let startedAt: Date
        var memoryWarning = false
    }

    /// DictusApp's marker, the only process that runs a speech model.
    public static let shared = InFlightModelWork(
        fileURL: FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("InFlightModelWork.json"))

    private let fileURL: URL?
    private let process: UUID
    private let log: (LogEvent) -> Bool
    private let lock = NSLock()
    private var running: [Marker] = []
    /// A dead process's markers whose line the log refused: kept in the file for the next launch.
    private var unreported: [Marker] = []
    private var memoryWarningObserver: NSObjectProtocol?

    /// - Parameter process: one value per process; a marker carrying another one is a dead process's.
    /// - Parameter log: returns whether the line is on disk. `PersistentLog.log` alone only
    ///   queues it, and these lines are written when the process may be about to die.
    init(fileURL: URL?, process: UUID = UUID(), log: @escaping (LogEvent) -> Bool = {
        PersistentLog.log($0)
        return PersistentLog.flush()
    }) {
        self.fileURL = fileURL
        self.process = process
        self.log = log
    }

    /// Mark `model` as working at `stage`, until `end`.
    public func begin(model: String, stage: Stage) -> Token {
        let marker = Marker(id: UUID(), process: process, model: model, stage: stage, startedAt: Date())
        lock.withLock {
            // Before the file is overwritten: a launch before the first unlock could not read it.
            reportDeadProcessWork()
            running.append(marker)
            save()
        }
        return Token(id: marker.id)
    }

    /// The work returned or threw: either way the process survived it.
    public func end(_ token: Token) {
        lock.withLock {
            running.removeAll { $0.id == token.id }
            save()
        }
    }

    /// Log the attempts a previous process never finished, once. Called at launch.
    public func reportInterrupted() {
        lock.withLock { reportDeadProcessWork() }
    }

    /// A marker goes only once its line is on disk: killed before that, or refused by the log,
    /// it is reported at the next launch, twice rather than never. Tried once per process,
    /// which still holds a refused line in memory. Called with the lock held.
    private func reportDeadProcessWork() {
        guard let fileURL, let data = try? Data(contentsOf: fileURL),
              let markers = try? JSONDecoder().decode([Marker].self, from: data) else { return }
        let interrupted = markers.filter { marker in
            marker.process != process && !unreported.contains { $0.id == marker.id }
        }
        guard !interrupted.isEmpty else { return }
        for marker in interrupted {
            let written = log(.diagnosticProbe(
                component: "SpeechModelWork", instanceID: marker.model, action: "interrupted",
                details: "stage=\(marker.stage.rawValue) cause=\(marker.memoryWarning ? "memoryPressure" : "unknown") "
                    + "startedAt=\(ISO8601DateFormatter().string(from: marker.startedAt))"))
            if !written { unreported.append(marker) }
        }
        save()
    }

    /// Log a memory warning with the work it arrived during, and remember it in its marker.
    func memoryWarningReceived() {
        let atWork: [Marker] = lock.withLock {
            guard !running.isEmpty else { return [] }
            for index in running.indices { running[index].memoryWarning = true }
            save()
            return running
        }
        let works = atWork.isEmpty ? [("none", "none")] : atWork.map { ($0.model, $0.stage.rawValue) }
        for (model, stage) in works {
            _ = log(.diagnosticProbe(
                component: "SpeechModelWork", instanceID: model, action: "memoryWarning",
                details: "stage=\(stage) \(ProcessMemory.logFields())"))
        }
    }

    #if canImport(UIKit)
    /// Listen for iOS's memory warnings, for the life of the process.
    public func observeMemoryWarnings() {
        guard memoryWarningObserver == nil else { return }
        memoryWarningObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: nil
        ) { [weak self] _ in self?.memoryWarningReceived() }
    }
    #endif

    /// Bring the file to what is running now and what is still to report. Called with the lock held.
    private func save() {
        guard let fileURL else { return }
        let markers = unreported + running
        guard !markers.isEmpty, let data = try? JSONEncoder().encode(markers) else {
            try? FileManager.default.removeItem(at: fileURL)
            return
        }
        try? FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: fileURL, options: .atomic)
    }
}
