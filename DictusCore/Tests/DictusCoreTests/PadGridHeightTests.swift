// DictusCore/Tests/DictusCoreTests/PadGridHeightTests.swift
// The iPad keyboard's declared grid heights (#1310, K3): Apple's 4-row grid heights from
// PadKeyboardGeometry per screen size and orientation (including unknown iPads and compat
// hosts), and iPhone heights guaranteed untouched.
import CoreGraphics
import XCTest
@testable import DictusCore

final class PadGridHeightTests: XCTestCase {

    private let accuracy: CGFloat = 0.001

    // MARK: - Devices & screens

    private func device(_ identifier: String) -> DeviceCapabilities {
        DeviceCapabilities(
            physicalMemoryGB: 8,
            availableMemoryMB: 0,
            deviceModelIdentifier: identifier,
            thermalState: .nominal
        )
    }

    private let mini6 = CGSize(width: 744, height: 1133)
    private let miniA20 = CGSize(width: 756, height: 1158)
    private let air11 = CGSize(width: 820, height: 1180)
    private let pro11 = CGSize(width: 834, height: 1194)
    private let air13 = CGSize(width: 1024, height: 1366)
    private let pro13 = CGSize(width: 1032, height: 1376)

    private func turned(_ size: CGSize) -> CGSize {
        CGSize(width: size.height, height: size.width)
    }

    private var iPhoneIdentifiers: [String] {
        ["iPhone12,8", "iPhone14,5", "iPhone16,2", "iPhone17,1", "iPhone18,5", "iPhone19,4", "iPhone25,1"]
    }

    private var iPhoneScreens: [CGSize] {
        let upright = [
            CGSize(width: 375, height: 667), CGSize(width: 375, height: 812),
            CGSize(width: 390, height: 844), CGSize(width: 393, height: 852),
            CGSize(width: 402, height: 874), CGSize(width: 430, height: 932),
            CGSize(width: 440, height: 956), CGSize(width: 669, height: 951)
        ]
        return upright + upright.map(turned)
    }

    /// Every existing iPhone grid height from KeyboardHeightProvider (including Max overrides,
    /// Duo postures, and 5-row number row).
    private let iPhoneTodaysHeights: [CGFloat] = [170, 175, 196, 199, 216, 224, 229, 270, 272, 280]

    // MARK: - iPhone unchanged

    /// Every iPhone (including Duo and future models) resolves to nil on any screen and keeps
    /// its existing height byte for byte.
    func testIPhoneHeightsAreUnchanged() {
        let allScreens = iPhoneScreens + [miniA20, air11, pro13]
        for identifier in iPhoneIdentifiers {
            let cap = device(identifier)
            for screen in allScreens {
                for isLandscape in [false, true] {
                    let resolved = PadGridHeight.resolve(
                        device: cap,
                        screen: screen,
                        isLandscape: isLandscape
                    )
                    XCTAssertNil(resolved, "\(identifier) \(screen) landscape=\(isLandscape)")
                }
            }
        }
        for today in iPhoneTodaysHeights {
            XCTAssertEqual(PadGridHeight.gridHeight(today: today, resolved: nil), today)
        }
    }

    /// Non-iPad paths must not even read the screen autoclosure.
    func testIPhoneDoesNotReadScreen() {
        var readScreen = false
        func read() -> CGSize {
            readScreen = true
            return pro13
        }
        for identifier in ["iPhone16,2", "iPhone19,4", "arm64", "Mac16,1"] {
            let resolved = PadGridHeight.resolve(
                device: device(identifier),
                screen: read(),
                isLandscape: false
            )
            XCTAssertNil(resolved, identifier)
            XCTAssertFalse(readScreen, "\(identifier) must not read screen")
        }
    }

    // MARK: - K3 iPad declared heights (4 rows)

    private struct SizeCase {
        let label: String
        let identifier: String
        let screen: CGSize
        let size: PadKeyboardSize
        let portraitGrid: CGFloat
        let landscapeGrid: CGFloat
    }

    private struct HostParityCase {
        let identifier: String
        let screen: CGSize
        let isLandscape: Bool
        let oldNative: CGFloat
        let oldCompat: CGFloat
        let expectedK3: CGFloat
    }

    /// Pin K3 four-row grid and declared heights (grid + 52 pt bar) for mini, 11", and 13"
    /// in portrait and landscape, regardless of whether the screen rect is reported upright
    /// or rotated.
    func testIPadFourRowHeightsPerSizeAndOrientation() throws {
        let cases: [SizeCase] = [
            // Known and unknown (DeviceKit 5.10.0) iPad minis
            SizeCase(label: "mini 6", identifier: "iPad14,1", screen: mini6, size: .mini, portraitGrid: 286, landscapeGrid: 373.5),
            SizeCase(label: "mini A20 Pro (unknown DeviceKit)", identifier: "iPad19,2", screen: miniA20, size: .mini, portraitGrid: 286, landscapeGrid: 373.5),
            SizeCase(label: "future unknown mini", identifier: "iPad99,1", screen: miniA20, size: .mini, portraitGrid: 286, landscapeGrid: 373.5),
            // 11-inch class
            SizeCase(label: "Air 11 M4", identifier: "iPad16,9", screen: air11, size: .elevenInch, portraitGrid: 284, landscapeGrid: 368.2),
            SizeCase(label: "Pro 11", identifier: "iPad16,3", screen: pro11, size: .elevenInch, portraitGrid: 284, landscapeGrid: 368.2),
            // 13-inch class (4 rows in K3; 5 rows arrives in K4b)
            SizeCase(label: "Air 13", identifier: "iPad14,10", screen: air13, size: .thirteenInch, portraitGrid: 284, landscapeGrid: 360),
            SizeCase(label: "Pro 13 M5", identifier: "iPad17,4", screen: pro13, size: .thirteenInch, portraitGrid: 284, landscapeGrid: 360)
        ]

        for entry in cases {
            let cap = device(entry.identifier)
            for reportedScreen in [entry.screen, turned(entry.screen)] {
                let portrait = try XCTUnwrap(
                    PadGridHeight.resolve(device: cap, screen: reportedScreen, isLandscape: false),
                    "\(entry.label) portrait"
                )
                XCTAssertEqual(portrait.size, entry.size, entry.label)
                XCTAssertEqual(portrait.orientation, .portrait, entry.label)
                XCTAssertEqual(portrait.rowCount, 4, entry.label)
                XCTAssertEqual(portrait.gridHeight, entry.portraitGrid, accuracy: accuracy, "\(entry.label) portrait grid")
                XCTAssertEqual(portrait.declaredHeight, entry.portraitGrid + 52, accuracy: accuracy, "\(entry.label) portrait total")

                let landscape = try XCTUnwrap(
                    PadGridHeight.resolve(device: cap, screen: reportedScreen, isLandscape: true),
                    "\(entry.label) landscape"
                )
                XCTAssertEqual(landscape.size, entry.size, entry.label)
                XCTAssertEqual(landscape.orientation, .landscape, entry.label)
                XCTAssertEqual(landscape.rowCount, 4, entry.label)
                XCTAssertEqual(landscape.gridHeight, entry.landscapeGrid, accuracy: accuracy, "\(entry.label) landscape grid")
                XCTAssertEqual(landscape.declaredHeight, entry.landscapeGrid + 52, accuracy: accuracy, "\(entry.label) landscape total")
            }
        }
    }

    /// Unknown iPad mini (A20 Pro, `iPad19,2`) is classified from its 756 pt short side as
    /// `.mini`, NOT as 13" (DeviceKit's unknown-diagonal fallback).
    func testUnknownIPadMiniDoesNotFallBackToThirteenInch() throws {
        let mini = device("iPad19,2")
        let portrait = try XCTUnwrap(PadGridHeight.resolve(device: mini, screen: miniA20, isLandscape: false))
        let landscape = try XCTUnwrap(PadGridHeight.resolve(device: mini, screen: turned(miniA20), isLandscape: true))

        XCTAssertEqual(portrait.size, .mini)
        XCTAssertEqual(landscape.size, .mini)
        XCTAssertEqual(portrait.gridHeight, 286, accuracy: accuracy)
        XCTAssertEqual(landscape.gridHeight, 373.5, accuracy: accuracy)
        // Old broken fallback gave 384 portrait / 308 landscape.
        XCTAssertNotEqual(portrait.gridHeight, 384)
        XCTAssertNotEqual(landscape.gridHeight, 308)
    }

    /// Native and compatibility hosts receive the exact same grid height on every iPad: the
    /// resolved height overrides both native giellakbd heights (384/476, 314/398) and compat
    /// heights (328/272, 258/202).
    func testCompatAndNativeHostsGetTheSameHeight() throws {
        let cases: [HostParityCase] = [
            HostParityCase(identifier: "iPad19,2", screen: miniA20, isLandscape: false, oldNative: 384, oldCompat: 328, expectedK3: 286),
            HostParityCase(identifier: "iPad19,2", screen: miniA20, isLandscape: true, oldNative: 308, oldCompat: 272, expectedK3: 373.5),
            HostParityCase(identifier: "iPad16,9", screen: air11, isLandscape: false, oldNative: 314, oldCompat: 258, expectedK3: 284),
            HostParityCase(identifier: "iPad16,9", screen: air11, isLandscape: true, oldNative: 398, oldCompat: 202, expectedK3: 368.2),
            HostParityCase(identifier: "iPad17,4", screen: pro13, isLandscape: false, oldNative: 384, oldCompat: 328, expectedK3: 284),
            HostParityCase(identifier: "iPad17,4", screen: pro13, isLandscape: true, oldNative: 476, oldCompat: 272, expectedK3: 360)
        ]
        for entry in cases {
            let resolved = try XCTUnwrap(
                PadGridHeight.resolve(device: device(entry.identifier), screen: entry.screen, isLandscape: entry.isLandscape)
            )
            let nativeGrid = PadGridHeight.gridHeight(today: entry.oldNative, resolved: resolved)
            let compatGrid = PadGridHeight.gridHeight(today: entry.oldCompat, resolved: resolved)
            XCTAssertEqual(nativeGrid, compatGrid, accuracy: accuracy, "\(entry.identifier) landscape=\(entry.isLandscape)")
            XCTAssertEqual(nativeGrid, entry.expectedK3, accuracy: accuracy, "\(entry.identifier) landscape=\(entry.isLandscape)")
        }
    }

    /// Rotating from portrait to landscape and back updates the height on every iPad size
    /// (hot rotation, #1160: landscape never keeps the portrait height).
    func testHotRotationChangesHeightBetweenPortraitAndLandscape() throws {
        for (id, screen) in [("iPad19,2", miniA20), ("iPad16,9", air11), ("iPad17,4", pro13)] {
            let cap = device(id)
            let portrait = try XCTUnwrap(PadGridHeight.resolve(device: cap, screen: screen, isLandscape: false))
            let landscape = try XCTUnwrap(PadGridHeight.resolve(device: cap, screen: turned(screen), isLandscape: true))
            XCTAssertNotEqual(portrait.gridHeight, landscape.gridHeight, "\(id)")
            XCTAssertLessThan(portrait.gridHeight, landscape.gridHeight, "\(id): Apple's landscape keys are taller")
            // Back to portrait
            let backToPortrait = try XCTUnwrap(PadGridHeight.resolve(device: cap, screen: screen, isLandscape: false))
            XCTAssertEqual(backToPortrait.gridHeight, portrait.gridHeight, accuracy: accuracy, "\(id)")
        }
    }

    /// Explicit 5-row request (future K4b on 13") uses `PadKeyboardGeometry.gridHeight(rows: 5)`.
    func testExplicitFiveRowCountOnThirteenInch() throws {
        let pro = device("iPad17,4")
        let portrait = try XCTUnwrap(PadGridHeight.resolve(device: pro, screen: pro13, isLandscape: false, rowCount: 5))
        let landscape = try XCTUnwrap(PadGridHeight.resolve(device: pro, screen: turned(pro13), isLandscape: true, rowCount: 5))
        XCTAssertEqual(portrait.gridHeight, 349, accuracy: accuracy)
        XCTAssertEqual(landscape.gridHeight, 444, accuracy: accuracy)
    }

    /// Invalid or zero screen dimensions return nil so the caller keeps a safe fallback.
    func testZeroOrNegativeScreenReturnsNil() {
        let pad = device("iPad17,4")
        XCTAssertNil(PadGridHeight.resolve(device: pad, screen: .zero, isLandscape: false))
        XCTAssertNil(PadGridHeight.resolve(device: pad, screen: CGSize(width: 0, height: 1376), isLandscape: false))
        XCTAssertNil(PadGridHeight.resolve(device: pad, screen: CGSize(width: -100, height: 1376), isLandscape: true))
    }

    /// On 11" and 13" iPads, K3 shrinks the landscape keyboard dramatically vs giellakbd
    /// (525→495.2 pt on Air 11", 603→487 pt on Pro 13" host frame).
    func testK3ShrinksElevenAndThirteenInchAgainstGiellakbd() throws {
        let airLandscape = try XCTUnwrap(PadGridHeight.resolve(device: device("iPad16,9"), screen: turned(air11), isLandscape: true))
        let proLandscape = try XCTUnwrap(PadGridHeight.resolve(device: device("iPad17,4"), screen: turned(pro13), isLandscape: true))
        XCTAssertLessThan(airLandscape.gridHeight, 398)
        XCTAssertLessThan(proLandscape.gridHeight, 476)
        // Pro 13" landscape drops by 116 pt (from 476 grid / 603 frame to 360 grid / 487 frame).
        XCTAssertEqual(476 - proLandscape.gridHeight, 116, accuracy: accuracy)
    }
}
