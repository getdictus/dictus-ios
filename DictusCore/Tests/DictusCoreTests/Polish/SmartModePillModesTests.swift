// DictusCore/Tests/DictusCoreTests/Polish/SmartModePillModesTests.swift
// The armed and effective mode the mic pill states, and the announcement reading them fresh (#397).
import XCTest
@testable import DictusCore

final class SmartModePillModesTests: XCTestCase {

    private let list = SmartModeCatalogue.notes

    private func resolve(armed: SmartMode?,
                         _ dictation: SmartModeArmability,
                         paywallVisible: Bool = true) -> SmartModePillModes {
        SmartModePillModes.resolve(armed: armed, dictation: dictation, paywallVisible: paywallVisible)
    }

    // MARK: - The rule

    func testAnArmableModeIsBothNamedAndEffective() {
        XCTAssertEqual(resolve(armed: list, .armable), SmartModePillModes(armed: list, effective: list))
    }

    func testNothingArmedIsNormalEverywhere() {
        XCTAssertEqual(resolve(armed: nil, .armable), SmartModePillModes(armed: nil, effective: nil))
    }

    /// The review's case: the trial ended, Dictus Pro is on sale. The mode is still the
    /// user's setting and still named, but it is not what the next dictation runs — so
    /// the announcement says « inactif » instead of claiming it.
    func testAnExpiredTrialKeepsTheNameAndDropsTheEffectiveMode() {
        XCTAssertEqual(
            resolve(armed: list, .unavailable(.notSubscribed)),
            SmartModePillModes(armed: list, effective: nil)
        )
    }

    /// Nothing on sale and nothing paid: the surface is hidden (#460), so nothing is
    /// named and nothing is announced.
    func testAHiddenSurfaceNamesNothing() {
        XCTAssertEqual(
            resolve(armed: list, .unavailable(.notSubscribed), paywallVisible: false),
            SmartModePillModes(armed: nil, effective: nil)
        )
    }

    /// A device reason keeps the fan and the name; the mode does not run.
    func testADeviceReasonNamesTheModeWithoutRunningIt() {
        XCTAssertEqual(
            resolve(armed: list, .unavailable(.appleIntelligenceNotEnabled)),
            SmartModePillModes(armed: list, effective: nil)
        )
    }

    /// What a stale cache gets wrong: the same armed mode resolves to a different
    /// effective mode once the entitlement is gone, so a value resolved before the
    /// expiry must not be what the announcement reads after it.
    func testTheEffectiveModeDependsOnTheAvailabilityReadAtTheTap() {
        let beforeExpiry = resolve(armed: list, .armable)
        let atTheTap = resolve(armed: list, .unavailable(.notSubscribed))
        XCTAssertNotEqual(beforeExpiry.effective, atTheTap.effective)
        XCTAssertNil(atTheTap.effective)
    }

    // MARK: - The keyboard reads it fresh at dictation start

    private static let fanSource = "DictusKeyboard/KeyboardSmartModeFan.swift"

    /// The announcement resolves from fresh reads, never from the published cache that
    /// a mic tap does not refresh (#397 review).
    func testTheDictationStartAnnouncementReadsFreshModes() throws {
        let body = try functionBody("announceDictationStart")
        XCTAssertTrue(body.contains("SmartModePillModes.current"),
                      "announceDictationStart() must resolve the modes at the tap")
        XCTAssertFalse(body.contains("effectiveMode"),
                       "announceDictationStart() must not read the cached effectiveMode")
        XCTAssertFalse(body.contains("armedMode"),
                       "announceDictationStart() must not read the cached armedMode")
    }

    /// And the cache the surfaces read is filled through the same rule.
    func testTheCachedSurfacesUseTheSameRule() throws {
        let body = try functionBody("refresh")
        XCTAssertTrue(body.contains("SmartModePillModes.resolve("),
                      "refresh(status:) must fill armedMode and effectiveMode through SmartModePillModes")
    }

    // MARK: - Reading the repo

    private func functionBody(_ name: String, file: StaticString = #filePath, line: UInt = #line) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()  // Polish
            .deletingLastPathComponent()  // DictusCoreTests
            .deletingLastPathComponent()  // Tests
            .deletingLastPathComponent()  // DictusCore
            .deletingLastPathComponent()  // repo root
        let source = try String(contentsOf: root.appendingPathComponent(Self.fanSource), encoding: .utf8)
        guard let start = source.range(of: "func \(name)("),
              let open = source.range(of: "{", range: start.upperBound..<source.endIndex) else {
            XCTFail("func \(name) not found in \(Self.fanSource)", file: file, line: line)
            throw CocoaError(.fileReadCorruptFile)
        }
        // Braces balanced from the opening one. The function bodies read here hold no
        // brace inside a string literal.
        var depth = 0
        var index = open.lowerBound
        while index < source.endIndex {
            switch source[index] {
            case "{": depth += 1
            case "}":
                depth -= 1
                if depth == 0 { return String(source[open.lowerBound...index]) }
            default: break
            }
            index = source.index(after: index)
        }
        XCTFail("unbalanced body for func \(name)", file: file, line: line)
        throw CocoaError(.fileReadCorruptFile)
    }
}
