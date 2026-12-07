// DictusCore/Tests/DictusCoreTests/KeyPlaneDuoTests.swift
// The iPhone Duo's key plane (#1157): its postures, Apple's rows on each, the plane the
// keyboard picks with its Debug switch off and on, and the switch itself.
import CoreGraphics
import XCTest
@testable import DictusCore

final class KeyPlaneDuoTests: XCTestCase {

    private let accuracy: CGFloat = 0.001

    // MARK: - Fixtures

    /// The AZERTY letter page (`KeyboardLayouts`), as in `KeyPlaneGeometryTests`.
    private let azerty: [[CGFloat]] = [
        Array(repeating: 1, count: 10),
        Array(repeating: 1, count: 10),
        [1.5] + Array(repeating: 1, count: 7) + [1.5],
        [1, 1.25, 1.25, 4, 2]
    ]

    /// The Duo's screens as the keyboard's window scene reports them (#785 study).
    private let cover = CGSize(width: 466, height: 678)
    private let coverTurned = CGSize(width: 678, height: 466)
    private let openUpright = CGSize(width: 951, height: 669)
    private let openTurned = CGSize(width: 669, height: 951)

    /// Every current iPhone screen, upright and turned: SE, 13 mini, 16e/16, 17/17 Pro,
    /// Air, Plus, Pro Max.
    private var iPhoneScreens: [CGSize] {
        let upright = [
            CGSize(width: 375, height: 667), CGSize(width: 375, height: 812), CGSize(width: 390, height: 844),
            CGSize(width: 393, height: 852), CGSize(width: 402, height: 874), CGSize(width: 420, height: 912),
            CGSize(width: 430, height: 932), CGSize(width: 440, height: 956)
        ]
        return upright + upright.map { CGSize(width: $0.height, height: $0.width) }
    }

    private func plane(
        main: CGSize, scene: CGSize?, _ orientation: KeyPlaneOrientation, foldable: Bool, switchOn: Bool
    ) -> KeyPlaneGeometry {
        KeyPlaneGeometry.forKeyboard(
            mainScreen: main, sceneScreen: scene, orientation: orientation, isFoldable: foldable, duoLayout: switchOn
        )
    }

    // MARK: - Postures

    func testPostureFollowsTheScreensShape() {
        XCTAssertEqual(KeyPlaneDuoPosture.forScreen(cover), .cover)
        XCTAssertNil(KeyPlaneDuoPosture.forScreen(coverTurned), "folded and turned keeps the iPhone plane")
        XCTAssertEqual(KeyPlaneDuoPosture.forScreen(openUpright), .openUpright)
        XCTAssertEqual(KeyPlaneDuoPosture.forScreen(openTurned), .openTurned)
        XCTAssertNil(KeyPlaneDuoPosture.forScreen(.zero))
    }

    // MARK: - Apple's rows (iOS 27.2 Duo simulator, #785 study; Hex's table)

    func testApplesDuoRows() {
        let rows: [(KeyPlaneDuoPosture, CGFloat, CGFloat)] = [
            (.cover, 45, 56), (.openUpright, 39, 51.7), (.openTurned, 46, 59.7)
        ]
        for (posture, keyHeight, pitch) in rows {
            let geometry = KeyPlaneGeometry.appleDuo(posture)
            XCTAssertEqual(geometry.keyHeight, keyHeight, accuracy: accuracy, "\(posture)")
            XCTAssertEqual(geometry.rowPitch, pitch, accuracy: accuracy, "\(posture)")
        }
    }

    /// The cover's 452 × 216 grid (platter 7 pt in from each side) takes Apple's rows: 45 pt
    /// keys on a 56 pt pitch, keycaps from screen x 7 (Apple 6.7), 39.8 pt wide (Apple 40),
    /// 6 pt apart.
    func testCoverRowsFitTodaysGrid() throws {
        let slots = try XCTUnwrap(KeyPlaneGeometry.appleDuo(.cover).layout(rows: azerty, width: 452, height: 216))
        XCTAssertEqual(slots[0][0].cap.height, 45, accuracy: accuracy)
        XCTAssertEqual(slots[1][0].cap.minY - slots[0][0].cap.minY, 56, accuracy: accuracy)
        XCTAssertEqual(7 + slots[0][0].cap.minX, 6.7, accuracy: 0.31)
        XCTAssertEqual(7 + slots[0][9].cap.maxX, 459.7, accuracy: 0.71)
        XCTAssertEqual(slots[0][0].cap.width, 40, accuracy: 0.21)
        XCTAssertEqual(slots[0][1].cap.minX - slots[0][0].cap.maxX, 6, accuracy: accuracy)
        XCTAssertEqual(216 - slots[3][0].cap.maxY, 3, accuracy: accuracy)
    }

    /// Open, the rows are taller than today's grids (170 and 216 pt): the layout answers nil
    /// and the keyboard keeps its even grid until #1158 gives the Duo its heights. In the
    /// height they need, the keycaps land on Apple's: upright from screen x 85, 69 pt wide;
    /// turned from x 18, 55.2 pt wide.
    func testOpenRowsNeedTheDuoHeights() throws {
        let upright = KeyPlaneGeometry.appleDuo(.openUpright)
        let turned = KeyPlaneGeometry.appleDuo(.openTurned)
        XCTAssertNil(upright.layout(rows: azerty, width: 801, height: 170))
        XCTAssertNil(turned.layout(rows: azerty, width: 655, height: 216))

        let wide = try XCTUnwrap(upright.layout(rows: azerty, width: 801, height: upright.requiredHeight))
        XCTAssertEqual(75 + wide[0][0].cap.minX, 85, accuracy: accuracy)
        XCTAssertEqual(75 + wide[0][9].cap.maxX, 866, accuracy: accuracy)
        XCTAssertEqual(wide[0][0].cap.width, 69.1, accuracy: 0.11)
        XCTAssertEqual(wide[0][0].cap.height, 39, accuracy: accuracy)

        let tall = try XCTUnwrap(turned.layout(rows: azerty, width: 655, height: turned.requiredHeight))
        XCTAssertEqual(7 + tall[0][0].cap.minX, 18, accuracy: accuracy)
        XCTAssertEqual(7 + tall[0][9].cap.maxX, 651, accuracy: accuracy)
        XCTAssertEqual(tall[0][0].cap.width, 55.2, accuracy: accuracy)
        XCTAssertEqual(tall[0][0].cap.height, 46, accuracy: accuracy)
    }

    /// The same invariants as the iPhone table: targets tile the grid, keycaps inside them.
    func testDuoLayoutsTileTheGrid() throws {
        let grids: [(KeyPlaneDuoPosture, CGSize)] = [
            (.cover, CGSize(width: 452, height: 216)),
            (.openUpright, CGSize(width: 801, height: KeyPlaneGeometry.appleDuo(.openUpright).requiredHeight)),
            (.openTurned, CGSize(width: 655, height: KeyPlaneGeometry.appleDuo(.openTurned).requiredHeight))
        ]
        for (posture, size) in grids {
            let slots = try XCTUnwrap(KeyPlaneGeometry.appleDuo(posture).layout(rows: azerty, width: size.width, height: size.height))
            var rowTop: CGFloat = 0
            for row in slots {
                XCTAssertEqual(row.first?.hit.minX ?? -1, 0, accuracy: accuracy, "\(posture)")
                XCTAssertEqual(row.last?.hit.maxX ?? -1, size.width, accuracy: accuracy, "\(posture)")
                for (a, b) in zip(row, row.dropFirst()) {
                    XCTAssertEqual(a.hit.maxX, b.hit.minX, accuracy: accuracy, "\(posture)")
                    XCTAssertFalse(a.cap.intersects(b.cap), "\(posture)")
                }
                for slot in row {
                    XCTAssertEqual(slot.hit.minY, rowTop, accuracy: accuracy, "\(posture)")
                    XCTAssertTrue(slot.hit.insetBy(dx: -accuracy, dy: -accuracy).contains(slot.cap), "\(posture)")
                }
                rowTop = row[0].hit.maxY
            }
            XCTAssertEqual(rowTop, size.height, accuracy: accuracy, "\(posture)")
        }
    }

    // MARK: - Switch off: today's plane, everywhere

    /// Off, the plane is `apple(.forScreen(UIScreen.main), orientation)` whatever the scene's
    /// screen and the device: on the Duo, the iPhone SE's plane in every pose, as today.
    func testSwitchOffIsTodaysPlaneOnEveryDevice() {
        let duoScreens: [CGSize?] = [cover, coverTurned, openUpright, openTurned, nil]
        for orientation in KeyPlaneOrientation.allCases {
            for main in [cover, coverTurned] {
                for scene in duoScreens {
                    XCTAssertEqual(
                        plane(main: main, scene: scene, orientation, foldable: true, switchOn: false),
                        .apple(.small, orientation), "\(main) \(String(describing: scene)) \(orientation)"
                    )
                }
            }
            for screen in iPhoneScreens {
                for foldable in [false, true] {
                    XCTAssertEqual(
                        plane(main: screen, scene: screen, orientation, foldable: foldable, switchOn: false),
                        .apple(.forScreen(screen), orientation), "\(screen) \(orientation)"
                    )
                }
            }
        }
    }

    // MARK: - Switch on

    /// On an ordinary iPhone the scene's screen is `UIScreen.main`, so the plane is the one
    /// the switch off gives, in both orientations and with or without a window.
    func testSwitchOnKeepsEveryOrdinaryIPhonesPlane() {
        for orientation in KeyPlaneOrientation.allCases {
            for screen in iPhoneScreens {
                let today = KeyPlaneGeometry.apple(.forScreen(screen), orientation)
                XCTAssertEqual(plane(main: screen, scene: screen, orientation, foldable: false, switchOn: true), today, "\(screen)")
                XCTAssertEqual(plane(main: screen, scene: nil, orientation, foldable: false, switchOn: true), today, "\(screen)")
                XCTAssertEqual(
                    plane(main: screen, scene: screen, orientation, foldable: false, switchOn: false),
                    plane(main: screen, scene: screen, orientation, foldable: false, switchOn: true), "\(screen)"
                )
            }
        }
    }

    /// On the Duo, `UIScreen.main` is the cover in every pose; the scene's screen picks the
    /// posture.
    func testSwitchOnPicksTheDuoPostureFromTheScenesScreen() {
        XCTAssertEqual(plane(main: cover, scene: cover, .portrait, foldable: true, switchOn: true), .appleDuo(.cover))
        XCTAssertEqual(plane(main: cover, scene: openUpright, .landscape, foldable: true, switchOn: true), .appleDuo(.openUpright))
        XCTAssertEqual(plane(main: cover, scene: openTurned, .portrait, foldable: true, switchOn: true), .appleDuo(.openTurned))
        // Folded and turned: the iPhone plane of that screen, the SE's turned one, as today.
        XCTAssertEqual(
            plane(main: coverTurned, scene: coverTurned, .landscape, foldable: true, switchOn: true), .apple(.small, .landscape)
        )
        // No window yet: `UIScreen.main`, the cover.
        XCTAssertEqual(plane(main: cover, scene: nil, .portrait, foldable: true, switchOn: true), .appleDuo(.cover))
    }

    // MARK: - The switch

    private let suiteName = "dictus.tests.duoKeyPlane"

    private func scratchDefaults() throws -> UserDefaults {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        addTeardownBlock { defaults.removePersistentDomain(forName: self.suiteName) }
        return defaults
    }

    func testTheSwitchIsOffByDefault() throws {
        let defaults = try scratchDefaults()
        XCTAssertEqual(SharedKeys.keyboardDuoKeyPlane, "dictus.keyboard.duoKeyPlane")
        XCTAssertFalse(KeyboardFeatureSettings.Defaults.duoKeyPlane)
        for configuration in [BuildConfiguration.debug, .release] {
            let settings = KeyboardFeatureSettings.forKeyboard(store: defaults, configuration: configuration)
            XCTAssertFalse(settings.duoKeyPlane)
            XCTAssertFalse(settings.isDuoKeyPlaneEffective, "\(configuration)")
        }
        XCTAssertNil(defaults.object(forKey: SharedKeys.keyboardDuoKeyPlane), "reading must not store it")
    }

    /// Debug follows the switch; Release is off whatever is stored, and keeps what is stored.
    func testDebugFollowsTheSwitchAndReleaseIsAlwaysOff() throws {
        let defaults = try scratchDefaults()
        KeyboardFeatureSettings(store: defaults, configuration: .debug).duoKeyPlane = true
        XCTAssertTrue(KeyboardFeatureSettings.forKeyboard(store: defaults, configuration: .debug).isDuoKeyPlaneEffective)
        XCTAssertFalse(KeyboardFeatureSettings.forKeyboard(store: defaults, configuration: .release).isDuoKeyPlaneEffective)
        XCTAssertEqual(defaults.object(forKey: SharedKeys.keyboardDuoKeyPlane) as? Bool, true)

        XCTAssertTrue(KeyboardFeatureSettings.isDuoKeyPlaneEffective(store: defaults, in: .debug))
        XCTAssertFalse(KeyboardFeatureSettings.isDuoKeyPlaneEffective(store: defaults, in: .release))

        KeyboardFeatureSettings(store: defaults, configuration: .debug).duoKeyPlane = false
        XCTAssertFalse(KeyboardFeatureSettings.forKeyboard(store: defaults, configuration: .debug).isDuoKeyPlaneEffective)
        XCTAssertFalse(KeyboardFeatureSettings.isDuoKeyPlaneEffective(store: defaults, in: .debug))
        defaults.removeObject(forKey: SharedKeys.keyboardDuoKeyPlane)
        XCTAssertFalse(KeyboardFeatureSettings.isDuoKeyPlaneEffective(store: defaults, in: .debug), "absent is off")
    }

    /// The keyboard's static check does not even touch the store in Release.
    func testTheKeyboardsCheckReadsNothingInRelease() throws {
        let defaults = try scratchDefaults()
        defaults.set(true, forKey: SharedKeys.keyboardDuoKeyPlane)
        var touched = false
        let store: () -> UserDefaults = { touched = true; return defaults }
        XCTAssertFalse(KeyboardFeatureSettings.isDuoKeyPlaneEffective(store: store(), in: .release))
        XCTAssertFalse(touched)
        XCTAssertTrue(KeyboardFeatureSettings.isDuoKeyPlaneEffective(store: store(), in: .debug))
        XCTAssertTrue(touched)
    }

    /// Release never reads the store: `stored` is an autoclosure.
    func testReleaseDoesNotEvaluateTheStoredValue() {
        var evaluated = false
        let stored: () -> Bool = { evaluated = true; return true }
        XCTAssertFalse(KeyboardFeatureSettings.offInRelease(stored(), in: .release))
        XCTAssertFalse(evaluated)
        XCTAssertTrue(KeyboardFeatureSettings.offInRelease(stored(), in: .debug))
        XCTAssertTrue(evaluated)
    }
}
