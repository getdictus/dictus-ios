// DictusApp/Views/IPadCommands.swift
import SwiftUI
import DictusCore

/// The wide and the compact tab bars share the same tab tags. A search request survives the
/// switch to Home until the sheet's list appears and can focus its search field.
struct TabNavigation {
    /// History's tag. Only a wide iPad window has that tab (#1346); elsewhere History is
    /// Home's sheet.
    static let historyTab = 3

    /// The Dictus Pro page's tag (#1351), under the same rule.
    static let proTab = 4

    var tab = 0
    var historySheet = false {
        didSet {
            if oldValue && !historySheet { searchRequested = false }
        }
    }
    var searchRequested = false

    /// The pages open in Settings, outermost first. Here and not in the Settings views, which
    /// a window that changes width replaces (a stack, or two columns), so it finds the user
    /// where they were (#1346).
    var settingsPath: [SettingsPage] = []

    /// Moves History when the window changes width (Split View, Stage Manager, a rotation of
    /// a tiled window): a tab in a wide one, Home's sheet elsewhere. A narrowing window lands
    /// on Home with the sheet closed; one that widens over the open sheet shows the tab, as
    /// long as History is still offered.
    mutating func windowWidthChanged(isWide: Bool, history: HistoryEntryPoint) {
        if !isWide, tab == Self.historyTab {
            tab = 0
        } else if isWide, historySheet, history == .open {
            let searching = searchRequested
            historySheet = false
            tab = Self.historyTab
            searchRequested = searching
        }
    }

    enum Shortcut {
        case home, models, settings, find
    }

    @MainActor
    mutating func perform(_ shortcut: Shortcut, hasHistoryTab: Bool, history: HistoryEntryPoint) {
        switch shortcut {
        case .home: tab = 0
        case .models: tab = 1
        case .settings: tab = 2
        case .find:
            guard history == .open else { return }
            tab = hasHistoryTab ? Self.historyTab : 0
            historySheet = !hasHistoryTab
            searchRequested = true
            return
        }
        historySheet = false
        searchRequested = false
    }
}

extension FocusedValues {
    @Entry var navigateDictus: ((TabNavigation.Shortcut) -> Void)?
    @Entry var historyIsOpen: Bool?
    @Entry var findInHistory: Binding<Bool>?
}

extension EnvironmentValues {
    @Entry var historySearchRequested: Binding<Bool> = .constant(false)
}

/// Scene commands give the iPadOS shortcut overlay the same localized labels as the tabs.
struct IPadCommands: Commands {
    @FocusedValue(\.navigateDictus) private var navigate
    @FocusedValue(\.historyIsOpen) private var historyIsOpen
    @FocusedValue(\.findInHistory) private var findInHistory

    var body: some Commands {
        if UIDevice.current.userInterfaceIdiom == .pad, let navigate {
            CommandMenu("Dictus") {
                Button("Home") { navigate(.home) }
                    .keyboardShortcut("1")
                Button("Models") { navigate(.models) }
                    .keyboardShortcut("2")
                Button("Settings") { navigate(.settings) }
                    .keyboardShortcut("3")
                if historyIsOpen == true {
                    Button("Search transcriptions") {
                        if let findInHistory {
                            findInHistory.wrappedValue = true
                        } else {
                            navigate(.find)
                        }
                    }
                    .keyboardShortcut("f")
                }
            }
        }
    }
}
