// DictusCore/Tests/DictusCoreTests/KeyboardEdgeGlassTests.swift
// The glass buttons along the keyboard's edges draw no shadow (#1336): iOS 26's reaches about
// 35 pt, and the keyboard's own view cuts it in a straight line. Read from the source, because
// DictusKeyboard has no test bundle. The voice note reader has two such call sites, its header
// buttons and its round open button: a new flat button there changes the count below.
import XCTest

final class KeyboardEdgeGlassTests: XCTestCase {

    func testButtonsAlongTheKeyboardEdgesUseFlatGlass() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()  // DictusCoreTests
            .deletingLastPathComponent()  // Tests
            .deletingLastPathComponent()  // DictusCore
            .deletingLastPathComponent()  // repo root
        for name in ["ToolbarView", "RecordingOverlay", "VoiceNoteReaderView"] {
            let source = try String(
                contentsOf: root.appendingPathComponent("DictusKeyboard/Views/\(name).swift"), encoding: .utf8)
            XCTAssertTrue(source.contains(".dictusFlatGlass(in:"), "\(name) has no flat glass")
            XCTAssertFalse(source.contains(".dictusGlass("), "\(name) has glass with a shadow")
            XCTAssertFalse(source.contains(".glassEffect("), "\(name) calls glassEffect directly")
            if name == "VoiceNoteReaderView" {
                XCTAssertEqual(source.components(separatedBy: ".dictusFlatGlass(in:").count - 1, 2, "\(name): flat glass call sites")
            }
        }
    }
}
