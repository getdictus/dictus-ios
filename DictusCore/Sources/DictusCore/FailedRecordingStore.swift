// DictusCore/Sources/DictusCore/FailedRecordingStore.swift
// The audio of dictations whose transcription failed, kept so the user can retry (#933).
import Foundation

/// One recording waiting for a retry.
public struct FailedRecording: Identifiable, Equatable, Sendable {
    /// The file's name in the store's directory.
    public let id: String
    public let recordedAt: Date
    public let durationSeconds: Double
}

/// The recordings on disk, in DictusApp's own container: the keyboard never reads them.
///
/// Dictus keeps no audio when a dictation works. This is the exception, and it is bounded:
/// a recording leaves on a successful retry, on the user's delete, with "Clear history",
/// or after `lifetime`.
///
/// The files are the only state: no index to fall out of step with them.
@MainActor
public final class FailedRecordingStore: ObservableObject {

    public static let shared = FailedRecordingStore(directory: FileManager.default
        .urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
        .appendingPathComponent("FailedRecordings", isDirectory: true))

    /// The polish journal's seven days, so one figure covers everything Dictus keeps on its own.
    public nonisolated static let lifetime: TimeInterval = 7 * 24 * 3600

    /// About 10 MB each for five minutes of speech.
    public nonisolated static let maxCount = 5

    /// Newest first.
    @Published public private(set) var recordings: [FailedRecording] = []

    private let directory: URL?

    public init(directory: URL?) {
        self.directory = directory
        reload()
    }

    /// Write a recording (16 kHz mono) to disk. Returns it, or nil when it is not there to retry.
    ///
    /// Past `maxCount` the shortest goes, not the oldest: after a long dictation fails, the
    /// next failures are the user's short tests, and those must not push it out.
    @discardableResult
    public func keep(_ samples: [Float], now: Date = Date()) -> FailedRecording? {
        guard let directory, !samples.isEmpty else { return nil }
        let name = "\(UUID().uuidString).wav"
        var url = directory.appendingPathComponent(name)
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try PCM16Wave.encode(samples).write(to: url, options: .atomic)
            // The date is the file's own, and audio has no place in an iCloud backup.
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            values.contentModificationDate = now
            try url.setResourceValues(values)
        } catch {
            try? FileManager.default.removeItem(at: url)
            PersistentLog.log(.diagnosticProbe(
                component: "FailedRecording", instanceID: "store", action: "keepFailed",
                details: LoggedError.domainAndCode(error)))
            return nil
        }
        reload()
        while recordings.count > Self.maxCount,
              let shortest = recordings.min(by: { $0.durationSeconds < $1.durationSeconds }) {
            delete(shortest.id)
        }
        return recordings.first { $0.id == name }
    }

    /// The samples of a kept recording, or nil when its file cannot be read.
    public func samples(of id: FailedRecording.ID) -> [Float]? {
        guard let directory,
              let data = try? Data(contentsOf: directory.appendingPathComponent(id)) else { return nil }
        return PCM16Wave.decode(data)
    }

    public func delete(_ id: FailedRecording.ID) {
        guard let directory else { return }
        try? FileManager.default.removeItem(at: directory.appendingPathComponent(id))
        reload()
    }

    /// Delete every recording. Returns whether none is left.
    @discardableResult
    public func deleteAll() -> Bool {
        recordings.forEach { delete($0.id) }
        return recordings.isEmpty
    }

    /// Delete what outlived `lifetime`. Called at launch and on every return to the app.
    public func deleteExpired(now: Date = Date()) {
        for recording in recordings where now.timeIntervalSince(recording.recordedAt) > Self.lifetime {
            delete(recording.id)
        }
    }

    private func reload() {
        let keys: Set<URLResourceKey> = [.contentModificationDateKey, .fileSizeKey]
        let files = directory.flatMap {
            try? FileManager.default.contentsOfDirectory(at: $0, includingPropertiesForKeys: Array(keys))
        } ?? []
        recordings = files.filter { $0.pathExtension == "wav" }.compactMap { file in
            // A fresh URL: a cached one can answer with the date from before `setResourceValues`.
            guard let values = try? URL(fileURLWithPath: file.path).resourceValues(forKeys: keys),
                  let date = values.contentModificationDate, let size = values.fileSize else { return nil }
            return FailedRecording(id: file.lastPathComponent, recordedAt: date,
                                   durationSeconds: PCM16Wave.duration(fileSize: size))
        }
        .sorted { $0.recordedAt > $1.recordedAt }
    }
}

/// A 16 kHz mono 16-bit WAV: half the size of the engine's Float32, and playable anywhere.
enum PCM16Wave {
    static let headerSize = 44
    static let sampleRate = 16_000

    static func duration(fileSize: Int) -> Double {
        Double(max(0, fileSize - headerSize) / 2) / Double(sampleRate)
    }

    static func encode(_ samples: [Float]) -> Data {
        let pcm = samples.map { Int16((max(-1, min(1, $0)) * 32_767).rounded()).littleEndian }
        let byteCount = UInt32(pcm.count * 2)
        var data = Data(capacity: headerSize + pcm.count * 2)
        func append<T: FixedWidthInteger>(_ value: T) {
            withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) }
        }
        data.append(contentsOf: Array("RIFF".utf8)); append(36 + byteCount)
        data.append(contentsOf: Array("WAVEfmt ".utf8)); append(UInt32(16))
        append(UInt16(1)); append(UInt16(1))
        append(UInt32(sampleRate)); append(UInt32(sampleRate * 2))
        append(UInt16(2)); append(UInt16(16))
        data.append(contentsOf: Array("data".utf8)); append(byteCount)
        pcm.withUnsafeBytes { data.append(contentsOf: $0) }
        return data
    }

    /// Reads what `encode` wrote, nothing else.
    static func decode(_ data: Data) -> [Float]? {
        guard data.count > headerSize, data.starts(with: Array("RIFF".utf8)) else { return nil }
        return data.dropFirst(headerSize).withUnsafeBytes { raw in
            (0..<raw.count / 2).map {
                Float(Int16(littleEndian: raw.loadUnaligned(fromByteOffset: $0 * 2, as: Int16.self))) / 32_767
            }
        }
    }
}
