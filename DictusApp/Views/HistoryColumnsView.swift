// DictusApp/Views/HistoryColumnsView.swift
// The History tab of a wide iPad window: the list, and the chosen record beside it.
import SwiftUI
import DictusCore

/// History in two columns (#1179, iPad plan #783), in a tab of its own.
///
/// `MainTabView` has this tab in a wide window only (`AdaptiveLayout.isWide`). Everywhere
/// else History is Home's sheet, and the tab bar keeps its three tabs.
struct HistoryColumnsView: View {
    @EnvironmentObject private var history: TranscriptionHistoryStore
    @EnvironmentObject private var proStatus: ProStatusManager

    /// Observed so the columns follow the feature's switch in the Pro hub: the switch writes
    /// the App Group, which publishes nothing.
    @ObservedObject private var switches = ProFeatureSwitches.shared

    /// The record the user chose in the list. What the next column shows is derived from it
    /// (`shownRecord`), so a deleted or locked record never stays on screen.
    @State private var choice: UUID?

    /// The record the toolbar's trash asked to delete, while the dialog is open. The dialog
    /// deletes this one, whatever the detail shows by then.
    @State private var pendingDeletion: TranscriptionRecord?

    /// A deletion from the detail's toolbar that could not be written to disk (#1278).
    @State private var deletionFailure: HistoryDeletionFailure?

    /// Whether History may be read: Pro and the feature switched on. Touches the observed
    /// objects so the column relocks or unlocks as they move (as `HistoryView` does).
    private var isAvailable: Bool {
        _ = switches.isOn(.history)
        _ = proStatus.isProActive
        return HistoryAvailability.isEntitled
    }

    /// The records are passed in the list's order, by day (#1347), so the one shown by
    /// default is the list's first row.
    private var shownRecord: TranscriptionRecord? {
        HistoryColumnSelection.shown(
            chosen: choice,
            records: HistoryDay.days(of: history.records).flatMap(\.records),
            isAvailable: isAvailable
        )
    }

    /// What the list highlights and writes: it reads the record shown, and a tap records the
    /// choice.
    private var columnSelection: Binding<UUID?> {
        Binding(
            get: { shownRecord?.id },
            set: { choice = $0 }
        )
    }

    var body: some View {
        // Laid out as Settings is, and for the same reasons (`SettingsColumnsView`).
        NavigationSplitView(columnVisibility: .constant(.all)) {
            HistoryView(columnSelection: columnSelection)
                .navigationSplitViewColumnWidth(min: 300, ideal: 340, max: 380)
                .toolbar(removing: .sidebarToggle)
        } detail: {
            NavigationStack {
                if let record = shownRecord {
                    HistoryColumnDetailView(record: record) { pendingDeletion = record }
                } else {
                    // Empty or locked: the list says why, in its own column.
                    Color.dictusBackground.ignoresSafeArea()
                }
            }
            // Another record is another screen: its copy confirmation and its vocabulary
            // sheet do not carry over.
            .id(shownRecord?.id)
        }
        .navigationSplitViewStyle(.balanced)
        .alert(
            "Delete this dictation?",
            isPresented: Binding(get: { pendingDeletion != nil }, set: { if !$0 { pendingDeletion = nil } }),
            presenting: pendingDeletion
        ) { record in
            // An alert, not a confirmation dialog: on an iPad that one is a popover without Cancel.
            Button("Delete", role: .destructive) {
                deletionFailure = HistoryDeletionFailure.deleting(record.id)
            }
            Button("Cancel", role: .cancel) {}
        }
        // The question was about the record on screen: another one takes it away.
        .onChange(of: shownRecord?.id) { pendingDeletion = nil }
        .historyDeletionAlert($deletionFailure)
        .background(Color.dictusBackground.ignoresSafeArea())
    }
}
