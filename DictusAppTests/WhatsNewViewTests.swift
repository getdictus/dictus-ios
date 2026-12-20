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

    func testOnlyTheExpandedSheetRendersTheHeadingAndLastChange() throws {
        let notes = try XCTUnwrap(ReleaseNotes.current(version: "2.1.0"))
        let last = try XCTUnwrap(notes.changes.last)
        let sheet = WhatsNewView(notes: notes, onFinish: {})

        // Host the scroll content directly. UIKit does not expose the SwiftUI scroll
        // view's children to an in-process test, and no drag animation is needed here.
        func content(_ detent: PresentationDetent) -> some View {
            sheet.notesContent(at: detent, isCompact: false)
                .environment(\.accessibilityEnabled, true)
        }

        let host = UIHostingController(rootView: content(.medium))
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = host
        window.isHidden = false
        defer { window.isHidden = true }

        for detent in [PresentationDetent.medium, .large, .medium] {
            host.rootView = content(detent)
            host.view.layoutIfNeeded()
            let elements = try XCTUnwrap(host.view.accessibilityElements as? [NSObject])
            let labels = elements.compactMap(\.accessibilityLabel)
            XCTAssertTrue(labels.contains(notes.title))

            // SwiftUI nodes expose the UIKit getter without declaring protocol conformance.
            let hasHeading = elements.contains {
                $0.responds(to: #selector(getter: UIAccessibilityIdentification.accessibilityIdentifier))
                    && $0.value(forKey: "accessibilityIdentifier") as? String == "whatsNew.more"
            }
            XCTAssertEqual(hasHeading, detent == .large)
            XCTAssertEqual(labels.contains { $0.contains(last.title) && $0.contains(last.text) }, detent == .large)
        }
    }
}
