// DictusCore/Tests/DictusCoreTests/KeyboardToolbarMetricsTests.swift
// The keyboard bar's sizes (#1181, K6a): the iPhone bar pinned to what it has always been, the
// iPad bar one size on every iPad and in both orientations, and the bar's 52 pt kept in both.
import CoreGraphics
import XCTest
@testable import DictusCore

final class KeyboardToolbarMetricsTests: XCTestCase {

    private let accuracy: CGFloat = 0.001

    private var poses: [(PadKeyboardSize, KeyPlaneOrientation)] {
        PadKeyboardSize.allCases.flatMap { size in KeyPlaneOrientation.allCases.map { (size, $0) } }
    }

    private func device(_ identifier: String) -> DeviceCapabilities {
        DeviceCapabilities(physicalMemoryGB: 8, availableMemoryMB: 0,
                           deviceModelIdentifier: identifier, thermalState: .nominal)
    }

    func testLandscapeIPhoneKeepsPhoneBarEvenAboveFloatingWidthLimit() {
        let bar = KeyboardToolbarMetrics.resolve(
            device: device("iPhone16,2"), screen: CGSize(width: 932, height: 430), keyboardWidth: 932
        )
        XCTAssertEqual(bar, .phone)
    }

    func testDockingRotatingFloatingAndRedockingOnIPad() {
        let pad = device("iPad17,4")
        let portrait = CGSize(width: 1032, height: 1376)
        let landscape = CGSize(width: 1376, height: 1032)
        func bar(_ screen: CGSize, width: CGFloat) -> KeyboardToolbarMetrics {
            .resolve(device: pad, screen: screen, keyboardWidth: width)
        }
        XCTAssertEqual(bar(portrait, width: 0), .phone)
        XCTAssertEqual(bar(portrait, width: 1032), .pad(.thirteenInch, .portrait))
        XCTAssertEqual(bar(landscape, width: 1376), .pad(.thirteenInch, .landscape))
        XCTAssertEqual(bar(landscape, width: 320), .phone)
        XCTAssertEqual(bar(landscape, width: 1376), .pad(.thirteenInch, .landscape))
    }

    // MARK: - The iPhone bar, unchanged

    func testPhoneBarIsTodaysBar() {
        let phone = KeyboardToolbarMetrics.phone
        XCTAssertEqual(phone.topPadding, 4)
        XCTAssertEqual(phone.sideMargin, 12)
        XCTAssertEqual(phone.controlHeight, 36)
        XCTAssertEqual(phone.menuGlyphSize, 17)
        XCTAssertEqual(phone.gearGlyphSize, 19)
        XCTAssertEqual(phone.proPillHeight, 28)
        XCTAssertEqual(phone.proTextSize, 14)
        XCTAssertEqual(phone.proPillPadding, 12)
        XCTAssertNil(phone.suggestionSlotWidth)
        XCTAssertEqual(KeyboardToolbarMetrics.barHeight, 52)
    }

    func testPhonePillIsTodaysPill() {
        let pill = MicPillMetrics.phone
        XCTAssertEqual(pill.width, 56)
        XCTAssertEqual(pill.height, 36)
        XCTAssertEqual(pill.glyphSize, 14)
        XCTAssertFalse(pill.ringsInside)
        // The badge's offset before #1181: (24, 13).
        XCTAssertEqual(pill.badgeOffset, CGSize(width: 24, height: 13))
        XCTAssertEqual(KeyboardToolbarMetrics.phone.pill, .phone)
    }

    // MARK: - The iPad bar

    /// Study, "Proposed sizes": ☰, mic and ✕ 72 × 46, gear 46, Pro pill 36, centre-slot pills
    /// and suggestions 46, halo inside. The same in every pose.
    func testPadSizesAreOneSizeOnEveryIPadAndOrientation() {
        for (size, orientation) in poses {
            let pad = KeyboardToolbarMetrics.pad(size, orientation)
            let label = "\(size) \(orientation)"
            XCTAssertEqual(pad.pill, .pad, label)
            XCTAssertEqual(pad.pill.width, 72, label)
            XCTAssertEqual(pad.pill.height, 46, label)
            XCTAssertEqual(pad.pill.glyphSize, 18, label)
            XCTAssertTrue(pad.pill.ringsInside, label)
            XCTAssertEqual(pad.controlHeight, 46, label)
            XCTAssertEqual(pad.menuGlyphSize, 22, label)
            XCTAssertEqual(pad.gearGlyphSize, 24, label)
            XCTAssertEqual(pad.proPillHeight, 36, label)
            XCTAssertEqual(pad.proTextSize, 17, label)
        }
    }

    /// The bar keeps its 52 pt (#166): the 46 pt controls sit with 3 pt above and 3 under,
    /// and the iPhone's 36 pt controls with 6 under the 4 pt top padding.
    func testControlsFitTheFiftyTwoPointBar() {
        for (size, orientation) in poses {
            let pad = KeyboardToolbarMetrics.pad(size, orientation)
            XCTAssertEqual(pad.controlClearance, 3, accuracy: accuracy, "\(size) \(orientation)")
            XCTAssertEqual(pad.topPadding + 2 * pad.controlClearance + pad.controlHeight,
                           KeyboardToolbarMetrics.barHeight, accuracy: accuracy)
        }
        XCTAssertEqual(KeyboardToolbarMetrics.phone.controlClearance, 6, accuracy: accuracy)
    }

    /// The iPad halo is inside the pill, so the pill's 3 pt clearance is what the bar keeps
    /// free; an outside halo (5 pt each side, the iPhone's) would overhang the 52 pt bar.
    func testPadHaloStaysInsideTheBar() {
        for (size, orientation) in poses {
            let pad = KeyboardToolbarMetrics.pad(size, orientation)
            XCTAssertTrue(pad.pill.ringsInside)
            XCTAssertLessThan(pad.controlClearance, 5, "an outside halo would not fit")
        }
    }

    /// Side margins on Apple's key inset (study: 6, 9, 3.5 upright and 7, 15, 5 turned).
    func testPadMarginsAreApplesKeyInset() {
        let expected: [(PadKeyboardSize, KeyPlaneOrientation, CGFloat)] = [
            (.mini, .portrait, 6), (.mini, .landscape, 7),
            (.elevenInch, .portrait, 9), (.elevenInch, .landscape, 15),
            (.thirteenInch, .portrait, 3.5), (.thirteenInch, .landscape, 5)
        ]
        for (size, orientation, margin) in expected {
            XCTAssertEqual(KeyboardToolbarMetrics.pad(size, orientation).sideMargin, margin,
                           accuracy: accuracy, "\(size) \(orientation)")
            XCTAssertEqual(KeyboardToolbarMetrics.pad(size, orientation).sideMargin,
                           PadKeyboardGeometry.apple(size, orientation).sideInset)
        }
    }

    /// Apple's slot widths (study, "What Apple's bar is").
    func testPadSuggestionSlotsAreApplesWidth() {
        let expected: [(PadKeyboardSize, KeyPlaneOrientation, CGFloat)] = [
            (.mini, .portrait, 151), (.mini, .landscape, 267),
            (.elevenInch, .portrait, 172), (.elevenInch, .landscape, 275),
            (.thirteenInch, .portrait, 155), (.thirteenInch, .landscape, 224)
        ]
        for (size, orientation, width) in expected {
            XCTAssertEqual(KeyboardToolbarMetrics.pad(size, orientation).suggestionSlotWidth, width,
                           "\(size) \(orientation)")
        }
    }

    /// Three slots centred on the screen leave the mic clear, and the ☰ too (it yields to
    /// the suggestions anyway, `ToolbarCentreSlot.evictsHamburger`), on every iPad screen in
    /// both orientations.
    func testCentredSlotsLeaveTheMicAndMenuClear() {
        let screens = [
            CGSize(width: 744, height: 1133), CGSize(width: 756, height: 1158),
            CGSize(width: 820, height: 1180), CGSize(width: 834, height: 1194),
            CGSize(width: 834, height: 1210), CGSize(width: 1024, height: 1366),
            CGSize(width: 1032, height: 1376)
        ]
        for screen in screens {
            for width in [screen.width, screen.height] {
                guard case .docked(let size, let orientation)? = PadKeyboardPose.resolve(screen: screen, keyboardWidth: width) else {
                    return XCTFail("\(screen) \(width) not docked")
                }
                let pad = KeyboardToolbarMetrics.pad(size, orientation)
                let slots = 3 * (pad.suggestionSlotWidth ?? 0)
                let slotsRight = (width + slots) / 2
                let micLeft = width - pad.sideMargin - pad.pill.width
                XCTAssertLessThanOrEqual(slotsRight, micLeft, "\(screen) \(width)")
                XCTAssertGreaterThanOrEqual((width - slots) / 2, pad.sideMargin + pad.pill.width, "\(screen) \(width)")
            }
        }
    }

    /// With Apple's keys (K2), the pill keeps the iPhone's proportion upright: 0.83 of a key's
    /// height on the mini, 0.84 on the 11", 0.79 on the 13" (iPhone: 36 / 43 = 0.84), and 0.61
    /// to 0.63 turned (study, "What this gives with Apple's keys").
    func testPillAgainstApplesKeys() {
        let expected: [(PadKeyboardSize, KeyPlaneOrientation, CGFloat)] = [
            (.mini, .portrait, 0.83), (.elevenInch, .portrait, 0.84), (.thirteenInch, .portrait, 0.79),
            (.mini, .landscape, 0.61), (.elevenInch, .landscape, 0.63), (.thirteenInch, .landscape, 0.61)
        ]
        for (size, orientation, ratio) in expected {
            let pill = KeyboardToolbarMetrics.pad(size, orientation).pill.height
            XCTAssertEqual(pill / PadKeyboardGeometry.apple(size, orientation).keyHeight, ratio,
                           accuracy: 0.005, "\(size) \(orientation)")
        }
    }

    /// The badge follows the pill's corner: 4 pt in from the side, 5 from the bottom.
    func testPadBadgeOffsetFollowsThePillsCorner() {
        XCTAssertEqual(MicPillMetrics.pad.badgeOffset, CGSize(width: 32, height: 18))
    }

    // MARK: - Pose

    /// Docked: the iPad bar for that pose. Floating (iPadOS draws the iPhone's keyboard, K5)
    /// and unknown (no width yet): the iPhone bar.
    func testForPose() {
        XCTAssertEqual(KeyboardToolbarMetrics.forPose(.docked(.elevenInch, .landscape)),
                       .pad(.elevenInch, .landscape))
        XCTAssertEqual(KeyboardToolbarMetrics.forPose(.floating), .phone)
        XCTAssertEqual(KeyboardToolbarMetrics.forPose(nil), .phone)
        let screen = CGSize(width: 756, height: 1158)
        XCTAssertEqual(KeyboardToolbarMetrics.forPose(PadKeyboardPose.resolve(screen: screen, keyboardWidth: 0)), .phone)
        XCTAssertEqual(KeyboardToolbarMetrics.forPose(PadKeyboardPose.resolve(screen: screen, keyboardWidth: 320)), .phone)
        XCTAssertEqual(KeyboardToolbarMetrics.forPose(PadKeyboardPose.resolve(screen: screen, keyboardWidth: 756)),
                       .pad(.mini, .portrait))
    }
}
