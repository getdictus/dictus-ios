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

    // MARK: - Five seconds, whatever the setting (#881)

    func testAFourSecondOldTextIsTypedOnceWithThePasteSettingOff() async {
        defaults.set(false, forKey: SharedKeys.keyboardPasteTranscription)
        let controller = open()
        leaveADictationWaiting(age: 4)

        keyboard.claimWaitingDictation()
        keyboard.claimWaitingDictation()
        await settle()

        XCTAssertEqual(controller.proxy.inserted, [typed])
        XCTAssertNil(RecoveredTranscriptionChannel.current())
    }

    /// Six seconds old, with no date, and with a date to come: the age is over or unknown.
    func testAnOldOrUndatedTextIsKeptAndNotTypedWithThePasteSettingOff() async {
        defaults.set(false, forKey: SharedKeys.keyboardPasteTranscription)
        for age in [6, nil, -60] as [TimeInterval?] {
            leaveADictationWaiting(age: age)

            let controller = open()
            await settle()

            assertKeptForTheBanner(controller, "age=\(age.map { "\($0)" } ?? "none")")
        }
    }

    /// The keyboard goes, and the next one opens in another app, more than five seconds later.
    func testAnotherAppGetsNothingAfterFiveSecondsWithThePasteSettingOff() async {
        defaults.set(false, forKey: SharedKeys.keyboardPasteTranscription)
        let dictatedInto = open()
        dictatedInto.view.removeFromSuperview()
        leaveADictationWaiting(age: 6)

        let other = open()
        await settle()

        XCTAssertNotEqual(other.proxy.documentIdentifier, dictatedInto.proxy.documentIdentifier)
        XCTAssertEqual(dictatedInto.proxy.inserted, [])
        assertKeptForTheBanner(other, "another app")
    }

    /// A suspended keyboard receives `transcriptionReady` when it wakes up.
    func testALateSignalTypesNothingWithThePasteSettingOff() async {
        defaults.set(false, forKey: SharedKeys.keyboardPasteTranscription)
        let controller = open()
        leaveADictationWaiting(age: 6)

        keyboard.receiveTranscriptionReady()
        await settle()

        assertKeptForTheBanner(controller, "late signal")
    }

    /// DictusApp still runs and waits for the keyboard: Home shows the text without the banner.
    func testHomeShowsTheTextTheKeyboardDidNotTypeWithThePasteSettingOff() async {
        defaults.set(false, forKey: SharedKeys.keyboardPasteTranscription)
        let coordinator = DictationCoordinator.shared
        addTeardownBlock { @MainActor in
            coordinator.endPolishHandoff(abandonedAs: nil)
            coordinator.lastResult = nil
        }
        leaveADictationWaiting(age: 6)
        coordinator.beginPolishHandoff(session: coordinator.dictationGeneration, preview: raw)
        coordinator.polishHandoffToken = defaults.string(forKey: SharedKeys.handoffToken)
        coordinator.lastResult = nil

        let controller = open()
        await settle()
        // The keyboard's post reaches this observer on a later turn: called by hand.
        coordinator.polishHandoffFinished()

        XCTAssertEqual(controller.proxy.inserted, [])
        XCTAssertEqual(coordinator.lastResult, raw)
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

    /// DictusApp stops waiting before any keyboard came. The text is fresh, so only the
    /// withdrawal keeps the next keyboard from typing it.
    func testATextDictusAppStoppedWaitingForIsKeptAndNeverTypedWithThePasteSettingOff() async throws {
        defaults.set(false, forKey: SharedKeys.keyboardPasteTranscription)
        let coordinator = DictationCoordinator.shared
        addTeardownBlock { @MainActor in
            coordinator.endPolishHandoff(abandonedAs: nil)
            coordinator.lastResult = nil
        }
        leaveADictationWaiting()
        coordinator.beginPolishHandoff(session: coordinator.dictationGeneration, preview: raw)

        coordinator.polishHandoffTimedOut(armedFor: coordinator.dictationGeneration)

        XCTAssertNil(UnclaimedHandoff.waitingRaw(in: defaults), "a keyboard can still take it")
        XCTAssertEqual(RecoveredTranscriptionChannel.current(), raw)

        let controller = open()
        keyboard.receiveTranscriptionReady()
        // An empty hand-off is read again 100 ms later.
        try await Task.sleep(for: .milliseconds(200))
        await settle()
        assertKeptForTheBanner(controller, "withdrawn")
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

    /// Nothing typed, the banner drawn, and the text there for DictusApp when it is tapped.
    private func assertKeptForTheBanner(
        _ controller: FakeInputViewController, _ message: String, line: UInt = #line
    ) {
        XCTAssertEqual(controller.proxy.inserted, [], message, line: line)
        XCTAssertFalse(isWaiting, "\(message): it could still be typed later", line: line)
        XCTAssertEqual(keyboard.recoveredTranscriptionOffer, .openInApp, message, line: line)
        // What `MainTabView` does with the URL the banner opens.
        XCTAssertEqual(RecoveredTranscriptionChannel.take(), raw, message, line: line)
        keyboard.refreshRecoveredTranscription()
    }

    /// What the document receives: the text and the separator every dictation gets.
    private var typed: String { DictationTail.apply(raw, policy: policy) }

    private var isWaiting: Bool {
        UnclaimedHandoff.waitingRaw(in: defaults) == raw && PendingDictationChannel.current == nil
    }

    /// What DictusApp writes when it hands a dictation over, and no keyboard hears it.
    /// `nil` leaves no date.
    private func leaveADictationWaiting(age: TimeInterval? = 0) {
        defaults.set(try? JSONEncoder().encode(policy), forKey: SharedKeys.lastTranscriptionPolicy)
        defaults.set(4.0, forKey: SharedKeys.lastTranscriptionDuration)
        defaults.set(UUID().uuidString, forKey: SharedKeys.handoffToken)
        if let age {
            defaults.set(Date().timeIntervalSince1970 - age, forKey: SharedKeys.lastTranscriptionTimestamp)
        } else {
            defaults.removeObject(forKey: SharedKeys.lastTranscriptionTimestamp)
        }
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
