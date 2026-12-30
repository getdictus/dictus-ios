// DictusAppTests/ClearHistoryRowTests.swift
// The "Clear history" row of Settings while the page stays up (#1448).
import SwiftUI
import XCTest
@testable import DictusCore
@testable import DictusApp

@MainActor
final class ClearHistoryRowTests: XCTestCase {

    private lazy var wait = ScreenWait()
    private let host = UIHostingController(rootView: AnyView(EmptyView()))
    private var window: UIWindow?

    override func setUp() async throws {
        XCTAssertNil(VoiceNoteProcessor.shared.clearHistory())
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        window = UIWindow(windowScene: scene)
        window?.rootViewController = host
        window?.isHidden = false
    }

    override func tearDown() async throws {
        window?.isHidden = true
        window = nil
        XCTAssertNil(VoiceNoteProcessor.shared.clearHistory())
    }

    /// Unsigned builds, such as CI's, have no App Group container: no journal, no history file and
    /// no voice note folder, so nothing here to check.
    private func requireContainer() throws {
        guard AppGroup.containerURL != nil else { throw XCTSkip("no App Group container") }
    }

    private func show(_ phase: ScenePhase) {
        let proStatus = ProStatusManager()
        host.rootView = AnyView(
            NavigationStack {
                SettingsView(path: .constant([]), clearCheckInterval: .milliseconds(200))
            }
            .environmentObject(DictationCoordinator.shared)
            .environmentObject(proStatus)
            .environmentObject(SubscriptionManager(proStatus: proStatus, listensForUpdates: false, scansAtLaunch: false))
            .environmentObject(TranscriptionHistoryStore.shared)
            .environmentObject(ProTrialCoordinator(proStatus: proStatus))
            .environment(\.scenePhase, phase)
            .environment(\.accessibilityEnabled, true)
        )
    }

    /// Without Dictus Pro the row is hidden rather than greyed out when there is nothing to delete.
    private var rowIsAvailable: Bool {
        let label = String(localized: "Clear history")
        return Self.nodes(in: host.view).contains {
            $0.accessibilityLabel?.hasPrefix(label) == true && !$0.accessibilityTraits.contains(.notEnabled)
        }
    }

    private func showSettings(_ phase: ScenePhase) async throws {
        show(phase)
        let title = String(localized: "Appearance")
        try await wait.until("Settings is on screen") {
            Self.nodes(in: host.view).contains { $0.accessibilityLabel == title }
        }
        // Past the first check, which would be the only one.
        try await Task.sleep(for: .seconds(1))
        XCTAssertFalse(rowIsAvailable)
    }

    private static func nodes(in view: UIView) -> [NSObject] {
        (view.accessibilityElements as? [NSObject] ?? []).filter { !($0 is UIView) } + view.subviews.flatMap(nodes)
    }

    /// Something to delete that nothing announces, as an audio whose share was cut short is a
    /// minute after its copy.
    private func leaveSomethingUnannounced() {
        let line = PolishDebugEntry(raw: "Bonjour", polished: nil, metrics: PolishMetrics(
            engine: "apple-fm", mode: "natural", targetLanguage: .french, detectedLanguage: "fr",
            rawCharCount: 1, polishedCharCount: 0, latencyMs: 1, outcome: .engineFailed))
        PolishEventStore.append(line.numbered(ClearHistory.currentNumber()))
    }

    /// It comes long after the page opened: one check a minute after that would miss it.
    func testTheRowComesBackHoweverLongThePageHasBeenUp() async throws {
        try requireContainer()
        try await showSettings(.active)

        leaveSomethingUnannounced()

        try await wait.until("the row is available", looks: 60) { rowIsAvailable }
    }

    /// Nothing is looked at while Dictus is not in front, and the row is right when it is again.
    func testTheRowIsNotLookedAtInTheBackground() async throws {
        try requireContainer()
        try await showSettings(.background)

        leaveSomethingUnannounced()
        try await Task.sleep(for: .seconds(1))
        XCTAssertFalse(rowIsAvailable)

        show(.active)
        try await wait.until("the row is available", looks: 60) { rowIsAvailable }
    }
}
