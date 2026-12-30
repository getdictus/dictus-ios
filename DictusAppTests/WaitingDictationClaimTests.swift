// DictusAppTests/WaitingDictationClaimTests.swift
// A dictation that waited for a keyboard is taken once the field is known, not before (#1458).
import UIKit
import XCTest
@testable import DictusCore
@testable import DictusApp

/// WHY this target compiles the keyboard's own `KeyboardState`: see `ExpiredMicRequestTests`.
/// Everything from the App Group to `insertText` is the real code; the document and the
/// controller are doubles, and the window is a real one.
///
/// Not covered: `KeyboardViewController` is not compiled here, so nothing in this file proves
/// *when* it calls `claimWaitingDictation`. Only the simulator does.
@MainActor
final class WaitingDictationClaimTests: XCTestCase {

    private let defaults = AppGroup.defaults
    private let keyboard = WaitingDictationClaimTests.quietKeyboard
    private let raw = "Le train part à huit heures."
    private let policy = TranscriptionLanguagePolicy.snapshot()
    private var savedDefaults: [String: Any] = [:]
    private var window: UIWindow?

    /// The process-wide keyboard, without its Darwin observers (`ExpiredMicRequestTests`).
    private static let quietKeyboard: KeyboardState = {
        let keyboard = KeyboardState.shared
        DarwinNotificationCenter.removeObserver(for: DarwinNotificationName.statusChanged)
        DarwinNotificationCenter.removeObserver(for: DarwinNotificationName.transcriptionReady)
        DarwinNotificationCenter.removeObserver(for: DarwinNotificationName.waveformUpdate)
        return keyboard
    }()

    private static let touchedKeys = [
        SharedKeys.dictationStatus, SharedKeys.coldStartActive, SharedKeys.polishEnabled,
        SharedKeys.keyboardPasteTranscription, SharedKeys.pendingDictation,
        SharedKeys.recoveredTranscription, SharedKeys.recoveredTranscriptionStoredAt,
        SharedKeys.lastTranscription, SharedKeys.lastTranscriptionTimestamp, SharedKeys.handoffToken,
        SharedKeys.lastTranscriptionPolicy, SharedKeys.lastTranscriptionEngineRaw,
        SharedKeys.lastTranscriptionDuration, SharedKeys.lastTranscriptionSmartMode,
        SharedKeys.lastTranscriptionSmartModeSkipped, SharedKeys.lastPolishedTranscription,
        SharedKeys.lastPolishedWasInserted, SharedKeys.lastPolishedHandoffToken
    ]

    override func setUp() async throws {
        for key in Self.touchedKeys { savedDefaults[key] = defaults.object(forKey: key) }
        for key in Self.touchedKeys { defaults.removeObject(forKey: key) }
        defaults.set(false, forKey: SharedKeys.polishEnabled)
        keyboard.forceResetToIdle()
        startNewKeyboardProcess()
        window = UIWindow(frame: CGRect(x: 0, y: 0, width: 402, height: 268))
    }

    override func tearDown() async throws {
        await settle()
        startNewKeyboardProcess()
        window = nil
        keyboard.registerControllerDisappearance(controllerID: "opened")
        keyboard.forceResetToIdle()
        for key in Self.touchedKeys { defaults.set(savedDefaults[key], forKey: key) }
        keyboard.refreshRecoveredTranscription()
    }

    // MARK: - The order

    /// SwiftUI's `onAppear`: the process is up and no controller is wired. Then `viewWillAppear`
    /// wires it, and it may still be in no window. The text has to wait through both.
    func testTheTextWaitsForTheControllerThenForTheWindow() async {
        leaveADictationWaiting()

        keyboard.claimWaitingDictation()
        XCTAssertTrue(isWaiting, "taken with no controller, so with no field recorded")

        let controller = wire(FakeInputViewController())
        keyboard.claimWaitingDictation()
        XCTAssertTrue(isWaiting, "taken by a keyboard in no window, which may not type")

        attach(controller)
        keyboard.claimWaitingDictation()
        XCTAssertFalse(isWaiting)
        XCTAssertEqual(PendingDictationChannel.current?.documentIdentifier,
                       controller.proxy.documentIdentifier.uuidString)
        await settle()
        XCTAssertEqual(controller.proxy.inserted, [typed])
        XCTAssertNil(RecoveredTranscriptionChannel.current(), "nothing was refused")
    }

    /// `transcriptionReady` can land between the keyboard's creation and its appearance.
    func testASignalBeforeTheFirstControllerLeavesTheTextForTheAppearance() async {
        leaveADictationWaiting()

        keyboard.receiveTranscriptionReady()
        XCTAssertTrue(isWaiting, "taken with no controller, so with no field recorded")

        let controller = open()
        await settle()
        XCTAssertEqual(controller.proxy.inserted, [typed])
        XCTAssertNil(RecoveredTranscriptionChannel.current(), "nothing was refused")
    }

    func testASignalBetweenTheWiringAndTheWindowLeavesTheTextForTheAppearance() async {
        leaveADictationWaiting()
        let controller = wire(FakeInputViewController())

        keyboard.receiveTranscriptionReady()
        XCTAssertTrue(isWaiting, "taken by a keyboard in no window, which may not type")

        attach(controller)
        keyboard.claimWaitingDictation()
        await settle()
        XCTAssertEqual(controller.proxy.inserted, [typed])
    }

    // MARK: - Old texts (#881)

    func testAnOldTextIsTypedOnceWithThePasteSettingOff() async {
        defaults.set(false, forKey: SharedKeys.keyboardPasteTranscription)
        leaveADictationWaiting(age: 60)
        keyboard.claimWaitingDictation()

        let controller = open()
        keyboard.claimWaitingDictation()
        await settle()

        XCTAssertEqual(controller.proxy.inserted, [typed])
        XCTAssertNil(RecoveredTranscriptionChannel.current())
    }

    func testAnOldTextIsOfferedAndNotTypedWithThePasteSettingOn() async {
        defaults.set(true, forKey: SharedKeys.keyboardPasteTranscription)
        leaveADictationWaiting(age: 60)

        let controller = open()
        await settle()

        XCTAssertEqual(controller.proxy.inserted, [])
        XCTAssertEqual(RecoveredTranscriptionChannel.current(), raw)
        XCTAssertEqual(keyboard.recoveredTranscriptionOffer, .paste)
    }

    // MARK: - The guard still refuses

    func testAnotherFieldGetsNothingAndTheTextIsKept() async {
        leaveADictationWaiting()
        let controller = open()

        controller.proxy.documentIdentifier = UUID()
        await settle()

        XCTAssertEqual(controller.proxy.inserted, [])
        XCTAssertEqual(RecoveredTranscriptionChannel.current(), raw)
    }

    func testAKeyboardGoneMeanwhileTypesNothingAndTheTextIsKept() async {
        leaveADictationWaiting()
        let controller = open()

        controller.view.removeFromSuperview()
        await settle()

        XCTAssertEqual(controller.proxy.inserted, [])
        XCTAssertEqual(RecoveredTranscriptionChannel.current(), raw)
    }

    /// A process whose keyboard has gone still refuses at once: the next keyboard may be in
    /// another app, and must not find this text waiting.
    func testASignalAfterTheKeyboardIsGoneIsStillRefusedAtOnce() async {
        let gone = open()
        gone.view.removeFromSuperview()
        keyboard.controller = nil
        leaveADictationWaiting()

        keyboard.receiveTranscriptionReady()
        await settle()
        XCTAssertFalse(isWaiting)
        XCTAssertEqual(RecoveredTranscriptionChannel.current(), raw)

        let next = open()
        await settle()
        XCTAssertEqual(gone.proxy.inserted + next.proxy.inserted, [])
    }

    // MARK: - Once

    /// An ordinary dictation in a keyboard that stayed open, with every other trigger around it.
    func testAnOpenKeyboardTypesOnceWhateverElseAsks() async throws {
        let controller = open()
        leaveADictationWaiting()

        keyboard.receiveTranscriptionReady()
        keyboard.claimWaitingDictation()
        keyboard.receiveTranscriptionReady()
        await settle()
        keyboard.claimWaitingDictation()
        // An empty hand-off is read again 100 ms later.
        try await Task.sleep(for: .milliseconds(200))
        await settle()

        XCTAssertEqual(controller.proxy.inserted, [typed])
    }

    /// iOS keeps a controller and shows it again: `viewDidAppear` repeats on the same instance.
    func testAControllerShownAgainTypesAWaitingTextOnce() async {
        let controller = open()
        controller.view.removeFromSuperview()
        leaveADictationWaiting()

        keyboard.claimWaitingDictation()
        XCTAssertTrue(isWaiting, "taken while off screen")
        for _ in 0..<2 {
            attach(controller)
            keyboard.claimWaitingDictation()
            await settle()
        }

        XCTAssertEqual(controller.proxy.inserted, [typed])
    }

    // MARK: - Helpers

    /// What the document receives: the text and the separator every dictation gets.
    private var typed: String { DictationTail.apply(raw, policy: policy) }

    private var isWaiting: Bool {
        UnclaimedHandoff.waitingRaw(in: defaults) == raw && PendingDictationChannel.current == nil
    }

    /// What DictusApp writes when it hands a dictation over, and no keyboard hears it.
    private func leaveADictationWaiting(age: TimeInterval = 0) {
        defaults.set(try? JSONEncoder().encode(policy), forKey: SharedKeys.lastTranscriptionPolicy)
        defaults.set(4.0, forKey: SharedKeys.lastTranscriptionDuration)
        defaults.set(UUID().uuidString, forKey: SharedKeys.handoffToken)
        defaults.set(Date().timeIntervalSince1970 - age, forKey: SharedKeys.lastTranscriptionTimestamp)
        defaults.set(raw, forKey: SharedKeys.lastTranscription)
        defaults.set(DictationStatus.ready.rawValue, forKey: SharedKeys.dictationStatus)
    }

    /// `KeyboardState` as a process that has shown no keyboard yet holds it.
    private func startNewKeyboardProcess() {
        keyboard.controller = nil
        KeyboardState.hasBeenOnScreen = false
    }

    /// What `viewWillAppear` does.
    private func wire(_ controller: FakeInputViewController) -> FakeInputViewController {
        keyboard.controller = controller
        keyboard.registerControllerAppearance(controllerID: "opened")
        return controller
    }

    private func attach(_ controller: FakeInputViewController) {
        window?.addSubview(controller.view)
    }

    /// A keyboard opens, up to its `viewDidAppear`.
    private func open() -> FakeInputViewController {
        let controller = wire(FakeInputViewController())
        attach(controller)
        keyboard.claimWaitingDictation()
        return controller
    }

    /// Lets the claimed dictation end. The limit only stops a hang.
    private func settle() async {
        let deadline = Date().addingTimeInterval(30)
        while KeyboardPolishCoordinator.shared.isPolishing, Date() < deadline {
            try? await Task.sleep(for: .milliseconds(10))
        }
        XCTAssertFalse(KeyboardPolishCoordinator.shared.isPolishing, "the dictation never ended")
    }
}

// MARK: - Doubles

/// The document, as a host app's field gives it to the keyboard.
private final class FakeDocumentProxy: NSObject, UITextDocumentProxy {
    var inserted: [String] = []
    var documentIdentifier = UUID()

    var documentContextBeforeInput: String? { inserted.joined() }
    var documentContextAfterInput: String? { nil }
    var selectedText: String? { nil }
    var documentInputMode: UITextInputMode? { nil }
    // The keyboard reads this one without expecting nil.
    var textContentType: UITextContentType! = UITextContentType(rawValue: "")
    var hasText: Bool { !inserted.isEmpty }

    func adjustTextPosition(byCharacterOffset offset: Int) {}
    func setMarkedText(_ markedText: String, selectedRange: NSRange) {}
    func unmarkText() {}
    func insertText(_ text: String) { inserted.append(text) }
    func deleteBackward() {}
}

private final class FakeInputViewController: UIInputViewController {
    let proxy = FakeDocumentProxy()
    override var textDocumentProxy: UITextDocumentProxy { proxy }
}
