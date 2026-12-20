// DictusApp/Views/SidebarNavigationView.swift
// The iPad root navigation: a sidebar instead of the tab bar, behind the « iPad layout » experiment.
import SwiftUI
import DictusCore

/// Home, History, Models, Settings and Dictus Pro in a sidebar, with the chosen screen beside
/// it (#1174, iPad plan #783).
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

    /// The key of the « iPad layout » switch (Settings › Experiments), in the
    /// App Group. Off by default.
    static let experimentKey = "dictus.experiments.iPadLayout"

    /// History's tag in `selectedTab` (#1179). The tab bar has no such tab: History is
    /// Home's sheet there, so `MainTabView` brings Home back if the window narrows on it.
    static let historyTab = 3

    @EnvironmentObject private var history: TranscriptionHistoryStore
    @EnvironmentObject private var proStatus: ProStatusManager

    /// Observed so the History row and column follow the feature's switch in the Pro hub:
    /// the switch writes the App Group, which publishes nothing.
    @ObservedObject private var switches = ProFeatureSwitches.shared

    /// Whether the root navigation is this sidebar: a wide window (`AdaptiveLayout.isWide`,
    /// which is false on every iPhone and in compact iPad windows) and the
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

    /// What is pushed over that page (Sounds, a sound picker), emptied when
    /// another page is chosen.
    @State private var settingsPagePath = NavigationPath()

    /// The record the user chose in History's list (#1179), kept here for the reason
    /// `settingsPage` is. What the next column shows is derived from it
    /// (`shownHistoryRecord`), so a deleted or locked record never stays on screen.
    @State private var historyChoice: UUID?

    /// History's list and record side by side when it opens, as Settings does.
    @State private var historyColumns: NavigationSplitViewVisibility = .doubleColumn

    /// Whether History may be read: Pro and the feature switched on. Touches the observed
    /// objects so the column relocks or unlocks as they move (as `HistoryView` does).
    private var historyIsAvailable: Bool {
        _ = switches.isOn(.history)
        _ = proStatus.isProActive
        return HistoryAvailability.isEntitled
    }

    private var shownHistoryRecord: TranscriptionRecord? {
        HistoryColumnSelection.shown(
            chosen: historyChoice,
            records: history.records,
            isAvailable: historyIsAvailable
        )
    }

    /// What History's list highlights and writes: it reads the record shown, and a tap
    /// records the choice.
    private var historyColumnSelection: Binding<UUID?> {
        Binding(
            get: { shownHistoryRecord?.id },
            set: { historyChoice = $0 }
        )
    }

    /// The History row: wherever Home offers the history open (`HistoryEntryPoint.open`),
    /// and for as long as History is on screen, so a subscription that lapses there does
    /// not leave the column without its row. Locked, Home's hint opens the paywall as on
    /// an iPhone; hidden, nothing in the app names History (#236).
    private var historyRowIsVisible: Bool {
        _ = switches.isOn(.history)
        _ = proStatus.isProActive
        return HistoryAvailability.entryPoint == .open || selectedTab == Self.historyTab
    }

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
            } else if selectedTab == Self.historyTab {
                // History as a column (#1179), laid out as Settings is and for the same
                // reasons: the list in the content column, the record in the detail.
                NavigationSplitView(columnVisibility: $historyColumns) {
                    sidebar
                } content: {
                    HistoryView(columnSelection: historyColumnSelection)
                        .navigationSplitViewColumnWidth(min: 300, ideal: 340, max: 380)
                } detail: {
                    NavigationStack {
                        if let record = shownHistoryRecord {
                            HistoryRecordDetail(record: record)
                        } else {
                            // Empty or locked: the list says why, in its own column.
                            Color.dictusBackground.ignoresSafeArea()
                        }
                    }
                    // Another record is another screen: its copy confirmation and its
                    // vocabulary sheet do not carry over.
                    .id(shownHistoryRecord?.id)
                }
                .navigationSplitViewStyle(.balanced)
            } else {
                NavigationSplitView {
                    sidebar
                } detail: {
                    NavigationStack {
                        switch selectedTab {
                        case 1: ModelManagerView(modelManager: modelManager)
                        default: HomeView(modelManager: modelManager, showHistory: .constant(false))
                        }
                    }
                    // One stack per screen, as each tab has its own: without the id a
                    // screen pushed in Models would stay on top after choosing Home.
                    .id(selectedTab)
                    // Home's hint and swipe open History's column, not its sheet.
                    .environment(\.openHistoryColumn, OpenHistoryColumnAction {
                        selectedTab = Self.historyTab
                    })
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
            if historyRowIsVisible {
                Label("History", systemImage: ProFeature.history.icon).tag(Self.historyTab)
            }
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
