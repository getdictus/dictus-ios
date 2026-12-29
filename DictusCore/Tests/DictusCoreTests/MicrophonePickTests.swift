import XCTest
@testable import DictusCore

/// #1327: Bluetooth headphones are an explicit choice, confirmed before anything is stored.
final class MicrophonePickTests: XCTestCase {

    func testPickingBluetoothStoresNothingBeforeTheAnswer() {
        for current in [AudioInputPreference.automatic, .iPhone] {
            var pick = MicrophonePick()
            XCTAssertNil(pick.pick(.bluetooth, current: current))
            XCTAssertTrue(pick.isAsking)
        }
    }

    func testContinueKeepsBluetooth() {
        var pick = MicrophonePick()
        _ = pick.pick(.bluetooth, current: .automatic)
        XCTAssertEqual(pick.answer(.keepBluetooth), .bluetooth)
        XCTAssertFalse(pick.isAsking)
    }

    func testStayOnAutomaticSetsAutomaticEvenFromIPhone() {
        var pick = MicrophonePick()
        _ = pick.pick(.bluetooth, current: .iPhone)
        XCTAssertEqual(pick.answer(.stayOnAutomatic), .automatic)
        XCTAssertFalse(pick.isAsking)
    }

    func testOtherChoicesAreStoredAtOnce() {
        for choice in [AudioInputPreference.automatic, .iPhone] {
            var pick = MicrophonePick()
            XCTAssertEqual(pick.pick(choice, current: .bluetooth), choice)
            XCTAssertFalse(pick.isAsking)
        }
    }

    func testAUserAlreadyOnBluetoothIsNotAsked() {
        var pick = MicrophonePick()
        XCTAssertEqual(pick.pick(.bluetooth, current: .bluetooth), .bluetooth)
        XCTAssertFalse(pick.isAsking)
    }
}
