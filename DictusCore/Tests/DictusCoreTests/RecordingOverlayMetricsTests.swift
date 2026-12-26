// DictusCore/Tests/DictusCoreTests/RecordingOverlayMetricsTests.swift
// The keyboard recording overlay's metrics (#1320, K6b): the iPhone and floating iPad
// layout pinned to today's values, ✕ and ✓ pinned to ☰ and the mic (#1337), and the docked
// iPad panel spread across the keyboard at the toolbar's margins, on mini, 11" and 13" in
// both orientations.
import CoreGraphics
import XCTest
@testable import DictusCore

final class RecordingOverlayMetricsTests: XCTestCase {

    private let accuracy: CGFloat = 0.001

    // Known iPad screen sizes (pt, upright), matching PadKeyboardGeometryTests.
    private let padScreens: [(String, CGSize)] = [
        ("mini 6", CGSize(width: 744, height: 1133)),
        ("mini A20", CGSize(width: 756, height: 1158)),
        ("iPad 10 / Air 11", CGSize(width: 820, height: 1180)),
        ("Pro 11", CGSize(width: 834, height: 1194)),
        ("Air 13", CGSize(width: 1024, height: 1366)),
        ("Pro 13", CGSize(width: 1032, height: 1376))
    ]

    private func device(_ identifier: String) -> DeviceCapabilities {
        DeviceCapabilities(
            physicalMemoryGB: 8,
            availableMemoryMB: 0,
            deviceModelIdentifier: identifier,
            thermalState: .nominal
        )
    }

    // MARK: - iPhone & floating iPad: unchanged byte-for-byte

    func testPhoneOverlayMatchesTodaysConstants() {
        let phone = RecordingOverlayMetrics.phone
        XCTAssertFalse(phone.isDockedPad)
        XCTAssertEqual(phone.pill, .phone)
        XCTAssertEqual(phone.pill.width, 56)
        XCTAssertEqual(phone.pill.height, 36)
        XCTAssertEqual(phone.pillGlyphSize, 18)
        XCTAssertEqual(phone.topBarTopPadding, 10)
        XCTAssertEqual(phone.topBarBottomPadding, 6)
        XCTAssertEqual(phone.topBarLeadingPadding, 12)
        XCTAssertEqual(phone.topBarTrailingPadding, 17)
        XCTAssertEqual(phone.waveformHorizontalPadding, 2)
        XCTAssertEqual(phone.waveformMaxHeight, 120)
        XCTAssertEqual(phone.badgeIconSize, 12)
        XCTAssertEqual(phone.badgeTextSize, 14)
        XCTAssertEqual(phone.badgeHorizontalPadding, 12)
        XCTAssertEqual(phone.badgeHeight, 28)
        XCTAssertEqual(phone.badgeVerticalOffset, 2, accuracy: accuracy)
        XCTAssertEqual(phone.timerFontSize, 20)
        XCTAssertFalse(phone.reservesRenderedTimerLineHeight)
        XCTAssertEqual(phone.topBarHeight, KeyboardToolbarMetrics.barHeight, accuracy: accuracy)
    }

    func testPhoneWaveformKeepsOneBarPerLevelAcrossTheWidth() {
        for width: CGFloat in [320, 375, 393, 430, 932] {
            let layout = RecordingOverlayMetrics.phone.layout(for: width)
            XCTAssertEqual(layout.waveformBarCount, 30)
            XCTAssertEqual(layout.waveformBarSpacing, 2)
            XCTAssertEqual(layout.waveformWidth, width - 4, accuracy: accuracy)
        }
    }

    func testIPhoneAlwaysResolvesToPhoneEvenInLandscapeAboveFloatingLimit() {
        let iphone = device("iPhone16,2")
        let portrait = RecordingOverlayMetrics.resolve(
            device: iphone, screen: CGSize(width: 430, height: 932), keyboardWidth: 430
        )
        let landscape = RecordingOverlayMetrics.resolve(
            device: iphone, screen: CGSize(width: 932, height: 430), keyboardWidth: 932
        )
        XCTAssertEqual(portrait, .phone)
        XCTAssertEqual(landscape, .phone)
    }

    func testFloatingIPadUnder500PointsKeepsPhoneLayout() {
        let pad = device("iPad17,4")
        for (name, screen) in padScreens {
            for reported in [screen, CGSize(width: screen.height, height: screen.width)] {
                for width: CGFloat in [0, -1, 320, 499.5] {
                    let resolved = RecordingOverlayMetrics.resolve(
                        device: pad, screen: reported, keyboardWidth: width
                    )
                    XCTAssertEqual(resolved, .phone, "\(name) width=\(width)")
                }
            }
        }
        XCTAssertEqual(RecordingOverlayMetrics.forPose(.floating), .phone)
        XCTAssertEqual(RecordingOverlayMetrics.forPose(nil), .phone)
    }

    // MARK: - Same pills as the bar at rest (#1337)

    /// ✕ and ✓ take the places of ☰ and the mic: same width, same height (so the same capsule
    /// radius), same distance from the top of the 52 pt bar, whatever the device and the pose.
    func testCancelAndValidateMatchTheRestingBarPillsInEveryPose() {
        let iphone = device("iPhone16,2")
        let pad = device("iPad17,4")
        assertSamePills(iphone, CGSize(width: 430, height: 932), keyboardWidth: 430, "iPhone upright")
        assertSamePills(iphone, CGSize(width: 932, height: 430), keyboardWidth: 932, "iPhone turned")
        for (name, screen) in padScreens {
            let turned = CGSize(width: screen.height, height: screen.width)
            assertSamePills(pad, screen, keyboardWidth: screen.width, "\(name) upright")
            assertSamePills(pad, turned, keyboardWidth: turned.width, "\(name) turned")
            assertSamePills(pad, screen, keyboardWidth: 320, "\(name) floating")
        }
    }

    private func assertSamePills(
        _ device: DeviceCapabilities, _ screen: CGSize, keyboardWidth: CGFloat, _ name: String
    ) {
        let bar = KeyboardToolbarMetrics.resolve(device: device, screen: screen, keyboardWidth: keyboardWidth)
        let overlay = RecordingOverlayMetrics.resolve(device: device, screen: screen, keyboardWidth: keyboardWidth)
        XCTAssertEqual(overlay.pill, bar.pill, name)
        XCTAssertEqual(overlay.pill.height, bar.controlHeight, name)
        XCTAssertEqual(
            overlay.topBarTopPadding, bar.topPadding + bar.controlClearance, accuracy: accuracy, name
        )
    }

    // MARK: - Docked iPad: the whole width, at the toolbar's margins

    /// Every docked pose: (name, screen as the iPad is held, resolved metrics).
    private func forEachDockedPose(_ body: (String, CGSize, RecordingOverlayMetrics, RecordingOverlayLayout) -> Void) {
        for (name, upright) in padScreens + [("Pro 11 1st gen", CGSize(width: 834, height: 1194))] {
            for screen in [upright, CGSize(width: upright.height, height: upright.width)] {
                let resolved = RecordingOverlayMetrics.resolveLayout(
                    device: device("iPad16,9"), screen: screen, keyboardWidth: screen.width
                )
                body("\(name) \(Int(screen.width)) pt", screen, resolved.metrics, resolved.layout)
            }
        }
    }

    func testPadOverlayReusesK6aPillAndKeepsFiftyTwoPointBar() {
        let pad = RecordingOverlayMetrics.pad(.elevenInch, .portrait)
        XCTAssertTrue(pad.isDockedPad)
        XCTAssertEqual(pad.pill, .pad)
        XCTAssertEqual(pad.pill.width, 72)
        XCTAssertEqual(pad.pill.height, 46)
        XCTAssertEqual(pad.pillGlyphSize, 22)
        XCTAssertEqual(pad.topBarTopPadding, 3)
        XCTAssertEqual(pad.topBarBottomPadding, 3)
        XCTAssertEqual(pad.waveformMaxHeight, 144)
        XCTAssertEqual(pad.badgeIconSize, 15)
        XCTAssertEqual(pad.badgeTextSize, 17)
        XCTAssertEqual(pad.badgeHorizontalPadding, 15)
        XCTAssertEqual(pad.badgeHeight, 36)
        XCTAssertEqual(pad.badgeVerticalOffset, 0, accuracy: accuracy)
        XCTAssertEqual(pad.timerFontSize, 24)
        XCTAssertTrue(pad.reservesRenderedTimerLineHeight)
        XCTAssertEqual(pad.topBarHeight, KeyboardToolbarMetrics.barHeight, accuracy: accuracy)
        // Top padding matches K6a toolbar's control clearance so pills never jump vertically.
        XCTAssertEqual(
            pad.topBarTopPadding,
            KeyboardToolbarMetrics.pad(.elevenInch, .portrait).controlClearance,
            accuracy: accuracy
        )
    }

    func testDockedPillsAndWaveformSitAtTheToolbarsMargins() {
        forEachDockedPose { name, screen, metrics, layout in
            let toolbar = KeyboardToolbarMetrics.resolve(
                device: device("iPad16,9"), screen: screen, keyboardWidth: screen.width
            )
            XCTAssertTrue(metrics.isDockedPad, name)
            XCTAssertEqual(metrics.topBarLeadingPadding, toolbar.sideMargin, name)
            XCTAssertEqual(metrics.topBarTrailingPadding, toolbar.sideMargin, name)
            XCTAssertEqual(metrics.pill, toolbar.pill, name)
            XCTAssertEqual(layout.waveformWidth, screen.width - 2 * toolbar.sideMargin, accuracy: accuracy, name)
            // The regression Pierre saw: a panel on under half of the keyboard.
            XCTAssertGreaterThan(layout.waveformWidth / screen.width, 0.95, name)
        }
    }

    func testDockedWaveformKeepsSlimBarsThatFillItsWidthExactly() {
        forEachDockedPose { name, _, _, layout in
            XCTAssertEqual(layout.waveformBarWidth, 15, accuracy: 0.5, name)
            let bars = CGFloat(layout.waveformBarCount)
            XCTAssertEqual(
                bars * layout.waveformBarWidth + (bars - 1) * layout.waveformBarSpacing,
                layout.waveformWidth, accuracy: accuracy, name
            )
        }
    }

    func testFloatingThresholdBoundary() {
        let pad = device("iPad19,2")
        let screen = CGSize(width: 756, height: 1158)
        XCTAssertEqual(RecordingOverlayMetrics.resolve(device: pad, screen: screen, keyboardWidth: 499.5), .phone)
        XCTAssertTrue(RecordingOverlayMetrics.resolve(device: pad, screen: screen, keyboardWidth: 500).isDockedPad)
    }

    func testDockingRotatingFloatingAndRedockingLifecycleOnIPad() {
        let pad = device("iPad17,4")
        let portrait = CGSize(width: 1032, height: 1376)
        let landscape = CGSize(width: 1376, height: 1032)
        func resolve(_ screen: CGSize, width: CGFloat) -> RecordingOverlayMetrics {
            .resolve(device: pad, screen: screen, keyboardWidth: width)
        }
        XCTAssertEqual(resolve(portrait, width: 0), .phone)
        XCTAssertEqual(resolve(portrait, width: 1032), .pad(.thirteenInch, .portrait))
        XCTAssertEqual(resolve(landscape, width: 1376), .pad(.thirteenInch, .landscape))
        XCTAssertEqual(resolve(landscape, width: 320), .phone)
        XCTAssertEqual(resolve(landscape, width: 1376), .pad(.thirteenInch, .landscape))
    }

    // MARK: - Reading 30 levels with more bars

    func testOneBarPerLevelReadsTheLevelsUntouched() {
        let levels: [Float] = (0..<30).map { Float($0 * $0) / 900 }
        for index in 0..<30 {
            XCTAssertEqual(RecordingOverlayLayout.level(ofBar: index, barCount: 30) { levels[$0] }, levels[index])
        }
    }

    func testMoreBarsBlendNeighbouringLevelsAndKeepTheEnds() {
        for count in [44, 59, 70, 81] {
            var asked = Set<Int>()
            let drawn = (0..<count).map { bar in
                RecordingOverlayLayout.level(ofBar: bar, barCount: count) { asked.insert($0); return Float($0) }
            }
            XCTAssertEqual(asked, Set(0..<30), "every level is drawn, none outside")
            XCTAssertEqual(drawn.first, 0)
            XCTAssertEqual(drawn.last ?? -1, 29, accuracy: 0.001)
            // On a ramp, each bar is exactly its own position.
            for (bar, value) in drawn.enumerated() {
                XCTAssertEqual(value, Float(bar) * 29 / Float(count - 1), accuracy: 0.001)
            }
        }
    }

    // MARK: - Height: the shortest docked panel

    /// Line heights in pt of the footer's two rows.
    private struct FooterRows {
        let timer: CGFloat
        let caption: CGFloat
        static let defaultSize = FooterRows(timer: 29, caption: 15)
        /// About the largest accessibility text size.
        static let largest = FooterRows(timer: 90, caption: 52)
    }

    private func usedHeight(_ metrics: RecordingOverlayMetrics, panel: CGFloat, rows: FooterRows) -> CGFloat {
        metrics.topBarHeight
            + metrics.waveformHeight(panelHeight: panel, timerLineHeight: rows.timer, captionLineHeight: rows.caption)
            + 2 * RecordingOverlayMetrics.waveformVerticalSpacing
            + rows.timer + RecordingOverlayMetrics.timerBottomPadding
            + rows.caption + RecordingOverlayMetrics.captionBottomPadding
    }

    func testDockedOverlayFitsTheShortestPanel() {
        // Below every docked height since K3 (336 pt and up): 254 pt was an iPad Air 11" turned
        // in an iPhone-only app before it, and stays as the margin the panel must survive.
        let metrics = RecordingOverlayMetrics.resolve(
            device: device("iPad16,9"), screen: CGSize(width: 1180, height: 820), keyboardWidth: 1180
        )
        XCTAssertEqual(metrics, .pad(.elevenInch, .landscape))
        for rows in [FooterRows.defaultSize, .largest] {
            XCTAssertLessThanOrEqual(usedHeight(metrics, panel: 254, rows: rows), 254)
        }
        // The full 144 pt would not fit beside both rows, and the capped one is still a waveform.
        XCTAssertEqual(metrics.waveformHeight(panelHeight: 254, timerLineHeight: 29, captionLineHeight: 15), 130, accuracy: accuracy)
        XCTAssertGreaterThan(metrics.waveformHeight(panelHeight: 254, timerLineHeight: 90, captionLineHeight: 52), 0)
    }

    func testDockedWaveformKeepsItsFullHeightWhenThePanelAllowsIt() {
        // 268 is the first height with room for it; 310 and up are heights the iPads really give.
        for panel: CGFloat in [268, 310, 324, 366, 450, 528] {
            XCTAssertEqual(
                RecordingOverlayMetrics.pad(.elevenInch, .landscape).waveformHeight(panelHeight: panel, timerLineHeight: 29, captionLineHeight: 15), 144
            )
        }
    }

    func testFirstFrameAtToolbarHeightDoesNotSquashTheWaveform() {
        for panel: CGFloat in [0, KeyboardToolbarMetrics.barHeight] {
            XCTAssertEqual(
                RecordingOverlayMetrics.pad(.elevenInch, .landscape).waveformHeight(panelHeight: panel, timerLineHeight: 29, captionLineHeight: 15), 144
            )
        }
    }

    /// Upright, the iPhone's waveform keeps the 120 pt it has always had.
    func testCompactWaveformKeepsItsFullHeightUpright() {
        for panel: CGFloat in [0, 52, 254, 268, 450] {
            XCTAssertEqual(
                RecordingOverlayMetrics.phone.waveformHeight(panelHeight: panel, timerLineHeight: 24, captionLineHeight: 15), 120
            )
        }
    }

    /// Turned, the panel is too short for 120 pt: overflowing it pushed ✕ and ✓ up (#1337).
    func testCompactOverlayFitsATurnedIPhone() {
        let rows = FooterRows(timer: 24, caption: 16)
        for panel: CGFloat in [200, 214, 222, 227, 230] {
            XCTAssertLessThanOrEqual(usedHeight(.phone, panel: panel, rows: rows), panel)
            XCTAssertGreaterThan(
                RecordingOverlayMetrics.phone.waveformHeight(panelHeight: panel, timerLineHeight: 24, captionLineHeight: 16), 0
            )
        }
    }
}
