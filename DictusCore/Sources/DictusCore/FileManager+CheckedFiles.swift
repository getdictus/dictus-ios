// DictusCore/Sources/DictusCore/FileManager+CheckedFiles.swift
// Telling "the file is not there" from "nobody could look" (#1278).
import Foundation

/// What asking for a file to be gone did.
enum CheckedRemoval: Equatable {
    case removed
    /// The system said there is no such file.
    case absent
    /// It is there, or could not be looked for.
    case failed
}

extension FileManager {

    /// Remove the file and say what happened. WHY not `fileExists` first: it answers false
    /// for a path it is not allowed to inspect, which would pass for a file already gone.
    func removeChecked(_ url: URL) -> CheckedRemoval {
        do {
            try removeItem(at: url)
            return .removed
        } catch {
            return Self.saysNoSuchFile(error) ? .absent : .failed
        }
    }

    /// What a folder holds: empty when the system says there is no such folder, nil when nobody
    /// could look.
    func itemsChecked(in folder: URL) -> [URL]? {
        do {
            return try contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        } catch {
            return Self.saysNoSuchFile(error) ? [] : nil
        }
    }

    /// Remove everything a folder holds, trying every item whatever became of the others.
    /// Returns false when something is left, or may be.
    func emptyChecked(_ folder: URL) -> Bool {
        guard let items = itemsChecked(in: folder) else { return false }
        return !items.map(removeChecked).contains(.failed)
    }

    /// Whether there may be a file here whose content this process cannot see. False for a
    /// file it can read, and for one the system says does not exist.
    func isUnreadable(_ url: URL) -> Bool {
        do {
            _ = try Data(contentsOf: url)
            return false
        } catch {
            return !Self.saysNoSuchFile(error)
        }
    }

    private static func saysNoSuchFile(_ error: Error) -> Bool {
        let code = (error as? CocoaError)?.code
        return code == .fileNoSuchFile || code == .fileReadNoSuchFile
    }
}
