// DictusCore/Sources/DictusCore/FailedRecordingStore.swift
// The audio of dictations whose transcription failed, kept so the user can retry (#933).
import Darwin
import Foundation

/// One recording waiting for a retry.
public struct FailedRecording: Identifiable, Equatable, Sendable {
    /// The file's name in the store's directory.
    public let id: String
    public let recordedAt: Date
    public let durationSeconds: Double
}

/// The text a retry gave, kept where the history did not take it.
public struct RecoveredText: Identifiable, Equatable, Sendable {
    /// The file's name in the store's directory.
    public let id: String
    public let savedAt: Date
    /// Empty when the file could not be read this time.
    public let text: String
    public var isReadable: Bool { !text.isEmpty }
}

/// What reading a kept recording gave.
public enum FailedRecordingAudio: Equatable, Sendable {
    case samples([Float])
    /// The file is gone, or is not a recording: nothing will ever come out of it.
    case lost
    /// It is there and could not be read now (a passing disk error, the device locked).
    case unreadable
}

/// The recordings on disk, in DictusApp's own container: the keyboard never reads them.
///
/// Dictus keeps no audio when a dictation works. This is the exception, and it is bounded:
/// a recording leaves on a successful retry, on the user's delete, with "Clear history",
/// or after `lifetime`. The text of a retry the history did not store (it is a Pro feature
/// with a switch) takes the recording's place, under the same bounds.
///
/// The files are the only state: no index to fall out of step with them.
@MainActor
public final class FailedRecordingStore: ObservableObject {

    public static let shared = FailedRecordingStore(directory: FileManager.default
        .urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
        .appendingPathComponent("FailedRecordings", isDirectory: true))

    /// The polish journal's seven days, so one figure covers everything Dictus keeps on its own.
    public nonisolated static let lifetime: TimeInterval = 7 * 24 * 3600

    /// Recordings, about 10 MB each for five minutes of speech, and as many texts.
    public nonisolated static let maxCount = 5

    /// Newest first.
    @Published public private(set) var recordings: [FailedRecording] = []
    /// Newest first.
    @Published public private(set) var texts: [RecoveredText] = []
    /// The files a delete left behind, for the row to say so.
    @Published public private(set) var undeleted: Set<String> = []

    /// The last `deleteAll` left something, which the lists may not show: an unlisted file, or
    /// a folder that cannot be read.
    private var deleteAllFailed = false

    /// Nothing left for "Clear history" to delete.
    public var isEmpty: Bool { recordings.isEmpty && texts.isEmpty && !deleteAllFailed }

    private let directory: URL?
    /// Gives a finished file its final name. A parameter for the tests only.
    private let move: (URL, URL) throws -> Void

    /// What a file is called until it is complete: never listed, and deleted at launch.
    private nonisolated static let unfinishedExtension = "tmp"

    public convenience init(directory: URL?) {
        self.init(directory: directory, move: Self.rename)
    }

    init(directory: URL?, move: @escaping (URL, URL) throws -> Void) {
        self.directory = directory
        self.move = move
        deleteUnfinished()
        reload()
        // The app killed between a new entry and its eviction, or a file that would not go:
        // back under the cap.
        evictRecordings(upTo: .infinity)
        evictTexts()
    }

    /// Write a recording (16 kHz mono) to disk. Returns it, or nil when it is not there to retry.
    ///
    /// Past `maxCount` the shortest goes, not the oldest: after a long dictation fails, the
    /// next failures are the user's short tests, and those must not push it out. It goes once
    /// the new one is safe, so a write that fails loses nothing; when none can go, the new one
    /// does, and the cap holds.
    /// - Parameter smartModeID: the Smart Mode it was dictated for, nil for Normal. In the
    ///   file's name, so the audio is never there without it.
    @discardableResult
    public func keep(_ samples: [Float], smartModeID: String? = nil, now: Date = Date()) -> FailedRecording? {
        let seconds = Double(samples.count) / Double(PCM16Wave.sampleRate)
        let mode = smartModeID.map { Self.modeSeparator + $0 } ?? ""
        let name = "\(UUID().uuidString)\(mode).wav"
        guard !samples.isEmpty, reload(), write(PCM16Wave.encode(samples), to: name, now: now) else { return nil }
        evictRecordings(upTo: seconds, sparing: name)
        if recordings.count > Self.maxCount { delete(name) }
        return recordings.first { $0.id == name }
    }

    /// Write the text a retry of `recording` gave. Returns whether it is on disk: only then
    /// may the recording go.
    public func keepText(_ text: String, of recording: FailedRecording.ID, now: Date = Date()) -> Bool {
        let name = Self.textName(for: recording)
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, reload(),
              write(Data(text.utf8), to: name, now: now) else { return false }
        evictTexts(sparing: name)
        if texts.count > Self.maxCount { delete(name) }
        return texts.contains { $0.id == name }
    }

    /// Finish the retries the app died in: their text is saved, their audio was about to go.
    /// Called at launch and on every return to the app.
    ///
    /// A saved text says which recording it came from, in the write that saves it: `keepText`
    /// gives it the recording's name, and the history record of a retry takes the recording's
    /// UUID (`uuid(of:)`). A recording with neither was never transcribed, and stays, as does
    /// one whose text cannot be read this time.
    public func deleteTranscribed(isInHistory: (UUID) -> Bool) {
        reload()
        for recording in recordings {
            let text = Self.textName(for: recording.id)
            guard texts.contains(where: { $0.id == text && $0.isReadable })
                    || Self.uuid(of: recording.id).map(isInHistory) == true, delete(recording.id) else { continue }
            PersistentLog.log(.diagnosticProbe(
                component: "FailedRecording", instanceID: "store", action: "deleted", details: "reason=transcribedEarlier"))
        }
    }

    /// Between the UUID and the Smart Mode in a recording's name: `<UUID>+translate.en.wav`.
    private nonisolated static let modeSeparator = "+"

    /// The UUID a recording is named after.
    public nonisolated static func uuid(of recording: FailedRecording.ID) -> UUID? {
        UUID(uuidString: String(recording.prefix { !"\(modeSeparator).".contains($0) }))
    }

    /// The Smart Mode a recording was dictated for: nil for Normal, and for a recording kept
    /// before the name said it.
    public nonisolated static func smartModeID(of recording: FailedRecording.ID) -> String? {
        let parts = (recording as NSString).deletingPathExtension.split(separator: modeSeparator, maxSplits: 1)
        return parts.count == 2 ? String(parts[1]) : nil
    }

    /// The id of the text a retry of `recording` gave.
    public nonisolated static func textName(for recording: FailedRecording.ID) -> String {
        (recording as NSString).deletingPathExtension + ".txt"
    }

    /// Delete recordings no longer than `seconds`, shortest first and the oldest of equals,
    /// until the cap is met. One that cannot be deleted leaves its turn to the next.
    private func evictRecordings(upTo seconds: Double, sparing kept: FailedRecording.ID? = nil) {
        let candidates = recordings.filter { $0.id != kept && $0.durationSeconds <= seconds }.sorted {
            ($0.durationSeconds, $0.recordedAt) < ($1.durationSeconds, $1.recordedAt)
        }
        for candidate in candidates where recordings.count > Self.maxCount { delete(candidate.id) }
    }

    /// The same for the texts, oldest first.
    private func evictTexts(sparing kept: RecoveredText.ID? = nil) {
        for old in texts.reversed() where texts.count > Self.maxCount && old.id != kept { delete(old.id) }
    }

    /// Write under a temporary name in the same folder, then rename: an entry is listed whole
    /// or not at all. On a failure the temporary file goes and nothing else has changed.
    private func write(_ data: Data, to name: String, now: Date) -> Bool {
        guard var folder = directory else { return false }
        let unfinished = folder.appendingPathComponent(name).appendingPathExtension(Self.unfinishedExtension)
        defer { reload() }
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            // What was said has no place in a backup. On the folder, before any file is in it.
            var excluded = URLResourceValues()
            excluded.isExcludedFromBackup = true
            try folder.setResourceValues(excluded)
            // Not `.atomic`, which would leave a temporary file of its own naming behind.
            try data.write(to: unfinished)
            // The entry's date is its file's.
            try FileManager.default.setAttributes([.modificationDate: now], ofItemAtPath: unfinished.path)
            try move(unfinished, folder.appendingPathComponent(name))
            return true
        } catch {
            PersistentLog.log(.diagnosticProbe(
                component: "FailedRecording", instanceID: "store", action: "keepFailed",
                details: LoggedError.domainAndCode(error)))
            _ = remove(unfinished)
            return false
        }
    }

    /// `rename(2)` and not `moveItem`, which refuses a name in use: a second retry of the same
    /// recording replaces its text in one step.
    private nonisolated static func rename(_ source: URL, _ destination: URL) throws {
        guard Darwin.rename(source.path, destination.path) == 0 else {
            throw NSError(domain: NSPOSIXErrorDomain, code: Int(errno))
        }
    }

    /// The temporary files of an app killed while writing.
    private func deleteUnfinished() {
        guard let directory, let files = try? FileManager.default.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: nil) else { return }
        for file in files where file.pathExtension == Self.unfinishedExtension { _ = remove(file) }
    }

    /// The audio of a kept recording.
    public func audio(of id: FailedRecording.ID) -> FailedRecordingAudio {
        guard let directory else { return .unreadable }
        do {
            let data = try Data(contentsOf: directory.appendingPathComponent(id))
            return PCM16Wave.decode(data).map(FailedRecordingAudio.samples) ?? .lost
        } catch {
            PersistentLog.log(.diagnosticProbe(
                component: "FailedRecording", instanceID: "store", action: "readFailed",
                details: LoggedError.domainAndCode(error)))
            return Self.isMissing(error) ? .lost : .unreadable
        }
    }

    /// Delete a recording or a text. Returns whether the file is gone; `undeleted` says it
    /// to the row when it is not.
    @discardableResult
    public func delete(_ id: String) -> Bool {
        guard let directory else { return false }
        let deleted = remove(directory.appendingPathComponent(id))
        if deleted { undeleted.remove(id) } else { undeleted.insert(id) }
        reload()
        return deleted
    }

    /// Delete every recording and every text. Returns whether none is left.
    ///
    /// The folder and not the files listed: a folder that cannot be read lists none, and
    /// "nothing left" must not be said of it.
    @discardableResult
    public func deleteAll() -> Bool {
        guard let directory else { return true }
        defer { reload() }
        deleteAllFailed = !remove(directory)
        return !deleteAllFailed
    }

    private func remove(_ url: URL) -> Bool {
        do {
            try FileManager.default.removeItem(at: url)
            return true
        } catch {
            if Self.isMissing(error) { return true }
            PersistentLog.log(.diagnosticProbe(
                component: "FailedRecording", instanceID: "store", action: "deleteFailed",
                details: LoggedError.domainAndCode(error)))
            return false
        }
    }

    private static func isMissing(_ error: Error) -> Bool {
        [.fileNoSuchFile, .fileReadNoSuchFile].contains((error as? CocoaError)?.code)
    }

    /// Delete what outlived `lifetime`. Called at launch and on every return to the app.
    public func deleteExpired(now: Date = Date()) {
        reload()
        let dates = recordings.map { ($0.id, $0.recordedAt) } + texts.map { ($0.id, $0.savedAt) }
        for (id, date) in dates where now.timeIntervalSince(date) > Self.lifetime { delete(id) }
    }

    /// Returns false, and leaves the lists as they were, when the folder cannot be read. A
    /// folder that does not exist is an empty one.
    @discardableResult
    private func reload() -> Bool {
        guard let directory else { return false }
        let keys: Set<URLResourceKey> = [.contentModificationDateKey, .fileSizeKey]
        let files: [URL]
        do {
            files = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: Array(keys))
        } catch {
            guard Self.isMissing(error) else { return false }
            files = []
        }
        var recordings: [FailedRecording] = []
        var texts: [RecoveredText] = []
        for file in files {
            // A fresh URL: a cached one can answer with the date from before `setResourceValues`.
            guard let values = try? URL(fileURLWithPath: file.path).resourceValues(forKeys: keys),
                  let date = values.contentModificationDate, let size = values.fileSize else { continue }
            let id = file.lastPathComponent
            switch file.pathExtension {
            case "wav":
                recordings.append(FailedRecording(id: id, recordedAt: date,
                                                  durationSeconds: PCM16Wave.duration(fileSize: size)))
            case "txt":
                texts.append(RecoveredText(id: id, savedAt: date,
                                           text: (try? String(contentsOf: file, encoding: .utf8)) ?? ""))
            default: break
            }
        }
        self.recordings = recordings.sorted { $0.recordedAt > $1.recordedAt }
        self.texts = texts.sorted { $0.savedAt > $1.savedAt }
        undeleted.formIntersection(files.map(\.lastPathComponent))
        return true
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
