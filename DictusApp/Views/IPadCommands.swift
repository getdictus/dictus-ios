// DictusApp/Views/IPadCommands.swift
import SwiftUI
import DictusCore

/// The wide and the compact tab bars share the same tab tags. A search request survives the
/// switch to Home until the sheet's list appears and can focus its search field.
struct TabNavigation {
    /// History's tag. Only a wide iPad window has that tab (#1346); elsewhere History is
    /// Home's sheet.
    static let historyTab = 3

    var tab = 0
    var historySheet = false {
        didSet {
            if oldValue && !historySheet { searchRequested = false }
        }
    }
    var searchRequested = false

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
