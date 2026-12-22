// DictusAppTests/GlassCloseLabelTests.swift
import XCTest
import SwiftUI
@testable import DictusApp

/// The close crosses' touch target (#1335). The bug shows on iOS 26 only: without the
/// content shape the button's element is the 14 × 14 pt symbol there, and the whole
/// circle on iOS 27.
@MainActor
final class GlassCloseLabelTests: XCTestCase {
    func testThePaywallCrossIsTappableOverItsWholeCircle() throws {
        try assertTarget(of: GlassCloseLabel())
    }

    func testASmallerCircleKeepsAFullSizeTarget() throws {
        try assertTarget(of: GlassCloseLabel(font: .system(size: 17, weight: .medium), color: .secondary, diameter: 40))
    }

    private func assertTarget(of label: GlassCloseLabel, line: UInt = #line) throws {
        let button = Button {} label: { label }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(verbatim: "cross"))
            .environment(\.accessibilityEnabled, true)
        let host = UIHostingController(rootView: button)
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = host
        window.isHidden = false
        defer { window.isHidden = true }
        host.view.layoutIfNeeded()

        let elements = try XCTUnwrap(host.view.accessibilityElements as? [NSObject])
        let cross = try XCTUnwrap(elements.first { $0.accessibilityLabel == "cross" })
        XCTAssertGreaterThanOrEqual(cross.accessibilityFrame.width, 44, line: line)
        XCTAssertGreaterThanOrEqual(cross.accessibilityFrame.height, 44, line: line)
    }
}
