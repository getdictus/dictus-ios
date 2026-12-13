// DictusCore/Sources/DictusCore/History/HistoryColumnSelection.swift
// Which record the iPad History column shows beside its list (#1179, iPad plan #783).
import Foundation

/// The record the detail column of the iPad History layout shows (#1179).
///
/// On an iPad in a wide window with the « iPad layout » experiment on, History is a column of
/// the sidebar layout: the list, and one record beside it. The column always shows a record
/// when there is one to read, as Apple's Notes does, so it never opens on an empty pane.
///
/// WHY the choice and the record shown are two things: the user's choice can go away under
/// the column (a delete, from a swipe, the context menu or Settings' Clear history), and
/// History can lock (a lapsed subscription, the feature switched off in the Pro hub). Deriving
/// what is shown from what was chosen, instead of keeping both in sync, means a stale choice
/// can never put a deleted or locked record on screen.
public enum HistoryColumnSelection {

    /// The record to show, from the user's choice (`chosen`, nil before any tap), the saved
    /// `records` newest first, and whether History may be read (`isAvailable`,
    /// `HistoryAvailability.isEntitled`).
    ///
    /// - Locked: nothing. A switched-off history is shown in the list, not opened (#216).
    /// - The chosen record while it is saved, even if a search hides it from the list.
    /// - Otherwise the newest record, or nothing when History is empty.
    public static func shown(
        chosen: UUID?,
        records: [TranscriptionRecord],
        isAvailable: Bool
    ) -> TranscriptionRecord? {
        guard isAvailable else { return nil }
        if let chosen, let record = records.first(where: { $0.id == chosen }) {
            return record
        }
        return records.first
    }
}
