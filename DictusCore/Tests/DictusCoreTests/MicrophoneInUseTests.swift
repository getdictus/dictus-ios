import XCTest
@testable import DictusCore

/// #1327: the caption names the microphone that records, not the setting.
final class MicrophoneInUseTests: XCTestCase {

    func testNames() {
        func name(_ type: String, _ port: String) -> String {
            MicrophoneInUse.name(portType: type, portName: port, deviceModel: "iPhone")
        }
        XCTAssertEqual(name("MicrophoneBuiltIn", "iPhone Microphone"), "iPhone")
        XCTAssertEqual(name("CarAudio", "My car"), "CarPlay")
        XCTAssertEqual(name("BluetoothHFP", "AirPods Pro"), "AirPods Pro")
        XCTAssertEqual(name("MicrophoneWired", "Headset Microphone"), "Headset Microphone")
    }

    func testNoInputRemovesThePreviousName() throws {
        let suite = "MicrophoneInUseTests"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        MicrophoneInUse.publish("AirPods Pro", in: defaults)
        XCTAssertEqual(MicrophoneInUse.current(in: defaults), "AirPods Pro")
        MicrophoneInUse.publish(nil, in: defaults)
        XCTAssertNil(MicrophoneInUse.current(in: defaults))
    }

    /// The keyboard gives up on a dictation whose app iOS killed: the name goes with the
    /// heartbeat. Read from the source, because DictusKeyboard has no test bundle.
    func testTheKeyboardResetRemovesTheName() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()  // DictusCoreTests
            .deletingLastPathComponent()  // Tests
            .deletingLastPathComponent()  // DictusCore
            .deletingLastPathComponent()  // repo root
        let source = try String(
            contentsOf: root.appendingPathComponent("DictusKeyboard/KeyboardState.swift"), encoding: .utf8)
        let start = try XCTUnwrap(source.range(of: "\n    func forceResetToIdle() {\n"))
        let end = try XCTUnwrap(source.range(of: "\n    }\n", range: start.upperBound..<source.endIndex))
        let statements = source[start.upperBound..<end.lowerBound]
            .split(separator: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
        let clear = try XCTUnwrap(statements.firstIndex(of: "MicrophoneInUse.publish(nil, in: defaults)"))
        let sync = try XCTUnwrap(statements.firstIndex(of: "defaults.synchronize()"))
        XCTAssertLessThan(clear, sync)
    }
}
