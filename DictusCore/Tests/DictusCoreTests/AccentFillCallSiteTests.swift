// DictusCore/Tests/DictusCoreTests/AccentFillCallSiteTests.swift
// Which accent token the filled graphics read, checked against their source (#1271).
//
// WHY the source and not the pixels: the palette's values were right and tested
// (`AccentPaletteTests`). What broke on build 72 was the call site: the waveforms read the
// text family, which is a Pro colour's near-black ink in light mode. The views are iOS-only
// and this suite runs on the Mac, so the call site is read, as in `CallGuardCallSiteTests`.
import XCTest
@testable import DictusCore

final class AccentFillCallSiteTests: XCTestCase {

    /// Files whose accent-coloured shapes are all fills: bars of a waveform, of the
    /// processing animation, of a drawn logo.
    private static let filledGraphics = [
        "DictusKeyboard/Views/KeyboardWaveformView.swift",
        "DictusCore/Sources/DictusCore/Design/BrandWaveform.swift",
        "DictusCore/Sources/DictusCore/Design/ProcessingAnimation.swift",
        "DictusApp/Onboarding/SmartModesScene.swift",
        "DictusApp/Onboarding/StopStandbyScene.swift"
    ]

    func testFilledGraphicsReadTheFillFamily() throws {
        for path in Self.filledGraphics {
            let code = try source(path)
            XCTAssertTrue(code.contains(".dictusAccentSurfaceGradientStart"), "\(path) draws no accent fill any more")
            XCTAssertFalse(code.contains(".dictusGradientStart"), "\(path) draws a fill with the text family")
            XCTAssertFalse(code.contains(".dictusGradientEnd"), "\(path) draws a fill with the text family")
        }
    }

    /// Blue draws the pixels it shipped with; every other colour draws one value in both
    /// modes, and never its ink.
    func testTheWaveformColourIsTheChosenColourInBothModes() {
        XCTAssertEqual(AccentPalette.blue.swatch(.light).surfaceGradientStart, 0x6BA3FF)
        for palette in AccentPalette.allCases {
            let light = palette.swatch(.light), dark = palette.swatch(.dark)
            XCTAssertEqual(light.surfaceGradientStart, dark.surfaceGradientStart, "\(palette)")
            XCTAssertNotEqual(light.surfaceGradientStart, light.onSurface, "\(palette)")
        }
    }

    /// The file's code, comment lines left out: a comment may name the token it avoids.
    private func source(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
            .split(separator: "\n")
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
    }
}
