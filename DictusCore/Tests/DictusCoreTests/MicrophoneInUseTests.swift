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
}
