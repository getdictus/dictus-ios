// DictusCore/Sources/DictusCore/TextCorrection/WordBoundaryKey.swift
// How a return or a tab reaches the document (#872, #1355).
import Foundation

/// A key other than the space bar that writes a word boundary: return, and the iPad's tab.
public enum WordBoundaryKey: String {
    case newline = "\n"
    case tab = "\t"

    /// The slug the mirror's log gives this boundary.
    public var reason: String {
        switch self {
        case .newline: return "return"
        case .tab: return "tab"
        }
    }

    /// Writes the character, then tells the mirror accounting that a word ended here, so a
    /// mirror that missed a deletion before it does not refuse the next word's correction
    /// (`MirrorSyncState.noteBoundaryInserted`).
    public func insert(into editor: TextDocumentEditing, mirror: MirrorSyncState) {
        let before = editor.contextLength
        editor.insertText(rawValue)
        mirror.observe(before: before, after: editor.contextLength, deleted: 0, inserted: rawValue.count)
        mirror.noteBoundaryInserted(reason: reason, atLength: editor.contextLength)
    }
}
