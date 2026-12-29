// DictusApp/Views/SettingsPage.swift
// The pages Settings opens, one list for the iPhone stack and the iPad's two columns.
import SwiftUI
import DictusCore

/// A page Settings opens (#1176, iPad plan #783).
///
/// One list for both layouts: the iPhone layout pushes the page from a `NavigationLink`,
/// the two columns show it beside the list. Naming the pages once is what keeps a row
/// from leading to one screen in one layout and another screen in the other.
///
/// The pages opened from another page (Sounds, a sound, the learned words, the app icon) are
/// here too: where the user is in Settings is then one array of `SettingsPage`, which a window
/// that changes width hands from the stack to the columns and back (`TabNavigation.settingsPath`).
enum SettingsPage: Hashable {
    case keyboard
    /// The Pro accent colour (#1186), listed on every build.
    case appearance
    /// The switches of features under test (#1203), listed in Debug and TestFlight builds only
    /// (`ExperimentsMenu`), and only while the page has a switch
    /// (`KeyboardExperimentsView.hasSwitches`).
    case experiments
    case whatsNew
    case licenses
    case diagnostic
    case debugLogs
    /// The hidden polish debug page, five taps on Version (#141).
    case polishDebug
    /// Opened from Keyboard.
    case sounds
    /// Opened from Keyboard: the learned words, one of them deleted at a time (#820).
    case learnedWords
    /// The sound of one event, opened from Sounds.
    case soundPicker(SoundSettingsView.SoundEvent)
    /// Opened from Appearance.
    case appIcon
}

extension SettingsPage {
    /// The page the columns show beside the list for a path: Keyboard until the user opens one.
    static func shownBesideList(_ path: [SettingsPage]) -> SettingsPage { path.first ?? .keyboard }

    /// The path once the pages over `page` become `pushed`. Keyboard shown only because nothing
    /// was opened stays out of it, so a window that narrows then shows the list.
    static func path(page: SettingsPage, pushed: [SettingsPage], from path: [SettingsPage]) -> [SettingsPage] {
        path.isEmpty && pushed.isEmpty ? [] : [page] + pushed
    }
}

/// The screen a `SettingsPage` opens: the same view in both layouts.
struct SettingsPageView: View {
    let page: SettingsPage

    var body: some View {
        switch page {
        case .keyboard:
            KeyboardSettingsView()
        case .appearance:
            AppearanceSettingsView()
        case .experiments:
            KeyboardExperimentsView()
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
        case .sounds:
            SoundSettingsView()
        case .learnedWords:
            LearnedWordsView()
        case .soundPicker(let event):
            SoundEventPickerView(event: event)
        case .appIcon:
            AppIconSettingsView()
        }
    }
}
