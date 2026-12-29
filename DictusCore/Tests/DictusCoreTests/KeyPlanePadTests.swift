// DictusCore/Tests/DictusCoreTests/KeyPlanePadTests.swift
// Apple's iPad key plane inside Dictus's key grid (#1309, K2): the 20 pt iPadOS bottom band,
// Apple's key height / pitch / gap / side & bottom insets for mini, 11" and 13" in portrait
// and landscape, hardware gating (docked iPad vs floating vs iPhone), spatial decoder
// alignment on visible keycaps, and explicit K3 (mini landscape) / K4 (key width) deferrals.
import CoreGraphics
import Foundation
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

    /// AZERTY spatial items matching `azertyPad`: letters on rows 1-3 and spacebar on row 4.
    private var azertySpatialItems: [[KeyPlaneGeometry.SpatialKeyItem]] {
        let row1 = Array("azertyuiop").map { KeyPlaneGeometry.SpatialKeyItem(kind: .letter($0), units: 1) }
        let row2 = Array("qsdfghjklm").map { KeyPlaneGeometry.SpatialKeyItem(kind: .letter($0), units: 1) }
        let row3: [KeyPlaneGeometry.SpatialKeyItem] = [KeyPlaneGeometry.SpatialKeyItem(kind: .other, units: 1.5)]
            + Array("wxcvbn").map { KeyPlaneGeometry.SpatialKeyItem(kind: .letter($0), units: 1) }
            + [KeyPlaneGeometry.SpatialKeyItem(kind: .other, units: 1),
               KeyPlaneGeometry.SpatialKeyItem(kind: .other, units: 1.5)]
        let row4: [KeyPlaneGeometry.SpatialKeyItem] = [
            .init(kind: .other, units: 1), .init(kind: .other, units: 1.5), .init(kind: .other, units: 1.5),
            .init(kind: .space, units: 3), .init(kind: .other, units: 2), .init(kind: .other, units: 1)
        ]
        return [row1, row2, row3, row4]
    }

    /// QWERTY on iPad today: row 2 has two half-unit spacers, bottom row has globe + hide key.
    private let qwertyPad: [[CGFloat]] = [
        Array(repeating: 1, count: 10),
        [0.5] + Array(repeating: 1, count: 9) + [0.5],
        [1.5] + Array(repeating: 1, count: 7) + [1.5],
        [1, 1.5, 1.5, 3, 2, 1]
    ]

    /// The 13" iPad's number row, above a four-row page (#1355).
    private let numberRow = [Array(repeating: CGFloat(1), count: 10)]

    private let miniScreen = CGSize(width: 756, height: 1158)
    private let air11Screen = CGSize(width: 820, height: 1180)
    private let pro13Screen = CGSize(width: 1032, height: 1376)

    private func turned(_ size: CGSize) -> CGSize { CGSize(width: size.height, height: size.width) }

    private func device(_ identifier: String) -> DeviceCapabilities {
        DeviceCapabilities(physicalMemoryGB: 8, availableMemoryMB: 0,
                           deviceModelIdentifier: identifier, thermalState: .nominal)
    }

    private static func frenchDecoder() throws -> SpatialDecoder {
        let path = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("DictusKeyboard/Resources/fr.hextm").path
        let model = try XCTUnwrap(SpatialDecoderModel(path: path), "no fr.hextm")
        return SpatialDecoder(model: model)
    }

    // MARK: - iPhone metrics pinned unchanged

    /// Every iPhone key plane entry stays byte-for-byte identical to before K2, and
    /// `forPadKeyboard` never activates on iPhone hardware (even in landscape where keyboard
    /// width exceeds `PadKeyboardPose.floatingWidthLimit`).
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

        let iPhone17 = CGSize(width: 402, height: 874)
        XCTAssertEqual(
            KeyPlaneGeometry.forKeyboard(mainScreen: iPhone17, sceneScreen: iPhone17, orientation: .portrait, isFoldable: false, duoLayout: false),
            KeyPlaneGeometry.apple(.standard, .portrait)
        )
        XCTAssertEqual(
            KeyPlaneGeometry.forKeyboard(mainScreen: iPhone17, sceneScreen: iPhone17, orientation: .landscape, isFoldable: false, duoLayout: false),
            KeyPlaneGeometry.apple(.standard, .landscape)
        )

        // Landscape iPhones can be > 500 pt wide, so the hardware guard must keep them off the iPad plane.
        for identifier in ["iPhone14,6", "iPhone17,1", "iPhone18,3", "iPhone19,4"] {
            let phone = device(identifier)
            XCTAssertNil(KeyPlaneGeometry.forPadKeyboard(device: phone, screen: iPhone17, keyboardWidth: 402), identifier)
            XCTAssertNil(KeyPlaneGeometry.forPadKeyboard(device: phone, screen: turned(iPhone17), keyboardWidth: 874), identifier)
            XCTAssertNil(KeyPlaneGeometry.forPadKeyboard(device: phone, screen: pro13Screen, keyboardWidth: 1032), identifier)
        }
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
                 plane: KeyPlaneGeometry(keyHeight: 58, rowPitch: 65, bottomInset: 4, sideInset: 3.5, keyGap: 7, rowCount: 5)),
            Case(size: .thirteenInch, orientation: .landscape,
                 plane: KeyPlaneGeometry(keyHeight: 75, rowPitch: 84, bottomInset: 4, sideInset: 5, keyGap: 10, rowCount: 5))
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

    // MARK: - Hardware guard, docked vs floating

    /// Docked iPad: selects mini / 11" / 13" and portrait / landscape from screen + keyboard width.
    func testDockedIPadSelectsPadKeyPlaneForAllThreeSizesAndBothOrientations() {
        let ipad = device("iPad16,9")
        let cases: [(CGSize, PadKeyboardSize)] = [
            (miniScreen, .mini),
            (air11Screen, .elevenInch),
            (pro13Screen, .thirteenInch)
        ]
        for (screen, size) in cases {
            for reported in [screen, turned(screen)] {
                XCTAssertEqual(
                    KeyPlaneGeometry.forPadKeyboard(device: ipad, screen: reported, keyboardWidth: screen.width),
                    PadKeyboardGeometry.apple(size, .portrait).keyPlane,
                    "\(size) portrait (reported \(reported))"
                )
                XCTAssertEqual(
                    KeyPlaneGeometry.forPadKeyboard(device: ipad, screen: reported, keyboardWidth: screen.height),
                    PadKeyboardGeometry.apple(size, .landscape).keyPlane,
                    "\(size) landscape (reported \(reported))"
                )
            }
        }
    }

    /// Floating (under 500 pt, K5) or unlaid-out view: nil on iPad so floating stays untouched.
    func testFloatingOrZeroBoundsReturnsNilOnIPad() {
        let ipad = device("iPad17,4")
        XCTAssertNil(KeyPlaneGeometry.applePad(.floating))
        XCTAssertNil(KeyPlaneGeometry.applePad(nil))
        for screen in [miniScreen, air11Screen, pro13Screen] {
            XCTAssertNil(KeyPlaneGeometry.forPadKeyboard(device: ipad, screen: screen, keyboardWidth: 320))
            XCTAssertNil(KeyPlaneGeometry.forPadKeyboard(device: ipad, screen: screen, keyboardWidth: 499.5))
            XCTAssertNil(KeyPlaneGeometry.forPadKeyboard(device: ipad, screen: screen, keyboardWidth: 0))
        }
        XCTAssertNil(KeyPlaneGeometry.forPadKeyboard(device: ipad, screen: .zero, keyboardWidth: 1032))
    }

    // MARK: - Screen-coordinate alignment & K3/K4 scope pins

    /// Anchored at the bottom of today's native Dictus grids (study, "## Measurements" & #1181
    /// `measure.txt`), the keycaps land on Apple's exact screen coordinates: height, pitch,
    /// horizontal gap, side inset, and bottom edge above the 20 pt iPadOS bottom band.
    ///
    /// - Width parity with Apple's narrower letter keycaps is deferred to K4: while K2 keeps
    ///   the 10-key AZERTY row, each letter spans `(width - 2*sideInset - 9*keyGap) / 10`.
    /// - Mini A20 Pro landscape (308 pt DeviceKit fallback grid < required 342.5 pt) is
    ///   deferred to K3 (#1310) and safely falls back to the even grid here.
    private func tenKeyWidth(gridWidth: CGFloat, sideInset: CGFloat, keyGap: CGFloat) -> CGFloat {
        let usableWidth: CGFloat = gridWidth - 2 * sideInset - 9 * keyGap
        return usableWidth / 10
    }

    func testAnchoredRowsMatchApplesMeasuredScreenPositions() throws {
        // iPad mini (A20 Pro) portrait: screen 756×1158, Dictus grid y=754..1138 (h=384).
        // Apple row 1 top = 881, row 4 bottom = 1130 (28 pt above screen bottom).
        let miniP = try XCTUnwrap(
            PadKeyboardGeometry.apple(.mini, .portrait).keyPlane.layout(rows: azertyPad, width: 756, height: 384)
        )
        let miniPWidth: CGFloat = tenKeyWidth(gridWidth: 756, sideInset: 6, keyGap: 12)
        XCTAssertEqual(754 + miniP[0][0].cap.minY, 881, accuracy: accuracy)
        XCTAssertEqual(754 + miniP[3][0].cap.maxY, 1130, accuracy: accuracy)
        XCTAssertEqual(miniP[0][0].cap.height, 55.5, accuracy: accuracy)
        XCTAssertEqual(miniP[0][0].cap.width, miniPWidth, accuracy: accuracy)
        XCTAssertEqual(miniP[1][0].cap.minY - miniP[0][0].cap.minY, 64.5, accuracy: accuracy)
        XCTAssertEqual(miniP[0][0].cap.minX, 6, accuracy: accuracy)
        XCTAssertEqual(miniP[0][9].cap.maxX, 750, accuracy: accuracy)
        XCTAssertEqual(miniP[0][1].cap.minX - miniP[0][0].cap.maxX, 12, accuracy: accuracy)

        // iPad mini (known 8.3" grid h=404) landscape: screen 1158×756, grid y=332..736.
        // Apple row 4 bottom = 726.5 (29.5 pt above screen bottom).
        let miniL = try XCTUnwrap(
            PadKeyboardGeometry.apple(.mini, .landscape).keyPlane.layout(rows: azertyPad, width: 1158, height: 404)
        )
        let miniLWidth: CGFloat = tenKeyWidth(gridWidth: 1158, sideInset: 7, keyGap: 14)
        XCTAssertEqual(332 + miniL[3][0].cap.maxY, 726.5, accuracy: accuracy)
        XCTAssertEqual(miniL[0][0].cap.height, 75, accuracy: accuracy)
        XCTAssertEqual(miniL[0][0].cap.width, miniLWidth, accuracy: accuracy)
        XCTAssertEqual(miniL[1][0].cap.minY - miniL[0][0].cap.minY, 86, accuracy: accuracy)
        XCTAssertEqual(miniL[0][0].cap.minX, 7, accuracy: accuracy)
        XCTAssertEqual(miniL[0][9].cap.maxX, 1151, accuracy: accuracy)
        XCTAssertEqual(miniL[0][1].cap.minX - miniL[0][0].cap.maxX, 14, accuracy: accuracy)

        // iPad mini (A20 Pro) landscape today uses DeviceKit's 308 pt fallback (< required 342.5):
        // falls back cleanly to nil (even grid) until K3 (#1310) updates iPad heights.
        XCTAssertNil(PadKeyboardGeometry.apple(.mini, .landscape).keyPlane.layout(rows: azertyPad, width: 1158, height: 308))

        // iPad Air 11" portrait: screen 820×1180, Dictus grid y=846..1160 (h=314).
        // Apple row 4 bottom = 1152 (28 pt above screen bottom), row 1 top = 905.
        // Ten-key letter width is 71.2 pt until K4 adds iPad's extra keys.
        let air11P = try XCTUnwrap(
            PadKeyboardGeometry.apple(.elevenInch, .portrait).keyPlane.layout(rows: azertyPad, width: 820, height: 314)
        )
        let air11PWidth: CGFloat = tenKeyWidth(gridWidth: 820, sideInset: 9, keyGap: 10)
        XCTAssertEqual(air11PWidth, 71.2, accuracy: accuracy)
        XCTAssertEqual(846 + air11P[0][0].cap.minY, 905, accuracy: accuracy)
        XCTAssertEqual(846 + air11P[3][0].cap.maxY, 1152, accuracy: accuracy)
        XCTAssertEqual(air11P[0][0].cap.height, 55, accuracy: accuracy)
        XCTAssertEqual(air11P[0][0].cap.width, air11PWidth, accuracy: accuracy)
        XCTAssertEqual(air11P[1][0].cap.minY - air11P[0][0].cap.minY, 64, accuracy: accuracy)
        XCTAssertEqual(air11P[0][0].cap.minX, 9, accuracy: accuracy)
        XCTAssertEqual(air11P[0][9].cap.maxX, 811, accuracy: accuracy)
        XCTAssertEqual(air11P[0][1].cap.minX - air11P[0][0].cap.maxX, 10, accuracy: accuracy)

        // iPad Air 11" landscape: screen 1180×820, Dictus grid y=402..800 (h=398).
        // Apple row 4 bottom = 789 (31 pt above screen bottom).
        let air11L = try XCTUnwrap(
            PadKeyboardGeometry.apple(.elevenInch, .landscape).keyPlane.layout(rows: azertyPad, width: 1180, height: 398)
        )
        let air11LWidth: CGFloat = tenKeyWidth(gridWidth: 1180, sideInset: 15, keyGap: 14)
        XCTAssertEqual(402 + air11L[3][0].cap.maxY, 789, accuracy: accuracy)
        XCTAssertEqual(air11L[0][0].cap.height, 72.5, accuracy: accuracy)
        XCTAssertEqual(air11L[0][0].cap.width, air11LWidth, accuracy: accuracy)
        XCTAssertEqual(air11L[1][0].cap.minY - air11L[0][0].cap.minY, 84.3, accuracy: accuracy)
        XCTAssertEqual(air11L[0][0].cap.minX, 15, accuracy: accuracy)
        XCTAssertEqual(air11L[0][9].cap.maxX, 1165, accuracy: accuracy)
        XCTAssertEqual(air11L[0][1].cap.minX - air11L[0][0].cap.maxX, 14, accuracy: accuracy)

        // iPad Pro 13" portrait: screen 1032×1376, Dictus grid y=972..1356 (h=384).
        // Apple's bottom 4 rows run y=1099..1352 (24 pt above screen bottom).
        let pro13P = try XCTUnwrap(
            PadKeyboardGeometry.apple(.thirteenInch, .portrait).keyPlane.layout(rows: numberRow + azertyPad, width: 1032, height: 384)
        )
        let pro13PWidth: CGFloat = tenKeyWidth(gridWidth: 1032, sideInset: 3.5, keyGap: 7)
        XCTAssertEqual(972 + pro13P[1][0].cap.minY, 1099, accuracy: accuracy)
        XCTAssertEqual(972 + pro13P[4][0].cap.maxY, 1352, accuracy: accuracy)
        XCTAssertEqual(pro13P[1][0].cap.height, 58, accuracy: accuracy)
        XCTAssertEqual(pro13P[1][0].cap.width, pro13PWidth, accuracy: accuracy)
        XCTAssertEqual(pro13P[2][0].cap.minY - pro13P[1][0].cap.minY, 65, accuracy: accuracy)
        XCTAssertEqual(pro13P[1][0].cap.minX, 3.5, accuracy: accuracy)
        XCTAssertEqual(pro13P[1][9].cap.maxX, 1028.5, accuracy: accuracy)
        XCTAssertEqual(pro13P[1][1].cap.minX - pro13P[1][0].cap.maxX, 7, accuracy: accuracy)

        // iPad Pro 13" landscape: screen 1376×1032, Dictus grid y=536..1012 (h=476).
        // Apple's bottom 4 rows run y=681..1008 (24 pt above screen bottom).
        let pro13L = try XCTUnwrap(
            PadKeyboardGeometry.apple(.thirteenInch, .landscape).keyPlane.layout(rows: numberRow + azertyPad, width: 1376, height: 476)
        )
        let pro13LWidth: CGFloat = tenKeyWidth(gridWidth: 1376, sideInset: 5, keyGap: 10)
        XCTAssertEqual(536 + pro13L[1][0].cap.minY, 681, accuracy: accuracy)
        XCTAssertEqual(536 + pro13L[4][0].cap.maxY, 1008, accuracy: accuracy)
        XCTAssertEqual(pro13L[1][0].cap.height, 75, accuracy: accuracy)
        XCTAssertEqual(pro13L[1][0].cap.width, pro13LWidth, accuracy: accuracy)
        XCTAssertEqual(pro13L[2][0].cap.minY - pro13L[1][0].cap.minY, 84, accuracy: accuracy)
        XCTAssertEqual(pro13L[1][0].cap.minX, 5, accuracy: accuracy)
        XCTAssertEqual(pro13L[1][9].cap.maxX, 1371, accuracy: accuracy)
        XCTAssertEqual(pro13L[1][1].cap.minX - pro13L[1][0].cap.maxX, 10, accuracy: accuracy)
    }

    // MARK: - Spatial decoder alignment regression (#1313)

    /// Regression test: on iPad Pro 13" landscape (1376×476 grid), the first letter row's visible
    /// keycaps span y=145…220. A tap in the lower half of A (e.g. y=210, still inside A's visible
    /// keycap and hit target) must be scored closer to A than to Q by the spatial decoder.
    /// Before the number row (#1355) that row's `hit` cells reached the top of the grid, and
    /// their centres pulled the tap onto Q; the number row's cells are the stretched ones now.
    func testPadSpatialKeysScoreLowerHalfOfFirstRowOnRowOneLetter() throws {
        let geometry = PadKeyboardGeometry.apple(.thirteenInch, .landscape).keyPlane
        let slots = try XCTUnwrap(geometry.layout(rows: numberRow + azertyPad, width: 1376, height: 476))
        let keys = try XCTUnwrap(geometry.spatialKeys(
            slots: slots, rows: [numberRow[0].map { .init(kind: .other, units: $0) }] + azertySpatialItems
        ))

        let aSlot = slots[1][0]
        let qSlot = slots[2][0]
        let uSlot = slots[1][6]

        // Centres must come from visible keycaps (`cap`) and pitch from key-unit width × `rowPitch`.
        XCTAssertEqual(try XCTUnwrap(keys.centres["a"]).y, aSlot.cap.midY, accuracy: accuracy)
        XCTAssertEqual(try XCTUnwrap(keys.centres["q"]).y, qSlot.cap.midY, accuracy: accuracy)
        XCTAssertEqual(keys.pitch.width, aSlot.cap.width + geometry.keyGap, accuracy: accuracy)
        XCTAssertEqual(keys.pitch.height, geometry.rowPitch, accuracy: accuracy)

        // Tap inside the lower half of visible keycap A (y=210, cap spans y=145…220).
        let tapA = CGPoint(x: aSlot.cap.midX, y: 210)
        XCTAssertTrue(aSlot.cap.contains(tapA))
        XCTAssertTrue(aSlot.hit.contains(tapA))
        let tapU = CGPoint(x: uSlot.cap.midX, y: uSlot.cap.midY)

        // Distance to A's spatial centre must be smaller than distance to Q's.
        let aCentre = try XCTUnwrap(keys.centres["a"])
        let qCentre = try XCTUnwrap(keys.centres["q"])
        XCTAssertLessThan(abs(tapA.y - aCentre.y), abs(tapA.y - qCentre.y))

        // Full SpatialDecoder check: "au" must strictly beat "qu", and tapping the lower half
        // of row-1 P (above row-2 M) for "port" must keep "port" rather than shifting to "mort".
        let decoder = try Self.frenchDecoder()
        let costAu = try XCTUnwrap(decoder.cost(of: "au", taps: [tapA, tapU], previous: nil, keys: keys))
        let costQu = try XCTUnwrap(decoder.cost(of: "qu", taps: [tapA, tapU], previous: nil, keys: keys))
        XCTAssertLessThan(costAu, costQu, "tap in lower half of A must score 'au' cheaper than 'qu'")
        let decision = try XCTUnwrap(
            decoder.decide(taps: [tapA, tapU], typed: "au", previous: nil, literalIsValid: true, keys: keys)
        )
        XCTAssertNil(decision.replacement, "tap in lower half of A must not autocorrect 'au' to 'qu'")

        let pSlot = slots[1][9]
        let oSlot = slots[1][8]
        let rSlot = slots[1][3]
        let tSlot = slots[1][4]
        let portTaps = [
            CGPoint(x: pSlot.cap.midX, y: 210),
            CGPoint(x: oSlot.cap.midX, y: oSlot.cap.midY),
            CGPoint(x: rSlot.cap.midX, y: rSlot.cap.midY),
            CGPoint(x: tSlot.cap.midX, y: tSlot.cap.midY)
        ]
        let portDecision = try XCTUnwrap(
            decoder.decide(taps: portTaps, typed: "port", previous: nil, literalIsValid: true, keys: keys)
        )
        XCTAssertNil(portDecision.replacement, "tap in lower half of P must not autocorrect 'port' to 'mort'")
    }

    // MARK: - First-row accent popup anchoring regression (#1313)

    /// Regression test: on iPad Pro 13" landscape (1376×476 grid), the first letter row's hit
    /// cells are taller than their visible caps (y=145…220). Long-pressing one (e.g. E)
    /// must anchor the popup ghost directly to the visible cap (`y=145…220`, height `75`) and
    /// size the popup from the cap height rather than the hit cell, keeping the
    /// accent choices directly above the visible key inside the grid (`contentBottomY > 0`).
    func testPadFirstRowAccentPopupAnchorsToVisibleCapOnPro13Landscape() throws {
        let geometry = PadKeyboardGeometry.apple(.thirteenInch, .landscape).keyPlane
        let slots = try XCTUnwrap(geometry.layout(rows: numberRow + azertyPad, width: 1376, height: 476))
        let eSlot = slots[1][2] // 'e' on AZERTY's first letter row
        let popupCornerRadius: CGFloat = 12

        // Precondition: the hit cell is one row pitch (y=140.5…224.5), the cap sits at y=145…220,
        // and the number row takes the grid's spare height.
        XCTAssertEqual(slots[0][2].hit.minY, 0, accuracy: accuracy)
        XCTAssertEqual(eSlot.hit.minY, 140.5, accuracy: accuracy)
        XCTAssertEqual(eSlot.hit.height, 84, accuracy: accuracy)
        XCTAssertEqual(eSlot.cap.minY, 145, accuracy: accuracy)
        XCTAssertEqual(eSlot.cap.maxY, 220, accuracy: accuracy)
        XCTAssertEqual(eSlot.cap.height, 75, accuracy: accuracy)

        let anchor = geometry.popupAnchor(for: eSlot, popupCornerRadius: popupCornerRadius)

        // Ghost frame must match the visible cap, not the stretched hit cell.
        XCTAssertEqual(anchor.ghostFrame, eSlot.cap)
        XCTAssertEqual(anchor.overlayBottomY, eSlot.cap.maxY + 0.5, accuracy: accuracy)
        XCTAssertEqual(anchor.overlayMinHeight, eSlot.cap.height, accuracy: accuracy)

        // Option height must derive from cap height (75 pt), not hit height (84 pt).
        let expectedOptionHeight: CGFloat = max(24.0, (eSlot.cap.height - popupCornerRadius * 2) * 0.6)
        XCTAssertEqual(anchor.optionHeight, expectedOptionHeight, accuracy: accuracy)

        // Accent choices sit directly above the visible keycap and stay well inside the grid
        // (even for a 2-row French 'e' popup of 5 accents).
        XCTAssertEqual(anchor.contentBottomY, eSlot.cap.minY + 0.5 - popupCornerRadius, accuracy: accuracy)
        let twoRowPopupTopY: CGFloat = anchor.contentBottomY - anchor.optionHeight * 2 - popupCornerRadius
        XCTAssertGreaterThan(twoRowPopupTopY, 0, "first-row accent popup must stay inside the keyboard grid, not over the toolbar")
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
            for fourRows in [azertyPad, qwertyPad] {
                let page = size == .thirteenInch ? numberRow + fourRows : fourRows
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
                XCTAssertEqual(grid.height - slots[slots.count - 1][0].cap.maxY, geometry.bottomInset, accuracy: accuracy, "\(size) \(orientation)")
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

    /// Landscape iPhone-compatibility host grids across all three iPad sizes (mini 272 pt,
    /// Air 11" 202 pt, Pro 13" 272 pt — all shorter than their Apple plane, deferred to K3)
    /// and pages with another iPad's row count safely fall back to nil (keeping the even grid).
    func testTooShortGridsAndOtherRowCountsKeepEvenGrid() {
        let miniL = PadKeyboardGeometry.apple(.mini, .landscape).keyPlane
        let air11L = PadKeyboardGeometry.apple(.elevenInch, .landscape).keyPlane
        let pro13L = PadKeyboardGeometry.apple(.thirteenInch, .landscape).keyPlane
        XCTAssertNil(miniL.layout(rows: azertyPad, width: 1158, height: 272))
        XCTAssertNil(air11L.layout(rows: azertyPad, width: 1180, height: 202))
        XCTAssertNil(pro13L.layout(rows: numberRow + azertyPad, width: 1376, height: 272))
        XCTAssertNil(air11L.layout(rows: azertyPad, width: 1180, height: air11L.requiredHeight - 1))
        XCTAssertNotNil(air11L.layout(rows: azertyPad, width: 1180, height: air11L.requiredHeight))

        // Five rows only on the 13", four only on the others.
        let pro13P = PadKeyboardGeometry.apple(.thirteenInch, .portrait).keyPlane
        XCTAssertNotNil(pro13P.layout(rows: numberRow + azertyPad, width: 1032, height: 384))
        XCTAssertNil(pro13P.layout(rows: azertyPad, width: 1032, height: 384))
        XCTAssertNil(air11L.layout(rows: numberRow + azertyPad, width: 1180, height: 600))
    }
}
