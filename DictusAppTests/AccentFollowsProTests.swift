// DictusAppTests/AccentFollowsProTests.swift
// Pro ending or starting behind a full-screen overlay repaints the app (#1290).
import SwiftUI
import XCTest
@testable import DictusCore
@testable import DictusApp

/// WHY a hosted app test on the real `MainTabView`: `AccentTheme.reload()` always worked.
/// What was lost is the call to it, which sat on the tabs, and the preparation screen takes
/// the tabs out of the view tree. Only the view itself, drawn in a window, can show that.
///
/// The host app has its own `MainTabView`, but its `ProStatusManager` is another instance
/// that nothing here refreshes, so it cannot reload the accent in this one's place.
@MainActor
final class AccentFollowsProTests: XCTestCase {
    private static let proColour = AccentChoice(palette: .mint)
    private static let modelID = "accent-follows-pro-test-model"

    /// Everything `AccentSettings.effective` and the preparation screen read.
    private static let keys = [
        AccentSettings.Keys.palette, SharedKeys.proActive,
        SharedKeys.proTrialStartedAt, SharedKeys.proTrialEndsAt, SharedKeys.debugProEntitlementForced,
        SharedKeys.activeModel
    ]
    private var stored: [String: Any] = [:]
    private var window: UIWindow?

    override func setUp() async throws {
        let defaults = AppGroup.defaults
        for key in Self.keys {
            stored[key] = defaults.object(forKey: key)
            defaults.removeObject(forKey: key)
        }
        defaults.set(Self.proColour.palette.rawValue, forKey: AccentSettings.Keys.palette)
        // A model nobody has, so nothing but this test ends the preparation screen.
        defaults.set(Self.modelID, forKey: SharedKeys.activeModel)
    }

    override func tearDown() async throws {
        window?.isHidden = true
        window = nil
        for key in Self.keys { AppGroup.defaults.set(stored[key], forKey: key) }
        AccentTheme.shared.reload()
    }

    func testProLostBehindThePreparationScreenBringsTheBlueBack() async throws {
        try await assertAccentFollowsPro(from: true, to: false)
    }

    func testProAcquiredBehindThePreparationScreenDrawsTheProColour() async throws {
        try await assertAccentFollowsPro(from: false, to: true)
    }

    private func assertAccentFollowsPro(from before: Bool, to after: Bool) async throws {
        AppGroup.defaults.set(before, forKey: SharedKeys.proActive)
        AccentTheme.shared.reload()
        XCTAssertEqual(AccentTheme.shared.choice, before ? Self.proColour : .shippedBlue)
        let proStatus = ProStatusManager()
        XCTAssertEqual(proStatus.isProActive, before)
        let root = try showMainTabView(proStatus: proStatus)
        try await waitUntil("the tabs are on screen") { Self.showsTabs(root) }

        // What the keyboard's `intent=prepare` URL posts.
        NotificationCenter.default.post(name: .dictusKeyboardPreparationRequested, object: nil)
        try await waitUntil("the preparation screen replaces the tabs") { !Self.showsTabs(root) }

        // What the entitlement scan calls when it ends.
        proStatus.setProActive(after)

        let expected = after ? Self.proColour : AccentChoice.shippedBlue
        try await waitUntil("the accent follows Pro \(before) -> \(after) behind the preparation screen") {
            AccentTheme.shared.choice == expected
        }
        XCTAssertFalse(Self.showsTabs(root), "the preparation screen must still be up")

        endPreparation()
        try await waitUntil("the tabs come back") { Self.showsTabs(root) }
        XCTAssertEqual(AccentTheme.shared.choice, expected)
    }

    private func showMainTabView(proStatus: ProStatusManager) throws -> UIViewController {
        let scene = try XCTUnwrap(
            UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        )
        let view = MainTabView()
            .environmentObject(DictationCoordinator.shared)
            .environmentObject(proStatus)
            .environmentObject(SubscriptionManager(
                proStatus: proStatus, listensForUpdates: false, scansAtLaunch: false
            ))
            .environmentObject(TranscriptionHistoryStore.shared)
            .environmentObject(ProTrialCoordinator(proStatus: proStatus))
        let root = UIHostingController(rootView: view)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = root
        window.isHidden = false
        self.window = window
        return root
    }

    /// A failed preparation closes the screen at once, here and in the host app's window.
    private func endPreparation() {
        NotificationCenter.default.post(name: .dictusModelPreparationChanged, object: nil, userInfo: [
            "sender": "AccentFollowsProTests", "id": Self.modelID, "state": "error"
        ])
    }

    /// SwiftUI draws the `TabView` with a `UITabBarController`.
    private static func showsTabs(_ controller: UIViewController) -> Bool {
        controller is UITabBarController || controller.children.contains(where: showsTabs)
    }

    /// Looks every 50 ms, and ends the test if `condition` still fails after 200 looks.
    ///
    /// WHY looks and not a deadline (#1402): on a loaded host the main thread can stall for
    /// seconds in one block, and a deadline then ends the wait before SwiftUI had a turn to
    /// put the tabs back. On an idle Mac the ceiling is the same 10 s.
    private func waitUntil(_ what: String, _ condition: () -> Bool) async throws {
        var looksLeft = 200
        while !condition() {
            guard looksLeft > 0 else {
                XCTFail("timed out: \(what)")
                // A red test must not leave the host app behind the screen either.
                endPreparation()
                throw TimedOut()
            }
            looksLeft -= 1
            try await Task.sleep(for: .milliseconds(50))
        }
    }

    private struct TimedOut: Error {}
}
