// DictusAppTests/IPadCommandsTests.swift
import XCTest
import DictusCore
@testable import DictusApp

@MainActor
final class IPadCommandsTests: XCTestCase {
    func testFindFromSettingsOpensHomeSheetOrSidebarColumn() {
        for sidebar in [false, true] {
            var navigation = TabNavigation(tab: 2)
            navigation.perform(.find, sidebar: sidebar, history: .open)
            XCTAssertEqual(navigation.tab, sidebar ? SidebarNavigationView.historyTab : 0)
            XCTAssertEqual(navigation.historySheet, !sidebar)
            XCTAssertTrue(navigation.searchRequested)
        }
    }

    func testFindCannotRevealLockedOrHiddenHistory() {
        for entry in [HistoryEntryPoint.locked, .hidden] {
            var navigation = TabNavigation(tab: 1)
            navigation.perform(.find, sidebar: true, history: entry)
            XCTAssertEqual(navigation.tab, 1)
            XCTAssertFalse(navigation.historySheet)
            XCTAssertFalse(navigation.searchRequested)
        }
    }

    func testDismissingHistoryCancelsFindBeforeManualReopen() {
        var navigation = TabNavigation(historySheet: true)
        navigation.perform(.find, sidebar: false, history: .open)
        XCTAssertTrue(navigation.searchRequested)
        navigation.historySheet = false
        navigation.historySheet = true
        XCTAssertFalse(navigation.searchRequested)
    }

    func testTabShortcutsDismissHistoryAndCancelPendingFocus() {
        let tabs: [TabNavigation.Shortcut] = [.home, .models, .settings]
        for (index, shortcut) in tabs.enumerated() {
            var navigation = TabNavigation(historySheet: true, searchRequested: true)
            navigation.perform(shortcut, sidebar: false, history: .open)
            XCTAssertEqual(navigation.tab, index)
            XCTAssertFalse(navigation.historySheet)
            XCTAssertFalse(navigation.searchRequested)
        }
    }
}
