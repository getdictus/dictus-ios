import XCTest
@testable import DictusCore

final class AudioInputPreferenceTests: XCTestCase {
    private let builtIn = "MicrophoneBuiltIn"
    private let wired = "MicrophoneWired"
    private let usb = "USBAudio"
    private let car = "CarAudio"
    private let hfp = "BluetoothHFP"
    private let a2dp = "BluetoothA2DPOutput"

    private func route(
        inputs: [String] = ["MicrophoneBuiltIn"], outputs: [String] = ["Speaker"],
        available: [String] = ["MicrophoneBuiltIn"], preferred: String? = nil
    ) -> AudioRouteSnapshot {
        AudioRouteSnapshot(inputs: inputs, outputs: outputs, availableInputs: available, preferredInput: preferred)
    }

    // MARK: - Storage

    func testStoredChoiceRoundTripsAndFallsBackToAutomatic() throws {
        let suite = "AudioInputPreferenceTests"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        XCTAssertEqual(AudioInputPreference.current(in: defaults), .automatic)
        for preference in AudioInputPreference.allCases {
            defaults.set(preference.rawValue, forKey: SharedKeys.audioInputPreference)
            XCTAssertEqual(AudioInputPreference.current(in: defaults), preference)
        }
        defaults.set("removed", forKey: SharedKeys.audioInputPreference)
        XCTAssertEqual(AudioInputPreference.current(in: defaults), .automatic)
    }

    /// No migration (#1327): what is stored before the update is read as it was.
    func testAStoredBluetoothChoiceStaysWithoutAsking() throws {
        let suite = "AudioInputPreferenceMigrationTests"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        for (stored, read) in [("bluetooth", AudioInputPreference.bluetooth), ("iPhone", .iPhone), ("automatic", .automatic)] {
            defaults.set(stored, forKey: SharedKeys.audioInputPreference)
            XCTAssertEqual(AudioInputPreference.current(in: defaults), read)
            XCTAssertEqual(defaults.string(forKey: SharedKeys.audioInputPreference), stored)
        }
        XCTAssertFalse(MicrophonePick().isAsking)
    }

    /// The raw values are on users' devices.
    func testRawValuesAreFrozen() {
        XCTAssertEqual(AudioInputPreference.allCases.map(\.rawValue), ["automatic", "iPhone", "bluetooth"])
    }

    // MARK: - Requested port

    func testAutomaticAsksForNothingWhateverIsConnected() {
        for available in [[], [builtIn], [builtIn, wired], [builtIn, usb], [builtIn, car], [builtIn, hfp]] {
            XCTAssertNil(AudioInputPreference.automatic.requestedPort(among: available))
        }
    }

    func testIPhoneAsksForTheBuiltInMicrophoneEvenInCarPlay() {
        for available in [[builtIn], [car, builtIn], [wired, builtIn], [hfp, builtIn]] {
            XCTAssertEqual(AudioInputPreference.iPhone.requestedPort(among: available), builtIn)
        }
        XCTAssertNil(AudioInputPreference.iPhone.requestedPort(among: []))
    }

    func testBluetoothAsksForTheBluetoothMicrophoneOrNothing() {
        XCTAssertEqual(AudioInputPreference.bluetooth.requestedPort(among: [builtIn, hfp]), hfp)
        XCTAssertNil(AudioInputPreference.bluetooth.requestedPort(among: [builtIn, "BluetoothLE"]))
        XCTAssertNil(AudioInputPreference.bluetooth.requestedPort(among: [builtIn, wired, car]))
    }

    /// CarPlay is left to iOS, which already prefers it: a forced port would override the
    /// microphone picked in Control Center.
    func testAutomaticLeavesCarPlayToIOS() {
        XCTAssertNil(AudioInputPreference.automatic.requestedPort(among: [car, builtIn, hfp]))
        XCTAssertFalse(AudioInputPreference.automatic.needsSessionChange(
            route: route(inputs: [car], outputs: [car], available: [car, builtIn]), usesBluetoothInput: false))
    }

    // MARK: - Warm engine

    func testAutomaticNeverRestartsAnEngineOnItsOwnRoute() {
        XCTAssertFalse(AudioInputPreference.automatic.needsSessionChange(route: route(), usesBluetoothInput: false))
        XCTAssertFalse(AudioInputPreference.automatic.needsSessionChange(
            route: route(inputs: [car], outputs: [car], available: [builtIn, car]), usesBluetoothInput: false))
        XCTAssertFalse(AudioInputPreference.automatic.needsSessionChange(
            route: route(outputs: [a2dp]), usesBluetoothInput: false))
        // Not asked for by Dictus: another app's call can leave this route (#925).
        XCTAssertFalse(AudioInputPreference.automatic.needsSessionChange(
            route: route(inputs: [hfp], outputs: [hfp], available: [builtIn, hfp]), usesBluetoothInput: false))
    }

    func testAutomaticUndoesAPreviousChoiceOnlyWhenItMatters() {
        XCTAssertFalse(AudioInputPreference.automatic.needsSessionChange(
            route: route(preferred: builtIn), usesBluetoothInput: false))
        XCTAssertTrue(AudioInputPreference.automatic.needsSessionChange(
            route: route(available: [builtIn, wired], preferred: builtIn), usesBluetoothInput: false))
        XCTAssertTrue(AudioInputPreference.automatic.needsSessionChange(route: route(), usesBluetoothInput: true))
    }

    func testIPhoneRestartsOnlyOffTheBuiltInMicrophone() {
        XCTAssertFalse(AudioInputPreference.iPhone.needsSessionChange(route: route(), usesBluetoothInput: false))
        XCTAssertFalse(AudioInputPreference.iPhone.needsSessionChange(
            route: route(inputs: []), usesBluetoothInput: false))
        XCTAssertTrue(AudioInputPreference.iPhone.needsSessionChange(
            route: route(inputs: [car]), usesBluetoothInput: false))
    }

    func testWarmKeyboardProbesCallsOnlyCarEvenWhenStandbyShowsOnlyThePhone() {
        let standby = route(inputs: [builtIn], outputs: ["Speaker"], available: [builtIn])
        XCTAssertTrue(AudioInputPreference.bluetooth.needsSessionChange(route: standby, usesBluetoothInput: false))
        XCTAssertEqual(AudioInputPreference.bluetooth.requestedPort(among: [builtIn, hfp]), hfp)
        XCTAssertNil(AudioInputPreference.bluetooth.requestedPort(among: [builtIn]))
    }

    func testBluetoothDoesNotInferAMicrophoneFromTheOutput() {
        XCTAssertFalse(AudioInputPreference.bluetooth.needsSessionChange(
            route: route(outputs: ["BluetoothLE"]), usesBluetoothInput: true))
        XCTAssertTrue(AudioInputPreference.bluetooth.needsSessionChange(
            route: route(outputs: [a2dp]), usesBluetoothInput: false))
        XCTAssertFalse(AudioInputPreference.bluetooth.needsSessionChange(
            route: route(inputs: [hfp], outputs: [hfp], available: [builtIn, hfp], preferred: hfp),
            usesBluetoothInput: true))
    }
}
