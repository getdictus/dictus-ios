// DictusCore/Tests/DictusCoreTests/IPadLayoutSwitchTests.swift
// The « Clavier iPad » Debug switch (#1178): its key, its default, and the rule that keeps it
// off on every iPhone and in every Release build.
import XCTest
@testable import DictusCore

final class IPadLayoutSwitchTests: XCTestCase {

    /// A suite of its own: the shared App Group suite is live state on a developer machine.
    private let suiteName = "dictus.tests.iPadLayoutSwitch"
    private var defaults = UserDefaults.standard
    /// How many times the rule asked for the store.
    private var storeReads = 0

    override func setUpWithError() throws {
        try super.setUpWithError()
        defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        storeReads = 0
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    private func device(_ identifier: String) -> DeviceCapabilities {
        DeviceCapabilities(physicalMemoryGB: 8, availableMemoryMB: 0,
                           deviceModelIdentifier: identifier, thermalState: .nominal)
    }

    /// The store, counted: the rule's `store` is an autoclosure, so this runs only on a read.
    private func countedStore() -> UserDefaults {
        storeReads += 1
        return defaults
    }

    private func effective(_ identifier: String, _ configuration: BuildConfiguration) -> Bool {
        KeyboardFeatureSettings.isIPadLayoutEffective(store: countedStore(), on: device(identifier), in: configuration)
    }

    private let iPads = ["iPad19,2", "iPad16,9", "iPad17,4", "iPad14,1", "iPad99,9"]
    /// Every iPhone family Dictus runs on, an unknown future one, and a host that reports its
    /// architecture instead of a model.
    private let notIPads = ["iPhone11,8", "iPhone12,8", "iPhone14,7", "iPhone16,2", "iPhone17,5",
                            "iPhone18,3", "iPhone99,9", "arm64", "x86_64", ""]

    // MARK: - Key and default

    /// Renaming the key would reset every Debug install's choice; it is also the key the
    /// launch argument and the proofs write.
    func testTheKeyIsTheAgreedString() {
        XCTAssertEqual(SharedKeys.keyboardIPadLayout, "dictus.keyboard.iPadLayout")
    }

    func testOffByDefaultAndReadsBackWhatWasWritten() {
        let settings = KeyboardFeatureSettings(store: defaults, configuration: .debug)
        XCTAssertFalse(KeyboardFeatureSettings.Defaults.iPadLayout)
        XCTAssertFalse(settings.iPadLayout)
        XCTAssertNil(defaults.object(forKey: SharedKeys.keyboardIPadLayout), "a read writes nothing")
        settings.iPadLayout = true
        XCTAssertTrue(settings.iPadLayout)
        XCTAssertEqual(defaults.object(forKey: SharedKeys.keyboardIPadLayout) as? Bool, true)
        settings.iPadLayout = false
        XCTAssertFalse(settings.iPadLayout)
    }

    // MARK: - iPhone: always false

    /// On every iPhone, in Debug and in Release, with the switch never written, off or on:
    /// false, and the store is never read.
    func testOnAnIPhoneTheSwitchIsAlwaysOff() {
        for stored in [nil, false, true] as [Bool?] {
            if let stored {
                defaults.set(stored, forKey: SharedKeys.keyboardIPadLayout)
            } else {
                defaults.removeObject(forKey: SharedKeys.keyboardIPadLayout)
            }
            for identifier in notIPads {
                for configuration in [BuildConfiguration.debug, .release] {
                    XCTAssertFalse(effective(identifier, configuration),
                                   "\(identifier) \(configuration) stored \(String(describing: stored))")
                    let settings = KeyboardFeatureSettings(store: defaults, configuration: configuration)
                    XCTAssertFalse(settings.isIPadLayoutEffective(on: device(identifier)), identifier)
                }
            }
        }
        XCTAssertEqual(storeReads, 0, "an iPhone never reads the switch")
    }

    // MARK: - iPad

    /// Release (TestFlight and App Store): false on an iPad too, switch on, store not read.
    func testInReleaseTheSwitchIsOffOnAnIPad() {
        defaults.set(true, forKey: SharedKeys.keyboardIPadLayout)
        for identifier in iPads {
            XCTAssertFalse(effective(identifier, .release), identifier)
            let settings = KeyboardFeatureSettings(store: defaults, configuration: .release)
            XCTAssertTrue(settings.iPadLayout, "the stored value is kept")
            XCTAssertFalse(settings.isIPadLayoutEffective(on: device(identifier)), identifier)
        }
        XCTAssertEqual(storeReads, 0, "Release never reads the switch")
    }

    /// Debug on an iPad: the switch as stored, off when never written.
    func testInDebugOnAnIPadTheSwitchActs() {
        for identifier in iPads {
            defaults.removeObject(forKey: SharedKeys.keyboardIPadLayout)
            XCTAssertFalse(effective(identifier, .debug), "\(identifier) untouched")
            defaults.set(false, forKey: SharedKeys.keyboardIPadLayout)
            XCTAssertFalse(effective(identifier, .debug), "\(identifier) off")
            defaults.set(true, forKey: SharedKeys.keyboardIPadLayout)
            XCTAssertTrue(effective(identifier, .debug), "\(identifier) on")
            let settings = KeyboardFeatureSettings(store: defaults, configuration: .debug)
            XCTAssertTrue(settings.isIPadLayoutEffective(on: device(identifier)), identifier)
        }
    }
}
