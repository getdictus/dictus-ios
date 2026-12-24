// DictusApp/Views/SettingsColumnsView.swift
// The Settings tab in a wide iPad window: the list of settings, and the page it opens beside it.
import SwiftUI
import DictusCore

/// Settings in two columns (#1176, iPad plan #783), inside the Settings tab.
///
/// `MainTabView` draws it in a wide window (`AdaptiveLayout.isWide`); every iPhone and every
/// compact iPad window keep the single stack of `SettingsView`.
///
/// It stays alive while the user is on another tab, so the page shown is still there on return.
struct SettingsColumnsView: View {
    /// Where the user is in Settings, owned by `MainTabView`: the page beside the list, then
    /// what is pushed over it (Sounds, a sound picker). Empty, Keyboard is shown.
    @Binding var path: [SettingsPage]

    /// What is pushed over the page. The pages are values for this: an `.id` on the stack does
    /// not pop a page the split view's detail column already shows, and Sounds stayed on top
    /// of Licenses (simulator).
    private var pushedPages: Binding<[SettingsPage]> {
        Binding(
            get: { Array(path.dropFirst()) },
            set: { path = SettingsPage.path(page: SettingsPage.shownBesideList(path), pushed: $0, from: path) }
        )
    }

    var body: some View {
        // Both columns always show: the way to hide something is the tab bar's own sidebar
        // button, and a second one here would do something else under the same icon.
        NavigationSplitView(columnVisibility: .constant(.all)) {
            SettingsView(path: $path, isInColumns: true)
                .navigationSplitViewColumnWidth(min: 280, ideal: 320, max: 375)
                .toolbar(removing: .sidebarToggle)
        } detail: {
            NavigationStack(path: pushedPages) {
                SettingsPageView(page: SettingsPage.shownBesideList(path))
                    .navigationDestination(for: SettingsPage.self) { SettingsPageView(page: $0) }
            }
        }
        // Side by side, never one column sliding over the other: the automatic style shows
        // only the page on an iPad mini in portrait (simulator).
        .navigationSplitViewStyle(.balanced)
        // The window behind the floating list column and the status bar is the split view's,
        // plain white or black without this.
        .background(Color.dictusBackground.ignoresSafeArea())
    }
}
