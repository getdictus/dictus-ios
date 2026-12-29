// DictusAppTests/KeyboardPreparationLoadTests.swift
// A preparation asked for by the keyboard starts the load it waits for, and says when it fails (#1409).
import Combine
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
    private static let launchWarmUpFailed = "engineWarmUpFailed context=init-preload"
    private static let audioFailed = "engineWarmUpFailed context=didBecomeActive"
    /// `SimulatedAudioServerReset`: every audio session activation fails while it is set.
    private static let audioFailureKey = "debugSimulateAudioServerResetMs"
    private static let keyboardRequest = "keyboard prepare-only URL"

    private static let keys = [
        SharedKeys.activeModel, SharedKeys.downloadedModels, SharedKeys.modelReady,
        SharedKeys.modelLoadState, SharedKeys.speechEngineChoice,
        SharedKeys.hasCompletedOnboarding, SharedKeys.lastVersionSeen,
        SharedKeys.keyboardRequestID, SharedKeys.keyboardRequestedAt
    ]
    private let coordinator = DictationCoordinator.shared
    private var stored: [String: Any] = [:]
    private var window: UIWindow?
    /// Set once setUp has changed the app's state. A skipped test must not tell the app that
    /// an installed model is gone.
    private var isPrepared = false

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
        isPrepared = true
    }

    override func tearDown() async throws {
        window?.isHidden = true
        window = nil
        UserDefaults.standard.removeObject(forKey: Self.audioFailureKey)
        if isPrepared {
            coordinator.abandonedModel = nil
            coordinator.setModelLoadState(.idle, reason: "test")
        }
        // Before the screen closes: the tabs read these again when they come back.
        for (key, value) in Self.keys.map({ ($0, stored[$0]) }) { AppGroup.defaults.set(value, forKey: key) }
        if isPrepared {
            // An error without a reason closes the screen at once, in the host app's window too.
            postModelState("error")
            try await Task.sleep(for: .milliseconds(500))
            // Then every live `ModelManager` gets back what it read at launch from the settings.
            let recorded = (stored[SharedKeys.downloadedModels] as? Data)
                .flatMap { try? JSONDecoder().decode([String].self, from: $0) } ?? []
            postModelState(recorded.contains(Self.modelID) ? "ready" : "notDownloaded")
        }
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

    /// The real URL, which reaches both entries: `MainTabView`'s `.prepare` branch, and
    /// `DictusApp`'s handler, which posts the notification. SwiftUI runs them in either order,
    /// so this asserts one load for the two, not which of them started it.
    func testThePrepareURLReachesBothEntriesAndStartsOneLoad() async throws {
        let url = try XCTUnwrap(URL(string: "dictus://dictate?source=keyboard&intent=prepare"))
        XCTAssertEqual(KeyboardDictationURL.intent(from: url), .prepare)
        // An old mic request is no reason to refuse a preparation (#1393).
        AppGroup.defaults.set("old", forKey: SharedKeys.keyboardRequestID)
        AppGroup.defaults.set(1.0, forKey: SharedKeys.keyboardRequestedAt)

        let opened = await UIApplication.shared.open(url)
        XCTAssertTrue(opened)
        try await waitUntil("the URL is handled") { !self.lines(containing: Self.keyboardRequest).isEmpty }
        try await waitUntil("the load ends") { self.coordinator.modelLoadState == .idle }
        try await Task.sleep(for: .milliseconds(500))

        XCTAssertEqual(lines(containing: Self.loadStarted).count, 1)
        XCTAssertEqual(lines(containing: Self.loadFailed).count, 1)
    }

    func testAFailedLoadSaysWhyAndCanBeClosed() async throws {
        let root = try await showMainTabView()

        requestPreparation()
        try await assertTheScreenSays(Self.notInstalled, thenCloses: root)
    }

    /// A Parakeet, Nemotron or Cohere model with files missing is `.error` before any tap. The
    /// state is posted rather than read from the disk: with a real incomplete Parakeet, the
    /// app's own repair would download it.
    func testAModelAlreadyInErrorSaysWhyAndCanBeClosed() async throws {
        let root = try await showMainTabView()
        postModelState("error", error: ModelManager.incompleteDownloadMessage)

        requestPreparation()
        try await assertTheScreenSays(Self.notInstalled, thenCloses: root)
    }

    func testADownloadThatFailsBehindTheScreenSaysWhyAndCanBeClosed() async throws {
        let root = try await showMainTabView()
        postModelState("downloading")
        requestPreparation()
        try await waitUntil("the screen is up") { Self.tabs(in: root) == nil }
        try await waitUntil("the load ends") { self.coordinator.modelLoadState == .idle }

        postModelState("error", error: "The connection was lost.")
        try await assertTheScreenSays("The connection was lost.", thenCloses: root)
    }

    /// The ready state holds for 1.5 s before the screen closes itself. A failure that lands in
    /// that time keeps the screen up, and a later success still closes it.
    func testAFailureDuringTheReadyStateStaysUntilALaterSuccess() async throws {
        let root = try await showMainTabView()
        coordinator.setModelLoadState(.ready, reason: "test")
        requestPreparation()
        try await waitUntil("the screen is up") { Self.tabs(in: root) == nil }
        try await Task.sleep(for: .milliseconds(200))

        coordinator.setModelLoadState(
            .idle, reason: "test", failure: SpeechModelError.modelNotInstalled(identifier: Self.modelID)
        )
        try await assertTheScreenSays(Self.notInstalled, in: root)

        coordinator.setModelLoadState(.loading, reason: "test")
        try await Task.sleep(for: .milliseconds(200))
        coordinator.setModelLoadState(.ready, reason: "test")
        try await waitUntil("the success closes the screen") { Self.tabs(in: root) != nil }
    }

    // MARK: - The return to the foreground (#486)

    /// The tap brings Dictus to the front, so the foreground warm-up can run during the load.
    func testAnAudioFailureDuringTheKeyboardsLoadLeavesItRunning() async throws {
        _ = try await showMainTabView()
        failAudioSession()

        requestPreparation()
        await coordinator.warmUpEngineOnForeground()
        XCTAssertEqual(coordinator.modelLoadState, .loading, "the keyboard's load is still running")
        XCTAssertEqual(lines(containing: Self.audioFailed).count, 1)

        requestPreparation()
        try await waitUntil("the load ends") { self.coordinator.modelLoadState == .idle }
        try await Task.sleep(for: .milliseconds(500))
        XCTAssertEqual(lines(containing: Self.loadStarted).count, 1)
        XCTAssertEqual(lines(containing: Self.loadFailed).count, 1)
    }

    func testAnAudioFailureLeavesALoadedModelReady() async throws {
        coordinator.setModelLoadState(.ready, reason: "test")
        failAudioSession()

        await coordinator.warmUpEngineOnForeground()

        XCTAssertEqual(coordinator.modelLoadState, .ready)
        XCTAssertEqual(lines(containing: Self.audioFailed).count, 1)
    }

    func testAnAudioFailureAfterTheForegroundLoadLeavesTheModelReady() async throws {
        AppGroup.defaults.set(true, forKey: SharedKeys.modelReady)

        await coordinator.warmUpEngineOnForeground { onModelLoaded in
            onModelLoaded(Self.modelID)
            throw AudioEngineError.phoneCallActive(evidence: "test")
        }

        XCTAssertEqual(coordinator.modelLoadState, .ready)
        XCTAssertEqual(lines(containing: "reason=didBecomeActive-failed").count, 0)
        XCTAssertEqual(lines(containing: Self.audioFailed).count, 1)
    }

    // MARK: - The launch (#486)

    /// Dictus was closed and the keyboard's mic opened it during a call: the model loads, then
    /// the audio engine refuses to start.
    func testAnAudioFailureAtLaunchLeavesTheModelReady() async throws {
        let root = try await showMainTabView()

        await coordinator.runLaunchPreload { onModelLoaded in
            self.requestPreparation()
            try await self.waitUntil("the screen is up") { Self.tabs(in: root) == nil }
            onModelLoaded(Self.modelID)
            throw AudioEngineError.phoneCallActive(evidence: "test")
        }

        XCTAssertEqual(coordinator.modelLoadState, .ready)
        XCTAssertEqual(lines(containing: Self.launchWarmUpFailed).count, 1)
        XCTAssertEqual(lines(containing: "reason=init-preload-failed").count, 0)
        try await waitUntil("the screen closes itself") { Self.tabs(in: root) != nil }
    }

    /// The deadline (#428) gives up first, then the load lands and publishes its engine.
    func testAnAudioFailureAfterTheLaunchDeadlineLeavesTheModelReady() async throws {
        await coordinator.runLaunchPreload { onModelLoaded in
            // What the deadline writes.
            self.coordinator.modelLoadEpoch += 1
            self.coordinator.abandonedModel = Self.modelID
            self.coordinator.setModelLoadState(.idle, reason: ModelPreparationOutcome.deadlineExpiredReason)
            onModelLoaded(Self.modelID)
            throw AudioEngineError.phoneCallActive(evidence: "test")
        }

        XCTAssertEqual(coordinator.modelLoadState, .ready)
        XCTAssertNil(coordinator.abandonedModel)
        XCTAssertEqual(lines(containing: Self.launchWarmUpFailed).count, 1)
    }

    func testALaunchLoadThatFailsIsStillAFailure() async throws {
        var message: String?
        let observer = NotificationCenter.default.publisher(for: .dictusModelLoadStateChanged)
            .sink { message = $0.userInfo?["message"] as? String }
        defer { observer.cancel() }

        await coordinator.runLaunchPreload()

        XCTAssertEqual(coordinator.modelLoadState, .idle)
        XCTAssertEqual(message, Self.notInstalled)
        XCTAssertEqual(lines(containing: "reason=init-preload-failed").count, 1)
        XCTAssertEqual(lines(containing: Self.launchWarmUpFailed).count, 1)
    }

    private func failAudioSession() {
        AppGroup.defaults.set(true, forKey: SharedKeys.modelReady)
        UserDefaults.standard.set(3_600_000, forKey: Self.audioFailureKey)
    }

    // MARK: - The app on screen

    private static let notInstalled = DictationFailureMessage.userFacing(
        for: SpeechModelError.modelNotInstalled(identifier: modelID)
    )

    private func assertTheScreenSays(_ reason: String, thenCloses root: UIViewController) async throws {
        try await assertTheScreenSays(reason, in: root)
        let close = try XCTUnwrap(Self.element("modelPreparation.close", in: root.view))
        XCTAssertTrue(close.accessibilityActivate())
        try await waitUntil("the tabs come back") { Self.tabs(in: root) != nil }
    }

    private func assertTheScreenSays(_ reason: String, in root: UIViewController) async throws {
        try await waitUntil("the reason is on screen") {
            Self.element("modelPreparation.failure", in: root.view) != nil
        }
        // Longer than the ready state holds: the screen must not celebrate and leave.
        try await Task.sleep(for: .seconds(2))
        XCTAssertEqual(Self.element("modelPreparation.failure", in: root.view)?.accessibilityLabel, reason)
        XCTAssertNil(Self.tabs(in: root), "the screen waits for the user")
    }

    /// What a `ModelManager` tells the others about the model.
    private func postModelState(_ state: String, error: String? = nil) {
        var info = ["sender": "KeyboardPreparationLoadTests", "id": Self.modelID, "state": state]
        info["error"] = error
        NotificationCenter.default.post(name: .dictusModelPreparationChanged, object: nil, userInfo: info)
    }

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

    private func lines(containing text: String) -> [String] {
        PersistentLog.flush()
        return PersistentLog.read().split(separator: "\n").map(String.init).filter { $0.contains(text) }
    }

    /// Looks every 50 ms, and ends the test if `condition` still fails after 200 looks:
    /// a stalled main thread uses up a deadline, not looks (#1402).
    private func waitUntil(_ what: String, _ condition: () -> Bool) async throws {
        var looksLeft = 200
        while !condition() {
            guard looksLeft > 0 else {
                XCTFail("timed out: \(what)")
                throw TimedOut()
            }
            looksLeft -= 1
            try await Task.sleep(for: .milliseconds(50))
        }
    }

    private struct TimedOut: Error {}
}
