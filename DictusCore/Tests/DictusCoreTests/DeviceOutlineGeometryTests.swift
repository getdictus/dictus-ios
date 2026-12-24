// DictusCore/Tests/DictusCoreTests/DeviceOutlineGeometryTests.swift
// The swipe-back screen's drawn device, from the windows measured in the iPad design
// study (#1185, docs/ipad/783-ipad-design-study.md « Swipe-back screen »).
import CoreGraphics
import XCTest
@testable import DictusCore

final class DeviceOutlineGeometryTests: XCTestCase {

    // MARK: - Measured windows (iOS 27.2 simulators, proofs/1187/measures/probe.jsonl)

    private let iPhone17Pro = WindowShape(
        size: CGSize(width: 402, height: 874),
        safeArea: .init(top: 62, bottom: 34),
        cornerRadii: .init(all: 62)
    )

    private let iPadPro11Portrait = WindowShape(
        size: CGSize(width: 834, height: 1210),
        safeArea: .init(top: 32, bottom: 20),
        cornerRadii: .init(all: 30)
    )

    private let duoOpen = WindowShape(
        size: CGSize(width: 951, height: 669),
        safeArea: .init(bottom: 34, right: 84),
        cornerRadii: .init(all: 55)
    )

    private let duoClosed = WindowShape(
        size: CGSize(width: 466, height: 678),
        safeArea: .init(bottom: 34, right: 84),
        cornerRadii: .init(topLeft: 8, topRight: 59, bottomLeft: 8, bottomRight: 59),
        cameraHole: CGRect(x: 400, y: 29, width: 37, height: 37)
    )

    // MARK: - Camera

    func test_iPhone_drawsTheIslandCentredOnTheWindow() {
        let outline = DeviceOutline(window: iPhone17Pro)
        XCTAssertEqual(outline.camera, .island(CGRect(x: 139, y: 14, width: 124, height: 36)))
        XCTAssertNil(outline.column)
    }

    func test_iPadInPortrait_putsTheCameraOnTheLeftBezel() {
        XCTAssertEqual(DeviceOutline(window: iPadPro11Portrait).camera, .bezel(.left))
    }

    func test_iPadInLandscape_putsTheCameraOnTheTopBezel() {
        let landscape = WindowShape(
            size: CGSize(width: 1210, height: 834),
            safeArea: .init(top: 32, bottom: 20),
            cornerRadii: .init(all: 30)
        )
        XCTAssertEqual(DeviceOutline(window: landscape).camera, .bezel(.top))
    }

    func test_homeButtonWindow_putsTheCameraAboveTheScreen() {
        let homeButton = WindowShape(size: CGSize(width: 375, height: 667), safeArea: .init(top: 20))
        XCTAssertEqual(DeviceOutline(window: homeButton).camera, .bezel(.top))
    }

    func test_duoClosed_drawsTheReportedHole() {
        let outline = DeviceOutline(window: duoClosed)
        XCTAssertEqual(outline.camera, .hole(CGRect(x: 400, y: 29, width: 37, height: 37)))
    }

    func test_duoOpen_drawsNoCamera() {
        XCTAssertNil(DeviceOutline(window: duoOpen).camera)
    }

    // MARK: - Column

    func test_duo_drawsTheSystemColumnOnTheRight() throws {
        let closed = try XCTUnwrap(DeviceOutline(window: duoClosed).column)
        XCTAssertEqual(closed.side, .right)
        XCTAssertEqual(closed.frame, CGRect(x: 382, y: 0, width: 84, height: 678))
        XCTAssertEqual(closed.contentTop, 66 + 12, "status items start under the camera")

        let open = try XCTUnwrap(DeviceOutline(window: duoOpen).column)
        XCTAssertEqual(open.frame, CGRect(x: 867, y: 0, width: 84, height: 669))
        XCTAssertEqual(open.contentTop, 0 + 12)
    }

    func test_columnOnTheLeft_whenTheLeftInsetIsTheWideOne() {
        let mirrored = WindowShape(size: CGSize(width: 466, height: 678), safeArea: .init(left: 84, bottom: 34))
        XCTAssertEqual(DeviceOutline(window: mirrored).column?.side, .left)
    }

    // MARK: - Corners

    func test_reportedCornersAreKeptPerCorner() {
        XCTAssertEqual(
            DeviceOutline(window: duoClosed).cornerRadii,
            .init(topLeft: 8, topRight: 59, bottomLeft: 8, bottomRight: 59)
        )
    }

    func test_withoutReportedCorners_estimatesFromTheShortSide() {
        let unreported = WindowShape(size: CGSize(width: 402, height: 874), safeArea: .init(top: 62, bottom: 34))
        XCTAssertEqual(DeviceOutline(window: unreported).cornerRadii.topLeft, 402 * 0.154, accuracy: 0.001)

        let homeButton = WindowShape(size: CGSize(width: 375, height: 667), safeArea: .init(top: 20))
        XCTAssertEqual(DeviceOutline(window: homeButton).cornerRadii, .init(all: 0))
    }

    /// #1327: the swipe-back screen drew a square rectangle on a cold start from the
    /// keyboard. Zero radii on a home-indicator screen are a reading taken too early.
    func test_zeroCornersOnAHomeIndicatorScreen_areEstimated_notDrawnSquare() {
        let early = WindowShape(
            size: CGSize(width: 430, height: 932), safeArea: .init(top: 59, bottom: 34),
            cornerRadii: .init(all: 0))
        XCTAssertEqual(DeviceOutline(window: early).cornerRadii.topLeft, 430 * 0.154, accuracy: 0.001)

        // A Home-button screen is square, and says so.
        let homeButton = WindowShape(
            size: CGSize(width: 375, height: 667), safeArea: .init(top: 20), cornerRadii: .init(all: 0))
        XCTAssertEqual(DeviceOutline(window: homeButton).cornerRadii, .init(all: 0))
    }

    func test_outlineIsConcentric_oneBezelOut() {
        let outline = DeviceOutline(window: duoClosed)
        let scale: CGFloat = 0.5
        let bezel = outline.bezel(at: scale)
        XCTAssertEqual(bezel, 466 * 0.018 * 0.5, accuracy: 0.001)
        XCTAssertEqual(outline.outlineRadii(at: scale).topLeft, 8 * 0.5 + bezel, accuracy: 0.001)
        XCTAssertEqual(outline.outlineRadii(at: scale).topRight, 59 * 0.5 + bezel, accuracy: 0.001)
    }

    // MARK: - Home indicator and swipe track

    func test_homeIndicatorIsCentredOnTheWindow_notTheSafeArea() throws {
        let indicator = try XCTUnwrap(DeviceOutline(window: duoClosed).homeIndicator)
        XCTAssertEqual(indicator.midX, 233, accuracy: 0.001)
        XCTAssertEqual(indicator.maxY, 678 - 8, accuracy: 0.001)
    }

    func test_noHomeIndicatorWithoutBottomInset_butTheTrackStays() {
        let homeButton = DeviceOutline(window: WindowShape(size: CGSize(width: 375, height: 667), safeArea: .init(top: 20)))
        XCTAssertNil(homeButton.homeIndicator)
        XCTAssertLessThan(homeButton.swipeTrackStart.x, homeButton.swipeTrackEnd.x)
    }

    func test_swipeTrackRunsAlongTheIndicator() throws {
        let outline = DeviceOutline(window: iPhone17Pro)
        let indicator = try XCTUnwrap(outline.homeIndicator)
        XCTAssertEqual(outline.swipeTrackStart, CGPoint(x: indicator.minX, y: indicator.midY))
        XCTAssertEqual(outline.swipeTrackEnd, CGPoint(x: indicator.maxX, y: indicator.midY))
    }

    // MARK: - Fitting

    func test_scaleFitsScreenAndOutlineInTheBox() {
        let outline = DeviceOutline(window: iPhone17Pro)
        let box = SwipeBackPageLayout.deviceBox(windowHeight: 874, isWide: false)
        let scale = outline.scale(fitting: box)
        let drawnHeight = 874 * scale + 2 * outline.bezel(at: scale)
        let drawnWidth = 402 * scale + 2 * outline.bezel(at: scale)
        XCTAssertEqual(drawnHeight, box.height, accuracy: 0.001, "a tall phone is limited by the height")
        XCTAssertLessThanOrEqual(drawnWidth, box.width)
    }

    func test_deviceBox_compactAndWide() {
        XCTAssertEqual(SwipeBackPageLayout.deviceBox(windowHeight: 1000, isWide: false), CGSize(width: 320, height: 520))
        XCTAssertEqual(SwipeBackPageLayout.deviceBox(windowHeight: 1000, isWide: true), CGSize(width: 560, height: 460))
    }

    func test_emptyWindowScalesToZero() {
        XCTAssertEqual(DeviceOutline(window: WindowShape(size: .zero, safeArea: .init())).scale(fitting: CGSize(width: 320, height: 400)), 0)
    }

    // MARK: - Page margin

    func test_pageMargin_keepsTheTextOffTheDuoColumn() {
        // 466 − 2 × 100 = 266 pt of text, ending 16 pt before the column (study, choice 12).
        XCTAssertEqual(SwipeBackPageLayout.sideMargin(safeArea: duoClosed.safeArea), 100)
        XCTAssertEqual(SwipeBackPageLayout.sideMargin(safeArea: iPhone17Pro.safeArea), 32)
    }
}
