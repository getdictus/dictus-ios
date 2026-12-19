// DictusCore/Tests/DictusCoreTests/KeyPlanePadTests.swift
// Apple's iPad key plane inside Dictus's key grid (#1309, K2): the 20 pt iPadOS bottom band,
// Apple's key height / pitch / gap / side & bottom insets for mini, 11" and 13" in portrait
// and landscape, the Debug switch on vs off, floating fallback, and iPhone invariance.
import CoreGraphics
import XCTest
@testable import DictusCore

final class KeyPlanePadTests: XCTestCase {

    private let accuracy: CGFloat = 0.001

    // MARK: - Fixtures

    /// Dictus's four-row AZERTY page on iPad today (before K4a): 10, 10, 1.5+7+1.5, and the
    /// bottom row with globe + hide key (`KeyboardBottomRowWidths`, total 10 units).
    private let azertyPad: [[CGFloat]] = [
        Array(repeating: 1, count: 10),
        Array(repeating: 1, count: 10),
        [1.5] + Array(repeating: 1, count: 7) + [1.5],
        [1, 1.5, 1.5, 3, 2, 1]
    ]

    /// QWERTY on iPad today: row 2 has two half-unit spacers, bottom row has globe + hide key.
    private let qwertyPad: [[CGFloat]] = [
        Array(repeating: 1, count: 10),
        [0.5] + Array(repeating: 1, count: 9) + [0.5],
        [1.5] + Array(repeating: 1, count: 7) + [1.5],
        [1, 1.5, 1.5, 3, 2, 1]
    ]

    private let miniScreen = CGSize(width: 756, height: 1158)
    private let air11Screen = CGSize(width: 820, height: 1180)
    private let pro13Screen = CGSize(width: 1032, height: 1376)

    private func turned(_ size: CGSize) -> CGSize { CGSize(width: size.height, height: size.width) }

    // MARK: - iPhone metrics pinned unchanged

    /// Every iPhone key plane entry stays byte-for-byte identical to before K2.
    func testIPhoneKeyPlanesAreUnchanged() {
        struct Case {
            let sizeClass: KeyPlaneSizeClass
            let orientation: KeyPlaneOrientation
            let plane: KeyPlaneGeometry
        }
        let expected: [Case] = [
            Case(sizeClass: .small, orientation: .portrait,
                 plane: KeyPlaneGeometry(keyHeight: 42, rowPitch: 54, bottomInset: 4, sideInset: 6.5, keyGap: 6)),
            Case(sizeClass: .standard, orientation: .portrait,
                 plane: KeyPlaneGeometry(keyHeight: 43, rowPitch: 54, bottomInset: 3, sideInset: 6.5, keyGap: 6)),
            Case(sizeClass: .large, orientation: .portrait,
                 plane: KeyPlaneGeometry(keyHeight: 45, rowPitch: 56, bottomInset: 5.5, sideInset: 6.5, keyGap: 6)),
            Case(sizeClass: .small, orientation: .landscape,
                 plane: KeyPlaneGeometry(keyHeight: 32, rowPitch: 40, bottomInset: 4, sideInset: 72, keyGap: 6)),
            Case(sizeClass: .standard, orientation: .landscape,
                 plane: KeyPlaneGeometry(keyHeight: 82.0 / 3, rowPitch: 106.0 / 3, bottomInset: 4, sideInset: 4, keyGap: 6)),
            Case(sizeClass: .large, orientation: .landscape,
                 plane: KeyPlaneGeometry(keyHeight: 82.0 / 3, rowPitch: 106.0 / 3, bottomInset: 4, sideInset: 4, keyGap: 6))
        ]
        for item in expected {
            XCTAssertEqual(KeyPlaneGeometry.apple(item.sizeClass, item.orientation), item.plane,
                           "\(item.sizeClass) \(item.orientation)")
        }

        // `forKeyboard` with duoLayout off or on an ordinary iPhone returns the exact same planes.
        let iPhone17 = CGSize(width: 402, height: 874)
        XCTAssertEqual(
            KeyPlaneGeometry.forKeyboard(mainScreen: iPhone17, sceneScreen: iPhone17, orientation: .portrait, isFoldable: false, duoLayout: false),
            KeyPlaneGeometry.apple(.standard, .portrait)
        )
        XCTAssertEqual(
            KeyPlaneGeometry.forKeyboard(mainScreen: iPhone17, sceneScreen: iPhone17, orientation: .landscape, isFoldable: false, duoLayout: false),
            KeyPlaneGeometry.apple(.standard, .landscape)
        )
    }

    // MARK: - iPad key plane table (mini, 11", 13", portrait & landscape)

    /// `PadKeyboardGeometry.keyPlane` subtracts iPadOS's 20 pt bottom band (`systemBottomBand`)
    /// so the last row of keycaps lands at Apple's exact distance from the screen bottom.
    func testPadKeyPlaneMetricsForAllSixPoses() {
        XCTAssertEqual(PadKeyboardGeometry.systemBottomBand, 20, accuracy: accuracy)

        struct Case {
            let size: PadKeyboardSize
            let orientation: KeyPlaneOrientation
            let plane: KeyPlaneGeometry
        }
        let expected: [Case] = [
            Case(size: .mini, orientation: .portrait,
                 plane: KeyPlaneGeometry(keyHeight: 55.5, rowPitch: 64.5, bottomInset: 8, sideInset: 6, keyGap: 12)),
            Case(size: .mini, orientation: .landscape,
                 plane: KeyPlaneGeometry(keyHeight: 75, rowPitch: 86, bottomInset: 9.5, sideInset: 7, keyGap: 14)),
            Case(size: .elevenInch, orientation: .portrait,
                 plane: KeyPlaneGeometry(keyHeight: 55, rowPitch: 64, bottomInset: 8, sideInset: 9, keyGap: 10)),
            Case(size: .elevenInch, orientation: .landscape,
                 plane: KeyPlaneGeometry(keyHeight: 72.5, rowPitch: 84.3, bottomInset: 11, sideInset: 15, keyGap: 14)),
            Case(size: .thirteenInch, orientation: .portrait,
                 plane: KeyPlaneGeometry(keyHeight: 58, rowPitch: 65, bottomInset: 4, sideInset: 3.5, keyGap: 7)),
            Case(size: .thirteenInch, orientation: .landscape,
                 plane: KeyPlaneGeometry(keyHeight: 75, rowPitch: 84, bottomInset: 4, sideInset: 5, keyGap: 10))
        ]
        XCTAssertEqual(expected.count, PadKeyboardSize.allCases.count * KeyPlaneOrientation.allCases.count)
        for item in expected {
            let pad = PadKeyboardGeometry.apple(item.size, item.orientation)
            XCTAssertEqual(pad.gridBottomInset, pad.bottomInset - 20, accuracy: accuracy, "\(item.size) \(item.orientation)")
            XCTAssertEqual(pad.keyPlane, item.plane, "\(item.size) \(item.orientation)")
            XCTAssertEqual(KeyPlaneGeometry.applePad(.docked(item.size, item.orientation)), item.plane,
                           "\(item.size) \(item.orientation)")
        }
    }

    // MARK: - Switch on vs off, docked vs floating

    /// Switch off: always nil across every iPad size and orientation.
    func testSwitchOffReturnsNilForEveryIPadPose() {
        for screen in [miniScreen, air11Screen, pro13Screen] {
            for reported in [screen, turned(screen)] {
                XCTAssertNil(KeyPlaneGeometry.forPadKeyboard(screen: reported, keyboardWidth: screen.width, iPadLayout: false))
                XCTAssertNil(KeyPlaneGeometry.forPadKeyboard(screen: reported, keyboardWidth: screen.height, iPadLayout: false))
            }
        }
    }

    /// Switch on, docked: selects mini / 11" / 13" and portrait / landscape from screen + keyboard width.
    func testSwitchOnSelectsDockedPadKeyPlaneForAllThreeSizesAndBothOrientations() {
        let cases: [(CGSize, PadKeyboardSize)] = [
            (miniScreen, .mini),
            (air11Screen, .elevenInch),
            (pro13Screen, .thirteenInch)
        ]
        for (screen, size) in cases {
            for reported in [screen, turned(screen)] {
                XCTAssertEqual(
                    KeyPlaneGeometry.forPadKeyboard(screen: reported, keyboardWidth: screen.width, iPadLayout: true),
                    PadKeyboardGeometry.apple(size, .portrait).keyPlane,
                    "\(size) portrait (reported \(reported))"
                )
                XCTAssertEqual(
                    KeyPlaneGeometry.forPadKeyboard(screen: reported, keyboardWidth: screen.height, iPadLayout: true),
                    PadKeyboardGeometry.apple(size, .landscape).keyPlane,
                    "\(size) landscape (reported \(reported))"
                )
            }
        }
    }

    /// Floating (under 500 pt, K5) or unlaid-out view: nil even with switch on.
    func testFloatingOrZeroBoundsReturnsNilEvenWithSwitchOn() {
        XCTAssertNil(KeyPlaneGeometry.applePad(.floating))
        XCTAssertNil(KeyPlaneGeometry.applePad(nil))
        for screen in [miniScreen, air11Screen, pro13Screen] {
            XCTAssertNil(KeyPlaneGeometry.forPadKeyboard(screen: screen, keyboardWidth: 320, iPadLayout: true))
            XCTAssertNil(KeyPlaneGeometry.forPadKeyboard(screen: screen, keyboardWidth: 499.5, iPadLayout: true))
            XCTAssertNil(KeyPlaneGeometry.forPadKeyboard(screen: screen, keyboardWidth: 0, iPadLayout: true))
        }
        XCTAssertNil(KeyPlaneGeometry.forPadKeyboard(screen: .zero, keyboardWidth: 1032, iPadLayout: true))
    }

    // MARK: - Screen-coordinate alignment against Apple's measured iPad rows

    /// Anchored at the bottom of today's native Dictus grids (study, "## Measurements" & #1181
    /// `measure.txt`), the keycaps land on Apple's exact screen coordinates: height, pitch,
    /// horizontal gap, side inset, and bottom edge above the 20 pt iPadOS bottom band.
    func testAnchoredRowsMatchApplesMeasuredScreenPositions() throws {
        // iPad mini (A20 Pro) portrait: screen 756×1158, Dictus grid y=754..1138 (h=384).
        // Apple row 1 top = 881, row 4 bottom = 1130 (28 pt above screen bottom).
        let miniP = try XCTUnwrap(
            PadKeyboardGeometry.apple(.mini, .portrait).keyPlane.layout(rows: azertyPad, width: 756, height: 384)
        )
        XCTAssertEqual(754 + miniP[0][0].cap.minY, 881, accuracy: accuracy)
        XCTAssertEqual(754 + miniP[3][0].cap.maxY, 1130, accuracy: accuracy)
        XCTAssertEqual(miniP[0][0].cap.height, 55.5, accuracy: accuracy)
        XCTAssertEqual(miniP[1][0].cap.minY - miniP[0][0].cap.minY, 64.5, accuracy: accuracy)
        XCTAssertEqual(miniP[0][0].cap.minX, 6, accuracy: accuracy)
        XCTAssertEqual(miniP[0][9].cap.maxX, 750, accuracy: accuracy)
        XCTAssertEqual(miniP[0][1].cap.minX - miniP[0][0].cap.maxX, 12, accuracy: accuracy)

        // iPad mini (known 8.3" grid h=404) landscape: screen 1158×756, grid y=332..736.
        // Apple row 4 bottom = 726.5 (29.5 pt above screen bottom).
        let miniL = try XCTUnwrap(
            PadKeyboardGeometry.apple(.mini, .landscape).keyPlane.layout(rows: azertyPad, width: 1158, height: 404)
        )
        XCTAssertEqual(332 + miniL[3][0].cap.maxY, 726.5, accuracy: accuracy)
        XCTAssertEqual(miniL[0][0].cap.height, 75, accuracy: accuracy)
        XCTAssertEqual(miniL[1][0].cap.minY - miniL[0][0].cap.minY, 86, accuracy: accuracy)
        XCTAssertEqual(miniL[0][0].cap.minX, 7, accuracy: accuracy)
        XCTAssertEqual(miniL[0][9].cap.maxX, 1151, accuracy: accuracy)
        XCTAssertEqual(miniL[0][1].cap.minX - miniL[0][0].cap.maxX, 14, accuracy: accuracy)

        // iPad mini (A20 Pro) landscape today uses DeviceKit's 308 pt fallback (< required 342.5):
        // falls back cleanly to nil (even grid) until K3 fixes the height table.
        XCTAssertNil(PadKeyboardGeometry.apple(.mini, .landscape).keyPlane.layout(rows: azertyPad, width: 1158, height: 308))

        // iPad Air 11" portrait: screen 820×1180, Dictus grid y=846..1160 (h=314).
        // Apple row 4 bottom = 1152 (28 pt above screen bottom), row 1 top = 905 (measured 906 ± 1).
        let air11P = try XCTUnwrap(
            PadKeyboardGeometry.apple(.elevenInch, .portrait).keyPlane.layout(rows: azertyPad, width: 820, height: 314)
        )
        XCTAssertEqual(846 + air11P[0][0].cap.minY, 905, accuracy: accuracy)
        XCTAssertEqual(846 + air11P[3][0].cap.maxY, 1152, accuracy: accuracy)
        XCTAssertEqual(air11P[0][0].cap.height, 55, accuracy: accuracy)
        XCTAssertEqual(air11P[1][0].cap.minY - air11P[0][0].cap.minY, 64, accuracy: accuracy)
        XCTAssertEqual(air11P[0][0].cap.minX, 9, accuracy: accuracy)
        XCTAssertEqual(air11P[0][9].cap.maxX, 811, accuracy: accuracy)
        XCTAssertEqual(air11P[0][1].cap.minX - air11P[0][0].cap.maxX, 10, accuracy: accuracy)

        // iPad Air 11" landscape: screen 1180×820, Dictus grid y=402..800 (h=398).
        // Apple row 4 bottom = 789 (31 pt above screen bottom).
        let air11L = try XCTUnwrap(
            PadKeyboardGeometry.apple(.elevenInch, .landscape).keyPlane.layout(rows: azertyPad, width: 1180, height: 398)
        )
        XCTAssertEqual(402 + air11L[3][0].cap.maxY, 789, accuracy: accuracy)
        XCTAssertEqual(air11L[0][0].cap.height, 72.5, accuracy: accuracy)
        XCTAssertEqual(air11L[1][0].cap.minY - air11L[0][0].cap.minY, 84.3, accuracy: accuracy)
        XCTAssertEqual(air11L[0][0].cap.minX, 15, accuracy: accuracy)
        XCTAssertEqual(air11L[0][9].cap.maxX, 1165, accuracy: accuracy)
        XCTAssertEqual(air11L[0][1].cap.minX - air11L[0][0].cap.maxX, 14, accuracy: accuracy)

        // iPad Pro 13" portrait: screen 1032×1376, Dictus grid y=972..1356 (h=384).
        // Apple's bottom 4 rows run y=1099..1352 (24 pt above screen bottom).
        let pro13P = try XCTUnwrap(
            PadKeyboardGeometry.apple(.thirteenInch, .portrait).keyPlane.layout(rows: azertyPad, width: 1032, height: 384)
        )
        XCTAssertEqual(972 + pro13P[0][0].cap.minY, 1099, accuracy: accuracy)
        XCTAssertEqual(972 + pro13P[3][0].cap.maxY, 1352, accuracy: accuracy)
        XCTAssertEqual(pro13P[0][0].cap.height, 58, accuracy: accuracy)
        XCTAssertEqual(pro13P[1][0].cap.minY - pro13P[0][0].cap.minY, 65, accuracy: accuracy)
        XCTAssertEqual(pro13P[0][0].cap.minX, 3.5, accuracy: accuracy)
        XCTAssertEqual(pro13P[0][9].cap.maxX, 1028.5, accuracy: accuracy)
        XCTAssertEqual(pro13P[0][1].cap.minX - pro13P[0][0].cap.maxX, 7, accuracy: accuracy)

        // iPad Pro 13" landscape: screen 1376×1032, Dictus grid y=536..1012 (h=476).
        // Apple's bottom 4 rows run y=681..1008 (24 pt above screen bottom).
        let pro13L = try XCTUnwrap(
            PadKeyboardGeometry.apple(.thirteenInch, .landscape).keyPlane.layout(rows: azertyPad, width: 1376, height: 476)
        )
        XCTAssertEqual(536 + pro13L[0][0].cap.minY, 681, accuracy: accuracy)
        XCTAssertEqual(536 + pro13L[3][0].cap.maxY, 1008, accuracy: accuracy)
        XCTAssertEqual(pro13L[0][0].cap.height, 75, accuracy: accuracy)
        XCTAssertEqual(pro13L[1][0].cap.minY - pro13L[0][0].cap.minY, 84, accuracy: accuracy)
        XCTAssertEqual(pro13L[0][0].cap.minX, 5, accuracy: accuracy)
        XCTAssertEqual(pro13L[0][9].cap.maxX, 1371, accuracy: accuracy)
        XCTAssertEqual(pro13L[0][1].cap.minX - pro13L[0][0].cap.maxX, 10, accuracy: accuracy)
    }

    // MARK: - Invariants across all 6 iPad poses

    /// Touch targets tile the full grid with zero dead zones and zero overlap, keycaps sit
    /// inside their targets and never touch, and gaps/pitch/insets match the table.
    func testPadLayoutsTileTheGridAndPreserveGapsAcrossAllSixPoses() throws {
        struct Case {
            let size: PadKeyboardSize
            let orientation: KeyPlaneOrientation
            let grid: CGSize
        }
        let cases: [Case] = [
            Case(size: .mini, orientation: .portrait, grid: CGSize(width: 756, height: 384)),
            Case(size: .mini, orientation: .landscape, grid: CGSize(width: 1158, height: 404)),
            Case(size: .elevenInch, orientation: .portrait, grid: CGSize(width: 820, height: 314)),
            Case(size: .elevenInch, orientation: .landscape, grid: CGSize(width: 1180, height: 398)),
            Case(size: .thirteenInch, orientation: .portrait, grid: CGSize(width: 1032, height: 384)),
            Case(size: .thirteenInch, orientation: .landscape, grid: CGSize(width: 1376, height: 476))
        ]
        var generator = SystemRandomNumberGenerator()
        for item in cases {
            let size = item.size
            let orientation = item.orientation
            let grid = item.grid
            let geometry = PadKeyboardGeometry.apple(size, orientation).keyPlane
            for page in [azertyPad, qwertyPad] {
                let slots = try XCTUnwrap(geometry.layout(rows: page, width: grid.width, height: grid.height), "\(size) \(orientation)")
                var rowTop: CGFloat = 0
                for row in slots {
                    XCTAssertEqual(row.first?.hit.minX ?? -1, 0, accuracy: accuracy, "\(size) \(orientation)")
                    XCTAssertEqual(row.last?.hit.maxX ?? -1, grid.width, accuracy: accuracy, "\(size) \(orientation)")
                    XCTAssertEqual(row.first?.cap.minX ?? -1, geometry.sideInset, accuracy: accuracy, "\(size) \(orientation)")
                    XCTAssertEqual(row.last?.cap.maxX ?? -1, grid.width - geometry.sideInset, accuracy: accuracy, "\(size) \(orientation)")
                    for (a, b) in zip(row, row.dropFirst()) {
                        XCTAssertEqual(a.hit.maxX, b.hit.minX, accuracy: accuracy, "\(size) \(orientation)")
                        XCTAssertEqual(b.cap.minX - a.cap.maxX, geometry.keyGap, accuracy: accuracy, "\(size) \(orientation)")
                        XCTAssertFalse(a.cap.intersects(b.cap), "\(size) \(orientation)")
                    }
                    for slot in row {
                        XCTAssertEqual(slot.hit.minY, rowTop, accuracy: accuracy, "\(size) \(orientation)")
                        XCTAssertEqual(slot.cap.height, geometry.keyHeight, accuracy: accuracy, "\(size) \(orientation)")
                        XCTAssertTrue(slot.hit.insetBy(dx: -accuracy, dy: -accuracy).contains(slot.cap), "\(size) \(orientation)")
                    }
                    rowTop = row[0].hit.maxY
                }
                XCTAssertEqual(rowTop, grid.height, accuracy: accuracy, "\(size) \(orientation)")
                XCTAssertEqual(grid.height - slots[3][0].cap.maxY, geometry.bottomInset, accuracy: accuracy, "\(size) \(orientation)")
                for (upper, lower) in zip(slots, slots.dropFirst()) {
                    XCTAssertEqual(lower[0].cap.minY - upper[0].cap.minY, geometry.rowPitch, accuracy: accuracy, "\(size) \(orientation)")
                }

                let all = slots.flatMap { $0 }
                for _ in 0..<200 {
                    let point = CGPoint(x: CGFloat.random(in: 0..<grid.width, using: &generator),
                                        y: CGFloat.random(in: 0..<grid.height, using: &generator))
                    XCTAssertEqual(all.filter { $0.hit.contains(point) }.count, 1, "\(size) \(orientation) at \(point)")
                }
            }
        }
    }

    /// Compat-host landscape grids (too short before K3) and five-row pages safely fall back to nil.
    func testTooShortGridsAndFiveRowPagesKeepEvenGrid() {
        let air11L = PadKeyboardGeometry.apple(.elevenInch, .landscape).keyPlane
        XCTAssertNil(air11L.layout(rows: azertyPad, width: 1180, height: 202))
        XCTAssertNil(air11L.layout(rows: azertyPad, width: 1180, height: air11L.requiredHeight - 1))
        XCTAssertNotNil(air11L.layout(rows: azertyPad, width: 1180, height: air11L.requiredHeight))

        let fiveRows = [Array(repeating: CGFloat(1), count: 10)] + azertyPad
        XCTAssertNil(PadKeyboardGeometry.apple(.thirteenInch, .portrait).keyPlane.layout(rows: fiveRows, width: 1032, height: 384))
    }
}
