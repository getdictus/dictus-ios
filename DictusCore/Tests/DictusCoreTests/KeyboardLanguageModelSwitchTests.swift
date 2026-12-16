// DictusCore/Tests/DictusCoreTests/KeyboardLanguageModelSwitchTests.swift
// Where the keyboard looks for the language model's file (#996).
#if DEBUG
import XCTest
@testable import DictusCore

final class KeyboardLanguageModelSwitchTests: XCTestCase {

    private var container: URL!
    private let file = KeyboardLanguageModelSwitch.modelFile

    override func setUpWithError() throws {
        container = FileManager.default.temporaryDirectory
            .appendingPathComponent("KeyboardLanguageModelSwitchTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: container, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try FileManager.default.removeItem(at: container)
    }

    /// Writes a placeholder model file into `folder` of the test's container.
    private func place(in folder: String) throws -> URL {
        let directory = container.appendingPathComponent(folder)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent(file)
        try Data("gguf".utf8).write(to: url)
        return url
    }

    private func found() -> String {
        KeyboardLanguageModelSwitch.url(of: file, in: container).standardizedFileURL.path
    }

    func testTheRootFolderIsLookedAtFirst() {
        XCTAssertEqual(KeyboardLanguageModelSwitch.folders, ["keyboard-lm", "Library/keyboard-lm"])
    }

    func testAModelInTheRootFolderIsFound() throws {
        let url = try place(in: "keyboard-lm")
        XCTAssertEqual(found(), url.standardizedFileURL.path)
    }

    /// The iPhone's case: `devicectl` can only write under the App Group's `Library/`.
    func testAModelInLibraryIsFoundWhenTheRootFolderHasNone() throws {
        let url = try place(in: "Library/keyboard-lm")
        XCTAssertEqual(found(), url.standardizedFileURL.path)
    }

    func testTheRootFolderWinsWhenBothHoldTheModel() throws {
        let root = try place(in: "keyboard-lm")
        _ = try place(in: "Library/keyboard-lm")
        XCTAssertEqual(found(), root.standardizedFileURL.path)
    }

    /// No file anywhere: the root path, which the keyboard's log names as the file it
    /// could not open.
    func testWithNoModelTheRootPathIsGiven() {
        let expected = container.appendingPathComponent("keyboard-lm").appendingPathComponent(file)
        XCTAssertEqual(found(), expected.standardizedFileURL.path)
    }
}
#endif
