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
/// One marker at a time: the newest work owns it, and only its owner removes it.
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
    private let log: (LogEvent) -> Void
    private let lock = NSLock()
    private var current: Marker?
    private var memoryWarningObserver: NSObjectProtocol?

    /// - Parameter process: one value per process; a marker carrying another one is a dead process's.
    init(fileURL: URL?, process: UUID = UUID(), log: @escaping (LogEvent) -> Void = { PersistentLog.log($0) }) {
        self.fileURL = fileURL
        self.process = process
        self.log = log
    }

    /// Mark `model` as working at `stage`, until `end`.
    public func begin(model: String, stage: Stage) -> Token {
        // Before the file is overwritten: a launch before the first unlock could not read it.
        reportInterrupted()
        let marker = Marker(id: UUID(), process: process, model: model, stage: stage, startedAt: Date())
        lock.withLock {
            current = marker
            write(marker)
        }
        return Token(id: marker.id)
    }

    /// The work returned or threw: either way the process survived it.
    public func end(_ token: Token) {
        lock.withLock {
            guard current?.id == token.id else { return }
            current = nil
            if let fileURL { try? FileManager.default.removeItem(at: fileURL) }
        }
    }

    /// Log the attempt a previous process never finished, once. Called at launch.
    public func reportInterrupted() {
        let interrupted: Marker? = lock.withLock {
            guard let fileURL, let data = try? Data(contentsOf: fileURL),
                  let marker = try? JSONDecoder().decode(Marker.self, from: data),
                  marker.process != process else { return nil }
            try? FileManager.default.removeItem(at: fileURL)
            return marker
        }
        guard let interrupted else { return }
        log(.diagnosticProbe(
            component: "SpeechModelWork", instanceID: interrupted.model, action: "interrupted",
            details: "stage=\(interrupted.stage.rawValue) cause=\(interrupted.memoryWarning ? "memoryPressure" : "unknown") "
                + "startedAt=\(ISO8601DateFormatter().string(from: interrupted.startedAt))"))
    }

    /// Log a memory warning with the work it arrived during, and remember it in the marker.
    func memoryWarningReceived() {
        let marker: Marker? = lock.withLock {
            guard var marker = current else { return nil }
            marker.memoryWarning = true
            current = marker
            write(marker)
            return marker
        }
        log(.diagnosticProbe(
            component: "SpeechModelWork", instanceID: marker?.model ?? "none", action: "memoryWarning",
            details: "stage=\(marker?.stage.rawValue ?? "none") \(ProcessMemory.logFields())"))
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

    private func write(_ marker: Marker) {
        guard let fileURL, let data = try? JSONEncoder().encode(marker) else { return }
        try? FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: fileURL, options: .atomic)
    }
}
