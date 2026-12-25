// DictusAppTests/WordBoundaryStaleSuggestionsTests.swift
import DictusCore
import UIKit
import XCTest

/// Suggestions still being computed for a word when return or tab ends it (#1410).
///
/// The keys go through `DictusKeyboardBridge.didTriggerKey`, as a finger's do, with the real
/// bridge, `SuggestionState` and engine: they belong to the keyboard extension, which a unit
/// test cannot import, so this target compiles their sources. Only `KeyboardState` is
/// replaced, by the double at the end of this file.
///
/// Nothing here waits for a delay. The bar's results are published on the main queue, which
/// cannot run while a test does, and its serial queue is read by reflection, so that a test
/// chooses when a computation starts, ends and is published without any hook in the keyboard.
@MainActor
final class WordBoundaryStaleSuggestionsTests: XCTestCase {
    /// Where the computation for the word stands when the key arrives.
    private enum Held {
        /// Behind another block on the bar's queue: not started.
        case beforeItStarts
        /// Finished, its result waiting for the main queue.
        case beforeItIsPublished
    }

    /// Learned for the test, so that « bon » has a completion whatever the simulator's own
    /// dictionaries hold.
    private static let completion = "bonwordboundarytest"

    private var state: SuggestionState { .shared }
    private var controller: FakeInputViewController!
    private var bridge: DictusKeyboardBridge!
    private var queue: DispatchQueue!
    private var storedAutocorrect: Any?

    override func setUp() async throws {
        storedAutocorrect = AppGroup.defaults.object(forKey: SharedKeys.autocorrectEnabled)
        AppGroup.defaults.set(true, forKey: SharedKeys.autocorrectEnabled)
        UserDictionary.shared.learn(Self.completion)
        queue = try XCTUnwrap(
            Mirror(reflecting: state).children.first { $0.label == "suggestionQueue" }?.value as? DispatchQueue,
            "SuggestionState no longer has a `suggestionQueue` to hold"
        )
        resetBar()
        controller = FakeInputViewController()
        bridge = DictusKeyboardBridge()
        bridge.controller = controller
        bridge.suggestionState = state
    }

    override func tearDown() async throws {
        resetBar()
        UserDictionary.shared.forget(Self.completion)
        AppGroup.defaults.set(storedAutocorrect, forKey: SharedKeys.autocorrectEnabled)
        bridge = nil
        controller = nil
    }

    /// The control of the tests below: what they hold does reach the bar when no key ends the word.
    func testTheHeldResultReachesTheBarWhenNoKeyEndsTheWord() {
        for held in [Held.beforeItStarts, .beforeItIsPublished] {
            resetBar()
            press(nil, afterTyping: "bon", holding: held)
            XCTAssertEqual(state.suggestions.first, Self.completion, "\(held)")
            XCTAssertEqual(state.mode, .completions, "\(held)")
        }
    }

    func testReturnDropsTheSuggestionsOfTheWordItEnds() {
        assertBarStaysEmpty(after: .returnkey(name: ""), writing: "\n")
    }

    func testTabDropsTheSuggestionsOfTheWordItEnds() {
        assertBarStaysEmpty(after: .tab, writing: "\t")
    }

    func testSpaceDropsTheSuggestionsOfTheWordItEnds() {
        assertBarStaysEmpty(after: .spacebar(name: ""), writing: " ")
    }

    func testTheUndoChipShowsAfterReturnCorrectsTheWord() {
        assertUndoChip(after: .returnkey(name: ""), writing: "\n")
    }

    func testTheUndoChipShowsAfterTabCorrectsTheWord() {
        assertUndoChip(after: .tab, writing: "\t")
    }

    func testSuggestionsComeBackWithTheNextWord() {
        for key in [KeyType.returnkey(name: ""), .tab] {
            for held in [Held.beforeItStarts, .beforeItIsPublished] {
                controller.proxy.text = ""
                press(key, afterTyping: "bon", holding: held)
                type("b")
                drain()
                XCTAssertEqual(state.currentWord, "b", "\(key), \(held)")
                type("on")
                drain()
                XCTAssertEqual(state.suggestions.first, Self.completion, "\(key), \(held)")
            }
        }
    }

    // MARK: - Steps

    private func assertBarStaysEmpty(after key: KeyType, writing character: String, line: UInt = #line) {
        for held in [Held.beforeItStarts, .beforeItIsPublished] {
            controller.proxy.text = ""
            resetBar()
            press(key, afterTyping: "bon", holding: held)
            XCTAssertEqual(controller.proxy.text, "bon" + character, "the word is not kept", line: line)
            XCTAssertEqual(state.suggestions, [], "\(held)", line: line)
            XCTAssertEqual(state.mode, .idle, "\(held)", line: line)
            XCTAssertEqual(state.currentWord, "", "\(held)", line: line)
        }
    }

    /// « ca » is corrected by a rule of the language profile, which needs no dictionary file:
    /// the app that hosts this test has none.
    private func assertUndoChip(after key: KeyType, writing character: String, line: UInt = #line) {
        for held in [Held.beforeItStarts, .beforeItIsPublished] {
            controller.proxy.text = ""
            resetBar()
            press(key, afterTyping: "ca", holding: held)
            XCTAssertEqual(controller.proxy.text, "ça" + character, line: line)
            XCTAssertEqual(state.pendingUndo?.originalWord, "ca", "\(held)", line: line)
            XCTAssertEqual(state.suggestions.first, "ca", "\(held)", line: line)
            XCTAssertEqual(state.mode, .undoAvailable, "\(held)", line: line)
        }
    }

    /// Types `word`, holds the computation it asked for, presses `key`, then lets go.
    private func press(_ key: KeyType?, afterTyping word: String, holding held: Held) {
        let gate = DispatchSemaphore(value: 0)
        if held == .beforeItStarts { queue.async { gate.wait() } }
        type(word)
        if held == .beforeItIsPublished { queue.sync {} }
        XCTAssertEqual(state.suggestions, [], "a result came before the key: nothing is held")
        if let key { trigger(key) }
        gate.signal()
        drain()
    }

    private func type(_ word: String) {
        for letter in word { trigger(.input(key: String(letter), alternate: nil)) }
    }

    private func trigger(_ key: KeyType) {
        bridge.didTriggerKey(KeyDefinition(type: key, size: CGSize(width: 1, height: 1)))
    }

    /// Runs what the bar has asked for to its end: its queue, then the main queue its results
    /// go through. Twice, as next words may come back through the bar's queue.
    private func drain() {
        for _ in 0..<2 {
            queue.sync {}
            let turn = expectation(description: "main queue")
            DispatchQueue.main.async { turn.fulfill() }
            wait(for: [turn], timeout: 10)
        }
    }

    private func resetBar() {
        state.pendingUndo = nil
        state.hostPolicy = .allowed
        state.clearDroppingPending()
    }
}

// MARK: - Doubles

/// The document, as a host app's field gives it to the keyboard.
private final class FakeDocumentProxy: NSObject, UITextDocumentProxy {
    var text = ""

    var documentContextBeforeInput: String? { text }
    var documentContextAfterInput: String? { nil }
    var selectedText: String? { nil }
    var documentInputMode: UITextInputMode? { nil }
    let documentIdentifier = UUID()
    // The keyboard reads this one without expecting nil.
    var textContentType: UITextContentType! = UITextContentType(rawValue: "")
    var hasText: Bool { !text.isEmpty }

    func adjustTextPosition(byCharacterOffset offset: Int) {}
    func setMarkedText(_ markedText: String, selectedRange: NSRange) {}
    func unmarkText() {}
    func insertText(_ text: String) { self.text += text }
    func deleteBackward() { _ = text.popLast() }
}

private final class FakeInputViewController: UIInputViewController {
    let proxy = FakeDocumentProxy()
    override var textDocumentProxy: UITextDocumentProxy { proxy }
}

/// What `DictusKeyboardBridge` calls of the keyboard's `KeyboardState`: the end of a
/// dictation's undo offer and of its message. The real one brings the dictation, the panels
/// and the call observer with it, and none of them takes part here.
final class KeyboardState {
    static let shared = KeyboardState()
    func invalidateDictationUndo(reason: String) {}
    func clearStatusMessageOnUserAction(reason: String) {}
}
