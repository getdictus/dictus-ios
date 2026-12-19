// DictusAppTests/WhatsNewViewTests.swift
import XCTest
import SwiftUI
import DictusCore
@testable import DictusApp

@MainActor
final class WhatsNewViewTests: XCTestCase {
    func testOnlyTheExpandedSheetAddsTheFullListIncludingHighlightedChanges() throws {
        let notes = try XCTUnwrap(ReleaseNotes.current(version: "2.1.0"))
        let sheet = WhatsNewView(notes: notes, onFinish: {})
        XCTAssertTrue(sheet.additionalChanges(at: .medium).isEmpty)
        XCTAssertEqual(sheet.additionalChanges(at: .large), notes.changes)
    }
}
