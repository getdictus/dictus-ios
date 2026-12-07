// DictusCore/Tests/DictusCoreTests/KeyboardOrientationTests.swift
// The keyboard's landscape decision (#982).
import XCTest
@testable import DictusCore

final class KeyboardOrientationTests: XCTestCase {

    /// The iPhone Duo's cover panel, which `UIScreen.main` reports on both panels (#785).
    private let coverPanel = CGSize(width: 466, height: 678)
    /// An iPhone 17's screen, portrait and landscape.
    private let phonePortrait = CGSize(width: 402, height: 874)
    private let phoneLandscape = CGSize(width: 874, height: 402)

    // MARK: - The #982 case

    /// Inner panel in landscape: the scene says landscape while the screen is the
    /// portrait-shaped cover. Before #982 this read portrait and drew the number row.
    func testDuoInnerLandscapeFollowsTheScene() {
        let orientation = KeyboardOrientation.resolve(sceneIsLandscape: true, screenSize: coverPanel)
        XCTAssertEqual(orientation, KeyboardOrientation(isLandscape: true, source: .scene))
    }

    func testDuoInnerPortraitFollowsTheScene() {
        let orientation = KeyboardOrientation.resolve(sceneIsLandscape: false, screenSize: coverPanel)
        XCTAssertEqual(orientation, KeyboardOrientation(isLandscape: false, source: .scene))
    }

    /// The scene wins in the other direction too: it is the only signal that knows
    /// which panel the keyboard is on.
    func testSceneWinsOverALandscapeShapedScreen() {
        let orientation = KeyboardOrientation.resolve(sceneIsLandscape: false, screenSize: phoneLandscape)
        XCTAssertEqual(orientation, KeyboardOrientation(isLandscape: false, source: .scene))
    }

    // MARK: - An ordinary iPhone, where both signals agree

    func testPhoneAgreesInBothOrientations() {
        XCTAssertEqual(
            KeyboardOrientation.resolve(sceneIsLandscape: false, screenSize: phonePortrait).isLandscape,
            KeyboardOrientation.resolve(sceneIsLandscape: nil, screenSize: phonePortrait).isLandscape
        )
        XCTAssertEqual(
            KeyboardOrientation.resolve(sceneIsLandscape: true, screenSize: phoneLandscape).isLandscape,
            KeyboardOrientation.resolve(sceneIsLandscape: nil, screenSize: phoneLandscape).isLandscape
        )
    }

    // MARK: - No scene: exactly the pre-#982 reading

    func testWithoutASceneTheScreenDecides() {
        XCTAssertEqual(
            KeyboardOrientation.resolve(sceneIsLandscape: nil, screenSize: phonePortrait),
            KeyboardOrientation(isLandscape: false, source: .screen)
        )
        XCTAssertEqual(
            KeyboardOrientation.resolve(sceneIsLandscape: nil, screenSize: phoneLandscape),
            KeyboardOrientation(isLandscape: true, source: .screen)
        )
    }

    /// `UIScreen.isDeviceLandscape` used a strict `>`: a square screen is portrait.
    func testSquareScreenIsPortraitAsBefore() {
        let orientation = KeyboardOrientation.resolve(sceneIsLandscape: nil, screenSize: CGSize(width: 500, height: 500))
        XCTAssertFalse(orientation.isLandscape)
    }

    func testSourceRawValuesAreWhatTheLogPrints() {
        XCTAssertEqual(KeyboardOrientation.Source.scene.rawValue, "scene")
        XCTAssertEqual(KeyboardOrientation.Source.lastScene.rawValue, "lastScene")
        XCTAssertEqual(KeyboardOrientation.Source.screen.rawValue, "screen")
    }

    // MARK: - No scene after one was read: the last scene answer (#982, second half)

    /// The #982 reproduction on the Duo: open panel, tall → wide. `viewWillTransition`
    /// reads the scene (wide = landscape), then the re-presentation's `viewWillAppear`
    /// runs with no window. It must keep landscape, not read the portrait cover panel.
    func testDuoRepresentationAfterRotationKeepsTheSceneLandscape() {
        var memory = KeyboardOrientationMemory()
        XCTAssertEqual(
            memory.resolve(sceneIsLandscape: true, screenSize: coverPanel),
            KeyboardOrientation(isLandscape: true, source: .scene)
        )
        XCTAssertEqual(
            memory.resolve(sceneIsLandscape: nil, screenSize: coverPanel),
            KeyboardOrientation(isLandscape: true, source: .lastScene)
        )
    }

    /// The other way (wide → tall) was right by luck before: tall is portrait, like the cover.
    func testDuoRepresentationAfterRotationKeepsTheScenePortrait() {
        var memory = KeyboardOrientationMemory()
        _ = memory.resolve(sceneIsLandscape: false, screenSize: coverPanel)
        XCTAssertEqual(
            memory.resolve(sceneIsLandscape: nil, screenSize: CGSize(width: 678, height: 466)),
            KeyboardOrientation(isLandscape: false, source: .lastScene)
        )
    }

    /// Before any scene was read, the screen still decides: the first `viewDidLoad`.
    func testBeforeAnySceneTheScreenDecides() {
        var memory = KeyboardOrientationMemory()
        XCTAssertNil(memory.lastSceneIsLandscape)
        XCTAssertEqual(
            memory.resolve(sceneIsLandscape: nil, screenSize: phoneLandscape),
            KeyboardOrientation(isLandscape: true, source: .screen)
        )
        XCTAssertNil(memory.lastSceneIsLandscape, "a screen answer is not a scene answer")
    }

    /// The memory follows the newest scene answer, and the scene always wins over it.
    func testTheNewestSceneAnswerIsRemembered() {
        var memory = KeyboardOrientationMemory()
        _ = memory.resolve(sceneIsLandscape: true, screenSize: phonePortrait)
        _ = memory.resolve(sceneIsLandscape: false, screenSize: phonePortrait)
        XCTAssertEqual(memory.lastSceneIsLandscape, false)
        XCTAssertEqual(
            memory.resolve(sceneIsLandscape: true, screenSize: phonePortrait),
            KeyboardOrientation(isLandscape: true, source: .scene)
        )
        XCTAssertEqual(
            memory.resolve(sceneIsLandscape: nil, screenSize: phonePortrait),
            KeyboardOrientation(isLandscape: true, source: .lastScene)
        )
    }

    /// The pure function's order, without the memory: scene, then last scene, then screen.
    func testResolveOrder() {
        XCTAssertEqual(
            KeyboardOrientation.resolve(sceneIsLandscape: false, lastSceneIsLandscape: true, screenSize: phoneLandscape),
            KeyboardOrientation(isLandscape: false, source: .scene)
        )
        XCTAssertEqual(
            KeyboardOrientation.resolve(sceneIsLandscape: nil, lastSceneIsLandscape: false, screenSize: phoneLandscape),
            KeyboardOrientation(isLandscape: false, source: .lastScene)
        )
        XCTAssertEqual(
            KeyboardOrientation.resolve(sceneIsLandscape: nil, lastSceneIsLandscape: nil, screenSize: phoneLandscape),
            KeyboardOrientation(isLandscape: true, source: .screen)
        )
    }
}
