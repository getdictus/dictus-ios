// DictusCore/Tests/DictusCoreTests/KeyboardFieldSwitchTests.swift
// A field change with the keyboard up goes back to the letters; nothing else changes (#1222).
import XCTest
@testable import DictusCore

final class KeyboardFieldSwitchTests: XCTestCase {

    private let fieldA = "8F1C0E52-0000-4000-8000-00000000000A"
    private let fieldB = "8F1C0E52-0000-4000-8000-00000000000B"

    // MARK: - A field change goes back to the letters

    /// KbProbe's case: 123 in the first field, then the second field, then back, keyboard up.
    func testAnotherFieldAndBackAreBothFieldChanges() {
        var tracker = KeyboardFieldSwitch()
        tracker.appeared(in: fieldA)
        XCTAssertFalse(tracker.hostChanged(document: fieldA), "typing in the same field")
        XCTAssertTrue(tracker.hostChanged(document: fieldB), "another field")
        XCTAssertFalse(tracker.hostChanged(document: fieldB), "typing in it")
        XCTAssertTrue(tracker.hostChanged(document: fieldA), "back to the first field")
        XCTAssertFalse(KeyboardPageEvent.fieldSwitched.keepsPage(lettersOnFieldSwitch: true))
    }

    /// A host that has no session yet answers nil: never a change, and the first document known
    /// after it is the baseline (Hex's lazy adoption).
    func testAnUnknownDocumentIsNeverAFieldChange() {
        var tracker = KeyboardFieldSwitch()
        tracker.appeared(in: nil)
        XCTAssertFalse(tracker.hostChanged(document: nil))
        XCTAssertFalse(tracker.hostChanged(document: fieldA), "adopted, not a change")
        XCTAssertEqual(tracker.document, fieldA)
        XCTAssertFalse(tracker.hostChanged(document: nil), "a nil reading forgets nothing")
        XCTAssertEqual(tracker.document, fieldA)
        XCTAssertTrue(tracker.hostChanged(document: fieldB))
    }

    // MARK: - Rotation, fold and unfold keep the page (#1160, #1200)

    func testRotationFoldAndUnfoldKeepThePageWithTheSwitchOn() {
        XCTAssertTrue(KeyboardPageEvent.rebuild(.transition).keepsPage(lettersOnFieldSwitch: true))
    }

    /// The re-presentation after a turn (the measured timings of #1213) is a `.transition`, and
    /// the controller takes the same field again as its baseline: no field change follows.
    func testTheRepresentationAfterATurnIsNoFieldChange() {
        var tracker = KeyboardFieldSwitch()
        tracker.appeared(in: fieldA)
        let rebuild = KeyboardRepresentation.rebuild(sinceTransition: 0.64, sinceDisappearance: 0.005)
        XCTAssertTrue(KeyboardPageEvent.rebuild(rebuild).keepsPage(lettersOnFieldSwitch: true))
        tracker.appeared(in: fieldA)
        XCTAssertFalse(tracker.hostChanged(document: fieldA))
    }

    // MARK: - A keyboard shown again opens on the letters (#889)

    func testAnAppearanceStillOpensOnTheLetters() {
        for on in [true, false] {
            XCTAssertFalse(KeyboardPageEvent.rebuild(.appearance).keepsPage(lettersOnFieldSwitch: on))
        }
    }

    /// Hidden in one field, shown in another: the appearance resets the page, and the new field
    /// is the baseline, so the text changes after it are no field change.
    func testAnAppearanceInAnotherFieldTakesItAsTheBaseline() {
        var tracker = KeyboardFieldSwitch()
        tracker.appeared(in: fieldA)
        tracker.appeared(in: fieldB)
        XCTAssertFalse(tracker.hostChanged(document: fieldB))
    }

    // MARK: - Switch off: develop's behaviour

    func testSwitchOffAFieldChangeKeepsThePage() {
        XCTAssertTrue(KeyboardPageEvent.fieldSwitched.keepsPage(lettersOnFieldSwitch: false))
    }

    /// The switch changes the answer for a field change and for nothing else.
    func testTheSwitchChangesNoRebuild() {
        for rebuild in KeyboardRebuild.allCases {
            XCTAssertEqual(
                KeyboardPageEvent.rebuild(rebuild).keepsPage(lettersOnFieldSwitch: true),
                KeyboardPageEvent.rebuild(rebuild).keepsPage(lettersOnFieldSwitch: false), "\(rebuild)")
            XCTAssertEqual(KeyboardPageEvent.rebuild(rebuild).keepsPage(lettersOnFieldSwitch: false), rebuild.keepsPage)
        }
    }

    func testTheSwitchIsOffByDefaultOnEveryBuild() throws {
        let suite = "dictus.tests.lettersOnFieldSwitch"
        let store = try XCTUnwrap(UserDefaults(suiteName: suite))
        store.removePersistentDomain(forName: suite)
        defer { store.removePersistentDomain(forName: suite) }
        for channel in [BuildChannel.testBuild, .appStore] {
            for configuration in [BuildConfiguration.debug, .release] {
                let settings = KeyboardFeatureSettings(store: store, channel: channel, configuration: configuration)
                XCTAssertFalse(settings.isLettersOnFieldSwitchEffective, "\(channel) \(configuration)")
            }
        }
        KeyboardFeatureSettings(store: store).lettersOnFieldSwitch = true
        for channel in [BuildChannel.testBuild, .appStore] {
            for configuration in [BuildConfiguration.debug, .release] {
                let settings = KeyboardFeatureSettings(store: store, channel: channel, configuration: configuration)
                XCTAssertTrue(settings.isLettersOnFieldSwitchEffective, "\(channel) \(configuration)")
            }
        }
        XCTAssertEqual(SharedKeys.keyboardLettersOnFieldSwitch, "dictus.keyboard.lettersOnFieldSwitch")
    }
}
