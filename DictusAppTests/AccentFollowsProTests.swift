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
    private lazy var wait = ScreenWait()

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
        // A red test must not leave the host app behind the preparation screen either.
        endPreparation()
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
        try await wait.until("the tabs are on screen") { Self.showsTabs(root) }

        // What the keyboard's `intent=prepare` URL posts.
        NotificationCenter.default.post(name: .dictusKeyboardPreparationRequested, object: nil)
        try await wait.until("the preparation screen replaces the tabs") { !Self.showsTabs(root) }

        // What the entitlement scan calls when it ends.
        proStatus.setProActive(after)

        let expected = after ? Self.proColour : AccentChoice.shippedBlue
        try await wait.until("the accent follows Pro \(before) -> \(after) behind the preparation screen") {
            AccentTheme.shared.choice == expected
        }
        XCTAssertFalse(Self.showsTabs(root), "the preparation screen must still be up")

        endPreparation()
        try await wait.until("the tabs come back") { Self.showsTabs(root) }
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
}
