// DictusCore/Tests/DictusCoreTests/KeyboardRebuildTests.swift
// Which grid rebuilds keep the page the user was on (#982).
import XCTest
@testable import DictusCore

final class KeyboardRebuildTests: XCTestCase {

    /// Mirrors the keyboard's `KeyboardPage` (vendored in DictusKeyboard, not reachable here).
    private enum Page: Equatable, CaseIterable {
        case normal, shifted, capslock, symbols1, symbols2
    }

    // MARK: - A rotation, fold or unfold keeps every page

    func testTransitionKeeps123() {
        XCTAssertEqual(KeyboardRebuild.transition.pageToRestore(Page.symbols1), .symbols1)
    }

    func testTransitionKeepsTheSecondSymbolsPage() {
        XCTAssertEqual(KeyboardRebuild.transition.pageToRestore(Page.symbols2), .symbols2)
    }

    func testTransitionKeepsCapsLock() {
        XCTAssertEqual(KeyboardRebuild.transition.pageToRestore(Page.capslock), .capslock)
    }

    func testTransitionKeepsEveryPage() {
        for page in Page.allCases {
            XCTAssertEqual(KeyboardRebuild.transition.pageToRestore(page), page, "\(page)")
        }
    }

    /// No grid yet (the controller's first build): nothing to restore.
    func testTransitionWithoutAPreviousGridRestoresNothing() {
        XCTAssertNil(KeyboardRebuild.transition.pageToRestore(Page?.none))
    }

    // MARK: - Every other rebuild starts on the letters, as before #982

    /// An appearance goes back to the letters on purpose (#889).
    func testAppearanceDoesNotKeepThePage() {
        for page in Page.allCases {
            XCTAssertNil(KeyboardRebuild.appearance.pageToRestore(page), "\(page)")
        }
    }

    func testLanguageLayoutOrGlobeChangeDoesNotKeepThePage() {
        XCTAssertNil(KeyboardRebuild.keysChanged.pageToRestore(Page.symbols1))
        XCTAssertNil(KeyboardRebuild.keysChanged.pageToRestore(Page.capslock))
    }

    func testOnlyTheTransitionKeepsThePage() {
        XCTAssertEqual(KeyboardRebuild.allCases.filter(\.keepsPage), [.transition])
    }

    /// The raw values are what `reloadLayout_begin rebuild=` prints.
    func testRawValuesAreWhatTheLogPrints() {
        XCTAssertEqual(KeyboardRebuild.transition.rawValue, "transition")
        XCTAssertEqual(KeyboardRebuild.appearance.rawValue, "appearance")
        XCTAssertEqual(KeyboardRebuild.keysChanged.rawValue, "keysChanged")
    }
}
