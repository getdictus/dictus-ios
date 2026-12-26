// DictusAppTests/IPadCommandsTests.swift
import XCTest
import DictusCore
@testable import DictusApp

@MainActor
final class IPadCommandsTests: XCTestCase {
    func testFindFromSettingsOpensHomeSheetOrHistoryTab() {
        for hasHistoryTab in [false, true] {
            var navigation = TabNavigation(tab: 2)
            navigation.perform(.find, hasHistoryTab: hasHistoryTab, history: .open)
            XCTAssertEqual(navigation.tab, hasHistoryTab ? TabNavigation.historyTab : 0)
            XCTAssertEqual(navigation.historySheet, !hasHistoryTab)
            XCTAssertTrue(navigation.searchRequested)
        }
    }

    func testFindCannotRevealLockedOrHiddenHistory() {
        for entry in [HistoryEntryPoint.locked, .hidden] {
            var navigation = TabNavigation(tab: 1)
            navigation.perform(.find, hasHistoryTab: true, history: entry)
            XCTAssertEqual(navigation.tab, 1)
            XCTAssertFalse(navigation.historySheet)
            XCTAssertFalse(navigation.searchRequested)
        }
    }

    func testDismissingHistoryCancelsFindBeforeManualReopen() {
        var navigation = TabNavigation(historySheet: true)
        navigation.perform(.find, hasHistoryTab: false, history: .open)
        XCTAssertTrue(navigation.searchRequested)
        navigation.historySheet = false
        navigation.historySheet = true
        XCTAssertFalse(navigation.searchRequested)
    }

    func testTabShortcutsDismissHistoryAndCancelPendingFocus() {
        let tabs: [TabNavigation.Shortcut] = [.home, .models, .settings]
        for (index, shortcut) in tabs.enumerated() {
            var navigation = TabNavigation(historySheet: true, searchRequested: true)
            navigation.perform(shortcut, hasHistoryTab: false, history: .open)
            XCTAssertEqual(navigation.tab, index)
            XCTAssertFalse(navigation.historySheet)
            XCTAssertFalse(navigation.searchRequested)
        }
    }

    func testWideningOverTheHistorySheetShowsTheTab() {
        var navigation = TabNavigation(historySheet: true)
        navigation.windowWidthChanged(isWide: true, history: .open)
        XCTAssertEqual(navigation.tab, TabNavigation.historyTab)
        XCTAssertFalse(navigation.historySheet)
    }

    func testWideningKeepsAPendingSearch() {
        var navigation = TabNavigation(historySheet: true, searchRequested: true)
        navigation.windowWidthChanged(isWide: true, history: .open)
        XCTAssertTrue(navigation.searchRequested)
    }

    func testWideningLeavesTheSheetWhenHistoryIsNoLongerOffered() {
        for entry in [HistoryEntryPoint.locked, .hidden] {
            var navigation = TabNavigation(historySheet: true)
            navigation.windowWidthChanged(isWide: true, history: entry)
            XCTAssertEqual(navigation.tab, 0)
            XCTAssertTrue(navigation.historySheet)
        }
    }

    func testNarrowingOnHistoryLandsOnHomeAndLeavesOtherTabs() {
        // The Dictus Pro page stays too (#1351): it may have a purchase under way.
        for tab in [0, 1, 2, TabNavigation.historyTab, TabNavigation.proTab] {
            var navigation = TabNavigation(tab: tab)
            navigation.windowWidthChanged(isWide: false, history: .open)
            XCTAssertEqual(navigation.tab, tab == TabNavigation.historyTab ? 0 : tab)
            XCTAssertFalse(navigation.historySheet)
        }
    }

    func testSettingsPathIsTheSameInTheStackAndTheColumns() {
        // Nothing opened: the columns show Keyboard, a stack keeps showing the list.
        XCTAssertEqual(SettingsPage.shownBesideList([]), .keyboard)
        XCTAssertEqual(SettingsPage.path(page: .keyboard, pushed: [], from: []), [])
        // Sounds pushed over that Keyboard, then popped.
        let sounds = SettingsPage.path(page: .keyboard, pushed: [.sounds], from: [])
        XCTAssertEqual(sounds, [.keyboard, .sounds])
        XCTAssertEqual(SettingsPage.path(page: .keyboard, pushed: [], from: sounds), [.keyboard])
    }
}
