// DictusCore/Tests/DictusCoreTests/KeyClickCallSiteTests.swift
// How the keyboard plays its key click, checked against the keyboard's source (#1140).
//
// WHY this suite reads source: the click must follow Settings › Sounds & Haptics ›
// Keyboard Feedback › Sound, which only `UIDevice.playInputClick()` does, and only while
// the controller's input view adopts `UIInputViewAudioFeedback`. Both live in
// DictusKeyboard, which has no test bundle, and a swap back to `AudioServicesPlaySystemSound`
// (what c02b4b5a did, for distinct delete and modifier sounds) keeps every behavioural test
// green while the switch stops working. Same pattern as `DictationTallyCallSiteTests`.
import XCTest
@testable import DictusCore

final class KeyClickCallSiteTests: XCTestCase {

    private static let keySoundPath = "DictusKeyboard/KeyboardMetrics.swift"
    private static let inputViewPath = "DictusKeyboard/InputView.swift"
    private static let controllerPath = "DictusKeyboard/KeyboardViewController.swift"

    // MARK: - The click

    /// A system sound played by the keyboard ignores the Keyboard Feedback › Sound switch.
    func testNoKeyboardSourcePlaysASystemSound() throws {
        var offenders: [String] = []
        for path in try keyboardSources() {
            let lines = try codeLines(at: path)
            if lines.contains(where: { $0.contains("AudioServicesPlaySystemSound") || $0.contains("AudioServicesPlayAlertSound") }) {
                offenders.append(path)
            }
        }
        XCTAssertEqual(offenders, [], "a key sound bypasses the iOS Keyboard Feedback › Sound setting")
    }

    /// `KeySound.play()` is the one entry, and it asks iOS for the input click.
    func testTheKeySoundEntryPlaysTheInputClick() throws {
        let source = try codeLines(at: Self.keySoundPath).joined(separator: "\n")
        let start = try XCTUnwrap(source.range(of: "enum KeySound {")?.lowerBound,
                                  "KeyboardMetrics.swift no longer declares KeySound")
        let end = try XCTUnwrap(source.range(of: "\n}\n", range: start..<source.endIndex)?.upperBound)
        XCTAssertTrue(source[start..<end].contains("UIDevice.current.playInputClick()"))
    }

    /// Only `KeySound.play()` calls `playInputClick()`; everything else goes through it.
    func testOnlyTheKeySoundEntryCallsPlayInputClick() throws {
        var callers: [String] = []
        for path in try keyboardSources() where try codeLines(at: path).contains(where: { $0.contains("playInputClick()") }) {
            callers.append(path)
        }
        XCTAssertEqual(callers, [Self.keySoundPath])
    }

    // MARK: - What makes the click audible

    /// `playInputClick()` plays nothing unless the visible input view adopts
    /// `UIInputViewAudioFeedback` and enables clicks (UIKit's documentation of both).
    func testTheInputViewEnablesInputClicks() throws {
        let source = try codeLines(at: Self.inputViewPath).joined(separator: "\n")
        XCTAssertTrue(source.contains("class KeyboardInputView: UIInputView, UIInputViewAudioFeedback"))
        XCTAssertTrue(source.contains("var enableInputClicksWhenVisible: Bool { true }"))
    }

    /// …and only when that view is the controller's own `inputView`: a subview adopting it
    /// plays nothing.
    func testTheControllerInstallsTheInputView() throws {
        let lines = try codeLines(at: Self.controllerPath)
        XCTAssertTrue(lines.contains { $0.contains("= KeyboardInputView(") })
        XCTAssertTrue(lines.contains { $0.contains("self.inputView = kbInputView") })
    }

    // MARK: - Reading the repo

    private func keyboardSources() throws -> [String] {
        let root = repoRoot()
        let directory = root.appendingPathComponent("DictusKeyboard")
        let files = try XCTUnwrap(FileManager.default.enumerator(at: directory, includingPropertiesForKeys: nil))
        var paths: [String] = []
        for case let url as URL in files where url.pathExtension == "swift" {
            paths.append(String(url.standardizedFileURL.path.dropFirst(root.standardizedFileURL.path.count + 1)))
        }
        XCTAssertFalse(paths.isEmpty, "no keyboard source found")
        return paths.sorted()
    }

    /// The file's lines, with comment lines removed: the comments at these call sites
    /// name the very APIs being checked.
    private func codeLines(at path: String) throws -> [String] {
        let url = repoRoot().appendingPathComponent(path)
        guard let text = try? String(contentsOf: url, encoding: .utf8) else {
            XCTFail("Source not found at \(url.path)")
            throw CocoaError(.fileNoSuchFile)
        }
        return text.split(separator: "\n", omittingEmptySubsequences: false)
            .map(String.init)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
    }

    private func repoRoot() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()  // DictusCoreTests
            .deletingLastPathComponent()  // Tests
            .deletingLastPathComponent()  // DictusCore
            .deletingLastPathComponent()  // repo root
    }
}
