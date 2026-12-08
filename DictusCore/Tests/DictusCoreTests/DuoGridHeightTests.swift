// DictusCore/Tests/DictusCoreTests/DuoGridHeightTests.swift
// The iPhone Duo's grid heights (#1158): the height per posture, the posture the keyboard
// picks with « Hauteurs iPhone Duo » off and on, every other iPhone left as it is, the
// screen memory, and the switch itself.
import CoreGraphics
import XCTest
@testable import DictusCore

final class DuoGridHeightTests: XCTestCase {

    private let accuracy: CGFloat = 0.001

    /// The AZERTY letter page (`KeyboardLayouts`), as in `KeyPlaneDuoTests`.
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
    private var duoScreens: [CGSize] { [cover, coverTurned, openUpright, openTurned] }

    /// Every current iPhone screen, upright and turned: SE, 13 mini, 16e/16, 17/17 Pro, Air,
    /// Plus, Pro Max.
    private var iPhoneScreens: [CGSize] {
        let upright = [
            CGSize(width: 375, height: 667), CGSize(width: 375, height: 812), CGSize(width: 390, height: 844),
            CGSize(width: 393, height: 852), CGSize(width: 402, height: 874), CGSize(width: 420, height: 912),
            CGSize(width: 430, height: 932), CGSize(width: 440, height: 956)
        ]
        return upright + upright.map { CGSize(width: $0.height, height: $0.width) }
    }

    /// Every four-row height `KeyboardHeightProvider` gives an iPhone today (216, 224, 170,
    /// 175, and the Max models' 272 / 196 override).
    private let todaysHeights: [CGFloat] = [216, 224, 170, 175, 272, 196]

    // MARK: - Heights per posture

    /// Apple's rows rounded up to a whole point: 216 on the cover (today's), 199 open and
    /// upright, 229 open and turned.
    func testGridHeightPerPosture() {
        XCTAssertEqual(DuoGridHeight.gridHeight(for: .cover), 216)
        XCTAssertEqual(DuoGridHeight.gridHeight(for: .openUpright), 199)
        XCTAssertEqual(DuoGridHeight.gridHeight(for: .openTurned), 229)
        for posture in KeyPlaneDuoPosture.allCases {
            let height = DuoGridHeight.gridHeight(for: posture)
            let needed = KeyPlaneGeometry.appleDuo(posture).requiredHeight
            XCTAssertEqual(height, height.rounded(), "\(posture): a whole point")
            XCTAssertGreaterThanOrEqual(height, needed, "\(posture)")
            XCTAssertLessThan(height - needed, 1, "\(posture): no more than the rounding")
        }
    }

    /// In the Duo's grids (the platter's width: 452, 801 and 655 pt), #1157's key plane now
    /// lays out Apple's rows instead of falling back to the even grid, and the last row sits
    /// at the plane's own inset above the grid's bottom.
    func testApplesRowsFitTheDuoGrids() throws {
        let widths: [KeyPlaneDuoPosture: CGFloat] = [.cover: 452, .openUpright: 801, .openTurned: 655]
        for posture in KeyPlaneDuoPosture.allCases {
            let plane = KeyPlaneGeometry.appleDuo(posture)
            let height = DuoGridHeight.gridHeight(for: posture)
            let width = try XCTUnwrap(widths[posture])
            let slots = try XCTUnwrap(plane.layout(rows: azerty, width: width, height: height), "\(posture)")
            XCTAssertEqual(slots[0][0].cap.height, plane.keyHeight, accuracy: accuracy, "\(posture)")
            XCTAssertEqual(slots[1][0].cap.minY - slots[0][0].cap.minY, plane.rowPitch, accuracy: accuracy, "\(posture)")
            XCTAssertEqual(height - slots[3][0].cap.maxY, plane.bottomInset, accuracy: accuracy, "\(posture)")
            XCTAssertGreaterThanOrEqual(slots[0][0].cap.minY, 0, "\(posture): no keycap clipped at the top")
        }
    }

    /// The heights today's grids had on the Duo (216 upright, 170 turned) are too short for
    /// the open panel's rows: what #1158 is for.
    func testTodaysDuoGridsAreTooShortOpen() {
        XCTAssertNil(KeyPlaneGeometry.appleDuo(.openUpright).layout(rows: azerty, width: 801, height: 170))
        XCTAssertNil(KeyPlaneGeometry.appleDuo(.openTurned).layout(rows: azerty, width: 655, height: 216))
    }

    // MARK: - The decision

    /// Switch on, on the Duo: each posture gets its height; folded and turned keeps today's.
    func testDuoSwitchOnFollowsThePosture() {
        let expected: [(CGSize, KeyPlaneDuoPosture?)] = [
            (cover, .cover), (coverTurned, nil), (openUpright, .openUpright), (openTurned, .openTurned)
        ]
        for (screen, posture) in expected {
            XCTAssertEqual(DuoGridHeight.posture(isFoldable: true, enabled: true, screen: screen), posture, "\(screen)")
        }
        XCTAssertEqual(DuoGridHeight.baseHeight(today: 216, posture: .cover), 216)
        XCTAssertEqual(DuoGridHeight.baseHeight(today: 170, posture: .openUpright), 199)
        XCTAssertEqual(DuoGridHeight.baseHeight(today: 216, posture: .openTurned), 229)
        XCTAssertEqual(DuoGridHeight.baseHeight(today: 170, posture: nil), 170, "folded and turned")
    }

    /// Switch off, the Duo is today's Duo: no posture on any screen, today's height.
    func testDuoSwitchOffIsToday() {
        for screen in duoScreens + iPhoneScreens {
            XCTAssertNil(DuoGridHeight.posture(isFoldable: true, enabled: false, screen: screen), "\(screen)")
        }
        for today in todaysHeights {
            XCTAssertEqual(DuoGridHeight.baseHeight(today: today, posture: nil), today)
        }
    }

    /// Every other iPhone, switch on or off, on any screen (the Duo's included): no posture,
    /// so the provider returns exactly the height it returned before #1158.
    func testOrdinaryIPhonesAreUnchangedOnAndOff() {
        for enabled in [false, true] {
            for screen in iPhoneScreens + duoScreens {
                XCTAssertNil(DuoGridHeight.posture(isFoldable: false, enabled: enabled, screen: screen), "\(screen) \(enabled)")
            }
        }
        for today in todaysHeights {
            XCTAssertEqual(DuoGridHeight.baseHeight(today: today, posture: nil), today)
        }
    }

    /// An ordinary iPhone reads neither the switch nor the screen; a Duo with the switch off
    /// does not read the screen.
    func testNothingIsReadOffTheDuo() {
        var readSwitch = false
        var readScreen = false
        func enabled(_ value: Bool) -> Bool { readSwitch = true; return value }
        func screen() -> CGSize { readScreen = true; return openTurned }

        XCTAssertNil(DuoGridHeight.posture(isFoldable: false, enabled: enabled(true), screen: screen()))
        XCTAssertFalse(readSwitch)
        XCTAssertFalse(readScreen)

        XCTAssertNil(DuoGridHeight.posture(isFoldable: true, enabled: enabled(false), screen: screen()))
        XCTAssertTrue(readSwitch)
        XCTAssertFalse(readScreen)

        XCTAssertEqual(DuoGridHeight.posture(isFoldable: true, enabled: enabled(true), screen: screen()), .openTurned)
        XCTAssertTrue(readScreen)
    }

    // MARK: - The screen memory

    /// The scene first, then the last scene, then `UIScreen.main` only before any scene.
    func testScreenMemoryOrder() {
        var memory = KeyboardScreenMemory()
        var readMain = false
        func main() -> CGSize { readMain = true; return cover }

        XCTAssertEqual(memory.resolve(sceneScreen: nil, mainScreen: main()), cover, "before any scene: UIScreen.main")
        XCTAssertTrue(readMain)
        XCTAssertNil(memory.lastSceneScreen)

        readMain = false
        XCTAssertEqual(memory.resolve(sceneScreen: openTurned, mainScreen: main()), openTurned)
        XCTAssertFalse(readMain)
        XCTAssertEqual(memory.lastSceneScreen, openTurned)

        // The re-presentation after a rotation: no window, so the last scene's screen, not the
        // cover `UIScreen.main` reports on the open panel.
        XCTAssertEqual(memory.resolve(sceneScreen: nil, mainScreen: main()), openTurned)
        XCTAssertFalse(readMain)

        XCTAssertEqual(memory.resolve(sceneScreen: openUpright, mainScreen: main()), openUpright)
        XCTAssertEqual(memory.resolve(sceneScreen: .zero, mainScreen: main()), openUpright, "an empty size is no answer")
        XCTAssertFalse(readMain)
    }

    /// CodeRabbit on #1162: after a hot rotation the keyboard is re-presented outside a
    /// window, and the key plane was computed from `UIScreen.main`, the cover, while the
    /// height kept the open posture. Read through the same memory as the height, the plane
    /// follows the open panel: Apple's open rows, which fit the open grids, not the cover's
    /// (which skipped the upright grid and drew the turned one with the cover's keys).
    func testPlaneOutsideAWindowFollowsTheRememberedOpenScreen() throws {
        for (openScreen, posture, width) in [(openTurned, KeyPlaneDuoPosture.openTurned, CGFloat(655)),
                                              (openUpright, .openUpright, 801)] {
            var memory = KeyboardScreenMemory()
            // In the window, before the rotation's re-presentation: the open panel.
            XCTAssertEqual(memory.resolve(sceneScreen: openScreen, mainScreen: cover), openScreen)
            // Out of a window: no scene screen, `UIScreen.main` is the cover.
            let screen = memory.resolve(sceneScreen: nil, mainScreen: cover)
            XCTAssertEqual(screen, openScreen, "the remembered open screen, not the cover")

            let orientation: KeyPlaneOrientation = openScreen.width > openScreen.height ? .landscape : .portrait
            let plane = KeyPlaneGeometry.forKeyboard(
                mainScreen: cover, sceneScreen: screen, orientation: orientation, isFoldable: true, duoLayout: true
            )
            XCTAssertEqual(plane, KeyPlaneGeometry.appleDuo(posture), "\(posture)")
            XCTAssertEqual(DuoGridHeight.posture(isFoldable: true, enabled: true, screen: screen), posture,
                           "the plane and the height follow one posture")
            let grid = DuoGridHeight.gridHeight(for: posture)
            XCTAssertNotNil(plane.layout(rows: azerty, width: width, height: grid), "\(posture): Apple's rows fit")

            // What the keyboard computed before the fix: the cover, from `UIScreen.main`.
            let before = KeyPlaneGeometry.forKeyboard(
                mainScreen: cover, sceneScreen: nil, orientation: orientation, isFoldable: true, duoLayout: true
            )
            XCTAssertEqual(before, KeyPlaneGeometry.appleDuo(.cover))
        }
    }

    // MARK: - The switch

    private let suiteName = "DuoGridHeightTests"

    private func scratchDefaults() throws -> UserDefaults {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        addTeardownBlock { defaults.removePersistentDomain(forName: self.suiteName) }
        return defaults
    }

    func testTheSwitchIsOffByDefault() throws {
        let defaults = try scratchDefaults()
        XCTAssertEqual(SharedKeys.keyboardDuoGridHeights, "dictus.keyboard.duoGridHeights")
        XCTAssertNotEqual(SharedKeys.keyboardDuoGridHeights, SharedKeys.keyboardDuoKeyPlane, "a switch of its own")
        XCTAssertFalse(KeyboardFeatureSettings.Defaults.duoGridHeights)
        for configuration in [BuildConfiguration.debug, .release] {
            let settings = KeyboardFeatureSettings.forKeyboard(store: defaults, configuration: configuration)
            XCTAssertFalse(settings.duoGridHeights)
            XCTAssertFalse(settings.isDuoGridHeightsEffective, "\(configuration)")
            XCTAssertFalse(KeyboardFeatureSettings.isDuoGridHeightsEffective(store: defaults, in: configuration))
        }
        XCTAssertNil(defaults.object(forKey: SharedKeys.keyboardDuoGridHeights), "reading must not store it")
    }

    /// Debug follows the switch; Release is off whatever is stored, and keeps what is stored.
    /// The key plane's switch does not turn the heights on, nor the reverse.
    func testDebugFollowsTheSwitchAndReleaseIsAlwaysOff() throws {
        let defaults = try scratchDefaults()
        KeyboardFeatureSettings(store: defaults, configuration: .debug).duoKeyPlane = true
        XCTAssertFalse(KeyboardFeatureSettings.isDuoGridHeightsEffective(store: defaults, in: .debug), "the plane's switch alone")

        KeyboardFeatureSettings(store: defaults, configuration: .debug).duoGridHeights = true
        XCTAssertTrue(KeyboardFeatureSettings.forKeyboard(store: defaults, configuration: .debug).isDuoGridHeightsEffective)
        XCTAssertFalse(KeyboardFeatureSettings.forKeyboard(store: defaults, configuration: .release).isDuoGridHeightsEffective)
        XCTAssertTrue(KeyboardFeatureSettings.isDuoGridHeightsEffective(store: defaults, in: .debug))
        XCTAssertFalse(KeyboardFeatureSettings.isDuoGridHeightsEffective(store: defaults, in: .release))
        XCTAssertEqual(defaults.object(forKey: SharedKeys.keyboardDuoGridHeights) as? Bool, true)

        KeyboardFeatureSettings(store: defaults, configuration: .debug).duoKeyPlane = false
        XCTAssertTrue(KeyboardFeatureSettings.isDuoGridHeightsEffective(store: defaults, in: .debug), "independent of the plane")

        KeyboardFeatureSettings(store: defaults, configuration: .debug).duoGridHeights = false
        XCTAssertFalse(KeyboardFeatureSettings.isDuoGridHeightsEffective(store: defaults, in: .debug))
        defaults.removeObject(forKey: SharedKeys.keyboardDuoGridHeights)
        XCTAssertFalse(KeyboardFeatureSettings.isDuoGridHeightsEffective(store: defaults, in: .debug), "absent is off")
    }

    /// The keyboard's static check does not even touch the store in Release.
    func testTheKeyboardsCheckReadsNothingInRelease() throws {
        let defaults = try scratchDefaults()
        defaults.set(true, forKey: SharedKeys.keyboardDuoGridHeights)
        var touched = false
        let store: () -> UserDefaults = { touched = true; return defaults }
        XCTAssertFalse(KeyboardFeatureSettings.isDuoGridHeightsEffective(store: store(), in: .release))
        XCTAssertFalse(touched)
        XCTAssertTrue(KeyboardFeatureSettings.isDuoGridHeightsEffective(store: store(), in: .debug))
        XCTAssertTrue(touched)
    }
}
