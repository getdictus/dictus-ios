// DictusApp/Views/SettingsColumnsView.swift
// Settings in two columns on an iPad, behind the « iPad layout » experiment.
import SwiftUI
import DictusCore

/// A page Settings opens (#1176, iPad plan #783).
///
/// One list for both layouts: the iPhone layout pushes the page from a `NavigationLink`,
/// the two columns show it beside the list. Naming the pages once is what keeps a row
/// from leading to one screen in one layout and another screen in the other.
enum SettingsPage: Hashable {
    case keyboard
    case whatsNew
    case licenses
    case diagnostic
    case debugLogs
    /// The hidden polish debug page, five taps on Version (#141).
    case polishDebug
}

/// The screen a `SettingsPage` opens: the same view in both layouts.
struct SettingsPageView: View {
    let page: SettingsPage

    var body: some View {
        switch page {
        case .keyboard:
            KeyboardSettingsView()
        case .whatsNew:
            // The row is drawn only when the running version has notes, and the bundle
            // does not change while the app runs, so this reads the same notes it did.
            if let notes = ReleaseNotes.current() {
                ReleaseNotesListView(notes: notes)
            }
        case .licenses:
            LicensesView()
        case .diagnostic:
            // Run on demand: one App Group read and write, so the page is always fresh.
            DiagnosticDetailView(result: AppGroupDiagnostic.run())
                .navigationTitle("Diagnostic")
        case .debugLogs:
            DebugLogView()
        case .polishDebug:
            PolishDebugView()
        }
    }
}

/// Settings as a sections list with the chosen page beside it, as Apple's own Settings
/// is on an iPad (#1176).
///
/// Drawn only by `SidebarNavigationView`, in its detail column, so only where the sidebar
/// is: a wide window (`AdaptiveLayout.isWide`) and the « iPad layout » experiment on.
/// Everywhere else, every iPhone included, Settings is the single `NavigationStack` it
/// has always been.
///
/// WHY two stacks side by side rather than a nested `NavigationSplitView`: the sidebar
/// is already a split view, and SwiftUI does not support one inside another. Each column
/// keeps its own stack, so a page pushed from Keyboard (Experiments, Sounds) stays in
/// the right-hand column and the list never moves.
struct SettingsColumnsView: View {
    /// The page beside the list. Keyboard first: it is the first row that opens a page,
    /// and the right-hand column is never empty.
    @State private var page: SettingsPage = .keyboard

    var body: some View {
        HStack(spacing: 0) {
            NavigationStack {
                SettingsView(columnSelection: $page)
            }
            // WHY 320 to 375 pt: an iPhone's width, the width these rows were drawn for.
            // The page beside it takes the rest, so a half tile still leaves it room.
            .frame(minWidth: 320, maxWidth: 375)

            Divider()
                .ignoresSafeArea()

            NavigationStack {
                SettingsPageView(page: page)
            }
            // A new page is a new stack: without the id, Sounds pushed from Keyboard would
            // stay on top after choosing Licenses.
            .id(page)
            .frame(maxWidth: .infinity)
        }
    }
}
