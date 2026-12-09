// DictusCore/Tests/DictusCoreTests/PadKeyboardGeometryTests.swift
// The iPad keyboard's geometry (#1178): the size from the screen, docked or floating and the
// orientation from the keyboard's width, Apple's rows per size and orientation, and the grid
// heights they take.
import CoreGraphics
import XCTest
@testable import DictusCore

final class PadKeyboardGeometryTests: XCTestCase {

    private let accuracy: CGFloat = 0.001

    // MARK: - Screens (pt, upright)

    private let mini6 = CGSize(width: 744, height: 1133)
    private let miniA20 = CGSize(width: 756, height: 1158)
    private let ipad10 = CGSize(width: 820, height: 1180)
    private let pro11 = CGSize(width: 834, height: 1194)
    private let air13 = CGSize(width: 1024, height: 1366)
    private let pro13 = CGSize(width: 1032, height: 1376)

    private func turned(_ size: CGSize) -> CGSize { CGSize(width: size.height, height: size.width) }

    // MARK: - Size

    func testSizeFollowsTheScreensShorterSideInBothOrientations() {
        let cases: [(CGSize, PadKeyboardSize)] = [
            (mini6, .mini), (miniA20, .mini), (ipad10, .elevenInch), (pro11, .elevenInch),
            (air13, .thirteenInch), (pro13, .thirteenInch)
        ]
        for (screen, size) in cases {
            XCTAssertEqual(PadKeyboardSize.forScreen(screen), size, "\(screen)")
            XCTAssertEqual(PadKeyboardSize.forScreen(turned(screen)), size, "\(screen) turned")
        }
    }

    /// Mini under 800 pt, 11" under 1,000 pt, 13" from there (study, line 181).
    func testSizeThresholds() {
        XCTAssertEqual(PadKeyboardSize.forScreen(CGSize(width: 799.5, height: 1200)), .mini)
        XCTAssertEqual(PadKeyboardSize.forScreen(CGSize(width: 800, height: 1200)), .elevenInch)
        XCTAssertEqual(PadKeyboardSize.forScreen(CGSize(width: 999.5, height: 1300)), .elevenInch)
        XCTAssertEqual(PadKeyboardSize.forScreen(CGSize(width: 1000, height: 1300)), .thirteenInch)
    }

    // MARK: - Pose

    /// A docked keyboard spans the screen: as wide as the shorter side upright, the longer
    /// side turned.
    func testDockedOrientationFollowsTheKeyboardsWidth() {
        for screen in [mini6, miniA20, ipad10, pro11, air13, pro13] {
            let size = PadKeyboardSize.forScreen(screen)
            for reported in [screen, turned(screen)] {
                XCTAssertEqual(PadKeyboardPose.resolve(screen: reported, keyboardWidth: screen.width),
                               .docked(size, .portrait), "\(screen)")
                XCTAssertEqual(PadKeyboardPose.resolve(screen: reported, keyboardWidth: screen.height),
                               .docked(size, .landscape), "\(screen)")
            }
        }
    }

    /// A width rounded to the pixel above the shorter side is still upright.
    func testAPointOfSlackKeepsUpright() {
        XCTAssertEqual(PadKeyboardPose.resolve(screen: miniA20, keyboardWidth: 757), .docked(.mini, .portrait))
        XCTAssertEqual(PadKeyboardPose.resolve(screen: miniA20, keyboardWidth: 757.5), .docked(.mini, .landscape))
    }

    /// iPadOS's floating keyboard is 320 pt wide on every iPad (study, line 115); under 500 pt
    /// is floating (line 182).
    func testUnder500PointsIsFloating() {
        for screen in [mini6, miniA20, ipad10, pro11, air13, pro13] {
            for reported in [screen, turned(screen)] {
                XCTAssertEqual(PadKeyboardPose.resolve(screen: reported, keyboardWidth: 320), .floating)
                XCTAssertEqual(PadKeyboardPose.resolve(screen: reported, keyboardWidth: 499.5), .floating)
            }
        }
        XCTAssertEqual(PadKeyboardPose.floatingWidthLimit, 500)
        XCTAssertEqual(PadKeyboardPose.resolve(screen: miniA20, keyboardWidth: 500), .docked(.mini, .portrait))
    }

    /// No width yet (a view not laid out) or no screen: no answer, the caller keeps today's.
    func testNoWidthOrNoScreenGivesNoPose() {
        XCTAssertNil(PadKeyboardPose.resolve(screen: pro13, keyboardWidth: 0))
        XCTAssertNil(PadKeyboardPose.resolve(screen: pro13, keyboardWidth: -1))
        XCTAssertNil(PadKeyboardPose.resolve(screen: .zero, keyboardWidth: 1032))
    }

    // MARK: - Apple's rows (study, lines 61-91; keyscan.txt on proofs/1167)

    func testApplesRowsPerSizeAndOrientation() {
        let table: [(PadKeyboardSize, KeyPlaneOrientation, PadKeyboardGeometry)] = [
            (.mini, .portrait, PadKeyboardGeometry(keyHeight: 55.5, rowPitch: 64.5, keyGap: 12, sideInset: 6,
                                                   bottomInset: 28, rowCount: 4, appleFrameHeight: 340)),
            (.mini, .landscape, PadKeyboardGeometry(keyHeight: 75, rowPitch: 86, keyGap: 14, sideInset: 7,
                                                    bottomInset: 29.5, rowCount: 4, appleFrameHeight: 428)),
            (.elevenInch, .portrait, PadKeyboardGeometry(keyHeight: 55, rowPitch: 64, keyGap: 10, sideInset: 9,
                                                         bottomInset: 28, rowCount: 4, appleFrameHeight: 337)),
            (.elevenInch, .landscape, PadKeyboardGeometry(keyHeight: 72.5, rowPitch: 84.3, keyGap: 14, sideInset: 15,
                                                          bottomInset: 31, rowCount: 4, appleFrameHeight: 422)),
            (.thirteenInch, .portrait, PadKeyboardGeometry(keyHeight: 58, rowPitch: 65, keyGap: 7, sideInset: 3.5,
                                                           bottomInset: 24, rowCount: 5, appleFrameHeight: 403)),
            (.thirteenInch, .landscape, PadKeyboardGeometry(keyHeight: 75, rowPitch: 84, keyGap: 10, sideInset: 5,
                                                            bottomInset: 24, rowCount: 5, appleFrameHeight: 498))
        ]
        XCTAssertEqual(table.count, PadKeyboardSize.allCases.count * KeyPlaneOrientation.allCases.count)
        for (size, orientation, expected) in table {
            XCTAssertEqual(PadKeyboardGeometry.apple(size, orientation), expected, "\(size) \(orientation)")
        }
    }

    /// The tables cross-check: the frame Apple's keyboard gave the host is its rows, the inset
    /// under them, and 61 to 66 pt above the first keycaps for its shortcut bar (keyscan:
    /// first keycap 63, 66, 63, 66, 61 and 63 pt under the frame's top), to a scan's point.
    func testApplesFrameIsItsRowsPlusItsBar() {
        for size in PadKeyboardSize.allCases {
            for orientation in KeyPlaneOrientation.allCases {
                let rows = PadKeyboardGeometry.apple(size, orientation)
                let keys = CGFloat(rows.rowCount - 1) * rows.rowPitch + rows.keyHeight + rows.bottomInset
                let bar = rows.appleFrameHeight - keys
                XCTAssertGreaterThanOrEqual(bar, 60, "\(size) \(orientation)")
                XCTAssertLessThanOrEqual(bar, 67, "\(size) \(orientation)")
                XCTAssertLessThan(rows.keyHeight, rows.rowPitch, "\(size) \(orientation)")
            }
        }
    }

    // MARK: - Grid heights

    /// Apple's rows, one pitch each, and Apple's inset under the last.
    func testTargetGridHeights() {
        let expected: [(PadKeyboardSize, KeyPlaneOrientation, CGFloat)] = [
            (.mini, .portrait, 286), (.mini, .landscape, 373.5),
            (.elevenInch, .portrait, 284), (.elevenInch, .landscape, 368.2),
            (.thirteenInch, .portrait, 349), (.thirteenInch, .landscape, 444)
        ]
        for (size, orientation, height) in expected {
            XCTAssertEqual(PadKeyboardGeometry.apple(size, orientation).targetGridHeight, height,
                           accuracy: accuracy, "\(size) \(orientation)")
        }
    }

    /// Dictus's pages have four rows until K4b: the 13"'s four-row grid.
    func testThirteenInchFourRowGrid() {
        XCTAssertEqual(PadKeyboardGeometry.apple(.thirteenInch, .portrait).gridHeight(rows: 4), 284, accuracy: accuracy)
        XCTAssertEqual(PadKeyboardGeometry.apple(.thirteenInch, .landscape).gridHeight(rows: 4), 360, accuracy: accuracy)
    }

    /// Against the grid giellakbd's table gives today in a native host (study, lines 65-87:
    /// 384/308 on the mini, which DeviceKit reads as a 13" fallback, 314/398 on the 11",
    /// 384/476 on the 13"): shorter in every pose but the mini turned, where today's keys are
    /// 8 % shorter than Apple's (gap 2, line 160).
    func testTargetGridsAgainstTodaysGrids() {
        let today: [(PadKeyboardSize, KeyPlaneOrientation, CGFloat)] = [
            (.mini, .portrait, 384), (.mini, .landscape, 308),
            (.elevenInch, .portrait, 314), (.elevenInch, .landscape, 398),
            (.thirteenInch, .portrait, 384), (.thirteenInch, .landscape, 476)
        ]
        for (size, orientation, grid) in today {
            let target = PadKeyboardGeometry.apple(size, orientation).targetGridHeight
            if size == .mini && orientation == .landscape {
                XCTAssertGreaterThan(target, grid)
            } else {
                XCTAssertLessThan(target, grid, "\(size) \(orientation)")
            }
        }
    }

    /// With its 52 pt toolbar and the 75 pt iPadOS adds (study, line 53), Dictus's frame on a
    /// target grid stays 72.5 to 74 pt above Apple's: the two bars (gap 8).
    func testDictusFrameOnTheTargetGridAgainstApples() {
        for size in PadKeyboardSize.allCases {
            for orientation in KeyPlaneOrientation.allCases {
                let rows = PadKeyboardGeometry.apple(size, orientation)
                let excess = rows.targetGridHeight + 52 + 75 - rows.appleFrameHeight
                XCTAssertGreaterThanOrEqual(excess, 72.5 - accuracy, "\(size) \(orientation)")
                XCTAssertLessThanOrEqual(excess, 74 + accuracy, "\(size) \(orientation)")
            }
        }
    }
}
