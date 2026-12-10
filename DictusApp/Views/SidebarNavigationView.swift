// DictusApp/Views/SidebarNavigationView.swift
// The iPad root navigation: a sidebar instead of the tab bar, behind the « iPad layout » experiment.
import SwiftUI
import DictusCore

/// Home, Models, Settings and Dictus Pro in a sidebar, with the chosen screen beside it
/// (#1174, iPad plan #783).
///
/// `MainTabView` draws this instead of its `TabView` only when `usesSidebar(...)` is true:
/// a wide window and the « iPad layout » experiment on. Everywhere else, every iPhone
/// included, the tab bar stays exactly as it is.
///
/// WHY a `NavigationSplitView`: it is the HIG's root navigation for a wide window (a
/// sidebar and a detail column, as in Apple's own Settings), and it collapses on its own
/// should the window get narrow while it is up.
///
/// WHY Dictus Pro opens the paywall cover instead of a column: the hub is a full-screen
/// cover everywhere else (`paywallCover`), with its own stack and close button, and a
/// column would need a second layout of it. That is later work, not this switch.
struct SidebarNavigationView: View {
    let modelManager: ModelManager

    /// Shared with the tab bar, so switching layouts keeps the screen the user was on.
    @Binding var selectedTab: Int

    /// `MainTabView`'s paywall cover, the one the keyboard's Pro entry opens too.
    @Binding var showsPaywall: Bool

    /// The voice note sheet (#620), on the Home stack in the tab bar layout.
    @Binding var voiceNotePresentation: VoiceNoteStackRequest?

    /// The key of the « iPad layout » switch (Settings › Keyboard › Experiments), in the
    /// App Group. Off by default.
    static let experimentKey = "dictus.experiments.iPadLayout"

    /// Whether the root navigation is this sidebar: a wide window (`AdaptiveLayout.isWide`,
    /// which is false on every iPhone and in today's iPad compatibility window) and the
    /// experiment on.
    @MainActor
    static func isUsed(experimentOn: Bool, horizontalSizeClass: UserInterfaceSizeClass?) -> Bool {
        experimentOn && AdaptiveLayout.isWide(horizontalSizeClass)
    }

    /// `List(selection:)` wants an optional; the sidebar always has a screen selected.
    private var sidebarSelection: Binding<Int?> {
        Binding(
            get: { selectedTab },
            set: { if let tab = $0 { selectedTab = tab } }
        )
    }

    /// The page beside Settings' list (#1176). Kept here rather than in Settings, so it is
    /// still the page shown when the user comes back to Settings from another screen.
    @State private var settingsPage: SettingsPage = .keyboard

    /// Which of the three columns show when Settings opens: its list and its page, the
    /// app's sidebar behind its button. Those two columns are the layout this asks for,
    /// and on an iPad mini in portrait three do not fit.
    @State private var settingsColumns: NavigationSplitViewVisibility = .doubleColumn

    /// What is pushed over that page (Experiments, Sounds, a sound picker), emptied when
    /// another page is chosen.
    @State private var settingsPagePath = NavigationPath()

    var body: some View {
        Group {
            if selectedTab == 2 {
                // Settings in two columns beside the sidebar: its list, then the page it
                // opens (#1176). Three columns of one split view rather than a split view
                // in the detail column: SwiftUI merges a stack nested in a column into that
                // column's stack, so a page pushed from Keyboard would cover the list.
                NavigationSplitView(columnVisibility: $settingsColumns) {
                    sidebar
                } content: {
                    SettingsView(columnSelection: $settingsPage)
                        .navigationSplitViewColumnWidth(min: 280, ideal: 320, max: 375)
                } detail: {
                    NavigationStack(path: $settingsPagePath) {
                        SettingsPageView(page: settingsPage)
                    }
                }
                // Side by side, never one column sliding over the other: the automatic
                // style shows only the page on an iPad mini in portrait (simulator).
                .navigationSplitViewStyle(.balanced)
                // A new page starts at its root, with nothing pushed over it. The pages it
                // pushes are values (`KeyboardSettingsView.Page`, `SoundSettingsView.SoundEvent`)
                // for this: an `.id` on the stack does not pop a page the split view's detail
                // column already shows, and Sounds stayed on top of Licenses (simulator).
                .onChange(of: settingsPage) { _, _ in
                    settingsPagePath = NavigationPath()
                }
            } else {
                NavigationSplitView {
                    sidebar
                } detail: {
                    NavigationStack {
                        switch selectedTab {
                        case 1: ModelManagerView(modelManager: modelManager)
                        default: HomeView(modelManager: modelManager)
                        }
                    }
                    // One stack per screen, as each tab has its own: without the id a
                    // screen pushed in Models would stay on top after choosing Home.
                    .id(selectedTab)
                }
            }
        }
        .sheet(item: $voiceNotePresentation) { request in
            VoiceNoteStackView(request: request)
                .id(request.id)
        }
    }

    private var sidebar: some View {
        List(selection: sidebarSelection) {
            Label("Home", systemImage: "house.fill").tag(0)
            Label("Models", systemImage: "cpu").tag(1)
            Label("Settings", systemImage: "gearshape.fill").tag(2)
            // The same gate as Settings' Dictus Pro row.
            if ProEntry.isVisible {
                Button {
                    showsPaywall = true
                } label: {
                    Label("Dictus Pro", systemImage: "crown.fill")
                }
            }
        }
        .navigationTitle(Text(verbatim: "Dictus"))
    }
}
