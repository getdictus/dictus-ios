// DictusAppTests/KeyboardPreparationLoadTests.swift
// A preparation asked for by the keyboard starts the load it waits for, and says when it fails (#1409).
import SwiftUI
import XCTest
@testable import DictusCore
@testable import DictusApp

/// WHY a hosted app test on the real `MainTabView`: the load always worked. What was missing is
/// the call to it from the view's two keyboard entries, and a screen that hears it fail.
///
/// The model is recorded as downloaded with no file on disk, as in the issue, so its load fails
/// for real. The host app's own `MainTabView` answers the same keyboard request as the one
/// these tests put in a window: "one load" below therefore covers both views too.
@MainActor
final class KeyboardPreparationLoadTests: XCTestCase {
    private static let modelID = "openai_whisper-small"
    private static let loadStarted = "from=idle to=loading reason=selectModel-proactive"
    private static let loadFailed = "context=selectModel-proactive"
    private static let keyboardRequest = "keyboard prepare-only URL"

    private static let keys = [
        SharedKeys.activeModel, SharedKeys.downloadedModels, SharedKeys.modelReady,
        SharedKeys.modelLoadState, SharedKeys.speechEngineChoice,
        SharedKeys.hasCompletedOnboarding, SharedKeys.lastVersionSeen
    ]
    private let coordinator = DictationCoordinator.shared
    private var stored: [String: Any] = [:]
    private var window: UIWindow?

    override func setUp() async throws {
        // First, because tearDown writes them back even when the lines below skip or fail.
        let defaults = AppGroup.defaults
        for key in Self.keys { stored[key] = defaults.object(forKey: key) }
        try XCTSkipIf(ModelManager.hasCompleteFilesOnDisk(Self.modelID), "the model is really installed here")
        // The host app's own launch preload must be over: it is not the load under test.
        try await waitUntil("no load is running") { self.coordinator.modelLoadState != .loading }

        defaults.set(Self.modelID, forKey: SharedKeys.activeModel)
        defaults.set(try JSONEncoder().encode([Self.modelID]), forKey: SharedKeys.downloadedModels)
        // False keeps the return to the foreground from starting a load of its own.
        defaults.set(false, forKey: SharedKeys.modelReady)
        defaults.removeObject(forKey: SharedKeys.speechEngineChoice)
        defaults.set(true, forKey: SharedKeys.hasCompletedOnboarding)
        WhatsNew.recordSeen()
        coordinator.resetStatus()
        coordinator.setModelLoadState(.idle, reason: "test")
        PersistentLog.fileURLOverrideForTesting = FileManager.default.temporaryDirectory
            .appendingPathComponent("KeyboardPreparationLoadTests-\(UUID().uuidString).log")
    }

    override func tearDown() async throws {
        // A failed model closes the screen at once, here and in the host app's window.
        NotificationCenter.default.post(name: .dictusModelPreparationChanged, object: nil, userInfo: [
            "sender": "KeyboardPreparationLoadTests", "id": Self.modelID, "state": "error"
        ])
        // Let both screens see it before the state goes back to what it was.
        try await Task.sleep(for: .milliseconds(500))
        NotificationCenter.default.post(name: .dictusModelPreparationChanged, object: nil, userInfo: [
            "sender": "KeyboardPreparationLoadTests", "id": Self.modelID, "state": "notDownloaded"
        ])
        window?.isHidden = true
        window = nil
        for (key, value) in Self.keys.map({ ($0, stored[$0]) }) { AppGroup.defaults.set(value, forKey: key) }
        PersistentLog.flush()
        if let url = PersistentLog.fileURLOverrideForTesting { try? FileManager.default.removeItem(at: url) }
        PersistentLog.fileURLOverrideForTesting = nil
    }

    /// The second entry alone, received by the two `MainTabView`s in the same turn.
    func testTheKeyboardNotificationStartsOneLoad() async throws {
        _ = try await showMainTabView()

        requestPreparation()
        XCTAssertEqual(coordinator.modelLoadState, .loading, "a second entry in this turn must see the load")

        try await waitUntil("the load ends") { self.coordinator.modelLoadState == .idle }
        try await Task.sleep(for: .milliseconds(500))
        XCTAssertEqual(lines(containing: Self.loadFailed).count, 1)
    }

    /// The real URL, which reaches both entries. `MainTabView`'s handler runs before
    /// `DictusApp`'s, which logs the request and posts the notification: a load logged first
    /// was started by the `.prepare` branch.
    func testThePrepareURLStartsOneLoadFromItsOwnBranch() async throws {
        let url = try XCTUnwrap(URL(string: "dictus://dictate?source=keyboard&intent=prepare"))
        XCTAssertEqual(KeyboardDictationURL.intent(from: url), .prepare)

        let opened = await UIApplication.shared.open(url)
        XCTAssertTrue(opened)
        try await waitUntil("the URL is handled") { !self.lines(containing: Self.keyboardRequest).isEmpty }
        try await waitUntil("the load ends") { self.coordinator.modelLoadState == .idle }
        try await Task.sleep(for: .milliseconds(500))

        let order = lines { $0.contains(Self.loadStarted) || $0.contains(Self.keyboardRequest) }
        XCTAssertEqual(order.count, 2, "\(order)")
        XCTAssertTrue(order.first?.contains(Self.loadStarted) == true, "\(order)")
        XCTAssertEqual(lines(containing: Self.loadFailed).count, 1)
    }

    func testAFailedLoadSaysWhyAndCanBeClosed() async throws {
        let root = try await showMainTabView()

        requestPreparation()
        try await waitUntil("the reason is on screen") {
            Self.element("modelPreparation.failure", in: root.view) != nil
        }
        XCTAssertEqual(
            Self.element("modelPreparation.failure", in: root.view)?.accessibilityLabel,
            DictationFailureMessage.userFacing(for: SpeechModelError.modelNotInstalled(identifier: Self.modelID))
        )
        // Longer than the ready state holds: the screen must not celebrate and leave.
        try await Task.sleep(for: .seconds(2))
        XCTAssertNil(Self.tabs(in: root), "the screen waits for the user")

        let close = try XCTUnwrap(Self.element("modelPreparation.close", in: root.view))
        XCTAssertTrue(close.accessibilityActivate())
        try await waitUntil("the tabs come back") { Self.tabs(in: root) != nil }
    }

    // MARK: - The app on screen

    private func requestPreparation() {
        NotificationCenter.default.post(name: .dictusKeyboardPreparationRequested, object: nil)
    }

    private func showMainTabView() async throws -> UIViewController {
        let scene = try XCTUnwrap(
            UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        )
        let proStatus = ProStatusManager()
        let view = MainTabView()
            .environmentObject(coordinator)
            .environmentObject(proStatus)
            .environmentObject(SubscriptionManager(
                proStatus: proStatus, listensForUpdates: false, scansAtLaunch: false
            ))
            .environmentObject(TranscriptionHistoryStore.shared)
            .environmentObject(ProTrialCoordinator(proStatus: proStatus))
            .environment(\.accessibilityEnabled, true)
        let root = UIHostingController(rootView: view)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = root
        window.isHidden = false
        self.window = window
        try await waitUntil("the tabs are on screen") { Self.tabs(in: root) != nil }
        return root
    }

    /// SwiftUI draws the `TabView` with a `UITabBarController`.
    private static func tabs(in controller: UIViewController) -> UITabBarController? {
        controller as? UITabBarController ?? controller.children.lazy.compactMap(tabs).first
    }

    /// SwiftUI nodes expose the UIKit getter without declaring protocol conformance.
    private static func element(_ identifier: String, in view: UIView) -> NSObject? {
        let elements = view.accessibilityElements as? [NSObject] ?? []
        let found = elements.first {
            $0.responds(to: #selector(getter: UIAccessibilityIdentification.accessibilityIdentifier))
                && $0.value(forKey: "accessibilityIdentifier") as? String == identifier
        }
        return found ?? view.subviews.lazy.compactMap { element(identifier, in: $0) }.first
    }

    private func lines(containing text: String) -> [String] { lines { $0.contains(text) } }

    private func lines(where matches: (String) -> Bool) -> [String] {
        PersistentLog.flush()
        return PersistentLog.read().split(separator: "\n").map(String.init).filter(matches)
    }

    /// Looks every 50 ms, and ends the test if `condition` still fails after 10 s.
    private func waitUntil(_ what: String, _ condition: () -> Bool) async throws {
        let deadline = Date().addingTimeInterval(10)
        while !condition() {
            guard Date() < deadline else {
                XCTFail("timed out: \(what)")
                throw TimedOut()
            }
            try await Task.sleep(for: .milliseconds(50))
        }
    }

    private struct TimedOut: Error {}
}
