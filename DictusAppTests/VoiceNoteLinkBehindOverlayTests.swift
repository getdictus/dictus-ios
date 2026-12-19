// DictusAppTests/VoiceNoteLinkBehindOverlayTests.swift
// A voice note link opened behind a full-screen overlay opens its note when it closes (#1295),
// or on the next return to the app when the app leaves the foreground first (#1298).
import SwiftUI
import XCTest
@testable import DictusCore
@testable import DictusApp

/// WHY a hosted app test on the real `MainTabView`: `VoiceNoteProcessor.open` always set the
/// request. What was lost is Home coming forward for it: the handler sat on the tabs, which
/// the preparation screen takes out of the view tree, and a sheet on a tab that is not
/// selected does not present. Only the view itself, drawn in a window, can show that.
@MainActor
final class VoiceNoteLinkBehindOverlayTests: XCTestCase {
    private static let modelID = "voice-note-link-test-model"
    private static let home = 0
    private static let settings = 2

    /// What the preparation screen and What's new read.
    private static let keys = [SharedKeys.activeModel, SharedKeys.lastVersionSeen]
    private var stored: [String: Any] = [:]
    private var window: UIWindow?

    override func setUp() async throws {
        let defaults = AppGroup.defaults
        for key in Self.keys { stored[key] = defaults.object(forKey: key) }
        // A model nobody has, so nothing but this test ends the preparation screen.
        defaults.set(Self.modelID, forKey: SharedKeys.activeModel)
        // What's new is a sheet too: keep it away from the one these tests look for.
        WhatsNew.recordSeen()
        VoiceNoteProcessor.shared.presentation = nil
    }

    override func tearDown() async throws {
        endPreparation()
        VoiceNoteProcessor.shared.presentation = nil
        // Runs whether the wait below succeeds or throws: a failed test must not leave its
        // window, fake model or What's new version to the next one.
        defer {
            window?.isHidden = true
            window = nil
            for key in Self.keys { AppGroup.defaults.set(stored[key], forKey: key) }
        }
        // The sheet closes before the window goes: a window hidden mid-dismissal keeps the
        // dismissal pending, and when it ends, SwiftUI writes nil into the shared
        // `presentation`, which can erase the next test's link (#1296's CI run).
        if let root = window?.rootViewController {
            try await waitUntil("the sheet closes") { !Self.presentsASheet(root) && !Self.aSheetIsClosing() }
        }
    }

    func testALinkOpenedBehindThePreparationScreenOpensTheNoteWhenItCloses() async throws {
        let root = try await showMainTabViewOnSettings()
        try await raisePreparation(over: root)

        // What `DictusApp` calls for `dictus://voice-note?id=…`. No note has this id: the
        // sheet then shows its empty state, and no stored note is touched.
        let note = UUID()
        VoiceNoteProcessor.shared.open(note)
        try await Task.sleep(for: .seconds(1))
        XCTAssertNil(Self.tabs(in: root), "the preparation screen must still be up")
        XCTAssertFalse(Self.presentsASheet(root), "the note must not open over the preparation screen")

        endPreparation()
        try await waitUntil("the note opens on its own when the preparation screen closes") {
            Self.presentsASheet(root)
        }
        XCTAssertEqual(Self.tabs(in: root)?.selectedIndex, Self.home)
        XCTAssertEqual(VoiceNoteProcessor.shared.presentation?.focus, note)
    }

    func testALinkOpenedWithTheTabsOnScreenBringsHomeForwardAndOpensTheNote() async throws {
        let root = try await showMainTabViewOnSettings()

        let note = UUID()
        VoiceNoteProcessor.shared.open(note)
        try await waitUntil("the note opens over the tabs") { Self.presentsASheet(root) }
        XCTAssertEqual(Self.tabs(in: root)?.selectedIndex, Self.home)
        XCTAssertEqual(VoiceNoteProcessor.shared.presentation?.focus, note)
    }

    /// #1298: the cold-start swipe-back overlay only ends when the app goes to the background,
    /// and the voice note screen lasts one activation (#620), so the request used to be
    /// cleared there before it was ever drawn. A request nobody saw now waits for the next
    /// return. The preparation screen stands in for the overlay: both hide the tabs, and the
    /// processor cannot tell them apart. The link names a note that is not unread, as an
    /// already-read note is not: the app's own "unread notes" path would never raise it, so
    /// only the link can open it (`VoiceNoteStackSession` opens a read or unknown focus alone).
    func testALinkNeverShownBeforeTheAppLeftTheForegroundOpensOnTheNextReturn() async throws {
        let root = try await showMainTabViewOnSettings()
        try await raisePreparation(over: root)

        // The link, then `.background`, in one main-actor turn: no window can draw the sheet
        // in between. With a one-second wait here, a full run of DictusAppTests saw another
        // window draw it (two `present` lines in the log while this window still showed the
        // preparation screen), and a request shown anywhere rightly closes with the activation. That the note never
        // opens over the screen hiding the tabs is #1295's test, above.
        let note = UUID()
        VoiceNoteProcessor.shared.open(note)
        VoiceNoteProcessor.shared.appWentToBackground()
        XCTAssertNil(VoiceNoteProcessor.shared.presentation, "nothing is presented while the app is away")
        // What `DictusApp` calls on the next `.active`.
        VoiceNoteProcessor.shared.appBecameActive()
        XCTAssertEqual(VoiceNoteProcessor.shared.presentation?.focus, note,
                       "the link the user opened must come back on the next return")

        endPreparation()
        try await waitUntil("the note opens once the tabs are back") { Self.presentsASheet(root) }
        XCTAssertEqual(Self.tabs(in: root)?.selectedIndex, Self.home)
        XCTAssertEqual(VoiceNoteProcessor.shared.presentation?.focus, note)
    }

    /// #620 still holds for a note that was really shown: the screen closes when the app
    /// leaves the foreground, and the next return does not bring that link back.
    func testANoteReallyShownStillClosesWhenTheAppLeavesTheForeground() async throws {
        let root = try await showMainTabViewOnSettings()

        let note = UUID()
        VoiceNoteProcessor.shared.open(note)
        try await waitUntil("the note opens over the tabs") { Self.presentsASheet(root) }

        VoiceNoteProcessor.shared.appWentToBackground()
        XCTAssertNil(VoiceNoteProcessor.shared.presentation)
        try await waitUntil("the sheet closes with the app") { !Self.presentsASheet(root) && !Self.aSheetIsClosing() }

        VoiceNoteProcessor.shared.appBecameActive()
        XCTAssertNotEqual(VoiceNoteProcessor.shared.presentation?.focus, note,
                          "a link already shown must not come back on the next return")
    }

    /// The control for the first test: Settings really was the selected tab, and only a link
    /// takes the user off it.
    func testWithoutALinkThePreparationScreenGivesSettingsBack() async throws {
        let root = try await showMainTabViewOnSettings()
        try await raisePreparation(over: root)
        endPreparation()
        try await waitUntil("the tabs come back") { Self.tabs(in: root) != nil }
        try await Task.sleep(for: .seconds(1))
        XCTAssertEqual(Self.tabs(in: root)?.selectedIndex, Self.settings)
        XCTAssertFalse(Self.presentsASheet(root))
    }

    // MARK: - The app on screen

    private func showMainTabViewOnSettings() async throws -> UIViewController {
        let scene = try XCTUnwrap(
            UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        )
        let proStatus = ProStatusManager()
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
        try await waitUntil("the tabs are on screen") { Self.tabs(in: root) != nil }

        // A tap on the tab: UIKit selects it, then tells its delegate, which is SwiftUI.
        let tabs = try XCTUnwrap(Self.tabs(in: root))
        tabs.selectedIndex = Self.settings
        let selected = try XCTUnwrap(tabs.selectedViewController)
        tabs.delegate?.tabBarController?(tabs, didSelect: selected)
        try await Task.sleep(for: .milliseconds(500))
        XCTAssertEqual(Self.tabs(in: root)?.selectedIndex, Self.settings)
        XCTAssertFalse(Self.presentsASheet(root))
        return root
    }

    /// What the keyboard's `intent=prepare` URL posts.
    private func raisePreparation(over root: UIViewController) async throws {
        NotificationCenter.default.post(name: .dictusKeyboardPreparationRequested, object: nil)
        try await waitUntil("the preparation screen replaces the tabs") { Self.tabs(in: root) == nil }
    }

    /// A failed preparation closes the screen at once, here and in the host app's window.
    private func endPreparation() {
        NotificationCenter.default.post(name: .dictusModelPreparationChanged, object: nil, userInfo: [
            "sender": "VoiceNoteLinkBehindOverlayTests", "id": Self.modelID, "state": "error"
        ])
    }

    /// SwiftUI draws the `TabView` with a `UITabBarController`.
    private static func tabs(in controller: UIViewController) -> UITabBarController? {
        controller as? UITabBarController ?? controller.children.lazy.compactMap(tabs).first
    }

    /// Whether a sheet in any window, the host app's included, is still being dismissed.
    private static func aSheetIsClosing() -> Bool {
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows).contains { window in
            guard let first = window.rootViewController?.presentedViewController else { return false }
            return sequence(first: first, next: \.presentedViewController).contains(where: \.isBeingDismissed)
        }
    }

    private static func presentsASheet(_ controller: UIViewController) -> Bool {
        controller.presentedViewController != nil || controller.children.contains(where: presentsASheet)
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
