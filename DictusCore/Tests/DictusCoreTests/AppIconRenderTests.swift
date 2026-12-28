// DictusCore/Tests/DictusCoreTests/AppIconRenderTests.swift
// Renders the app icon colours (#1235) from `DictusLogoGeometry` and `AppIconColor`,
// and checks the committed PNGs against the render.
//
// Regenerate the PNGs after a change to the colours or the geometry:
//
//     cd DictusCore && DICTUS_RENDER_APP_ICONS=1 swift test --filter AppIconRenderTests
//
// The run writes `DictusApp/Assets.xcassets/AppIcon-<Colour>.appiconset/` (three PNGs and
// `Contents.json` each), then compares them as any run does.
import CoreGraphics
import Foundation
import ImageIO
import XCTest
@testable import DictusCore

final class AppIconRenderTests: XCTestCase {

    /// The three Home Screen appearances an icon set carries.
    enum Variant: CaseIterable {
        case light, dark, tinted

        /// File suffix, the brand set's convention (`AppIcon-1024-dark.png`).
        var suffix: String {
            switch self {
            case .light: return ""
            case .dark: return "-dark"
            case .tinted: return "-tinted"
            }
        }
    }

    private static let side = 1024

    private static var repositoryRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // DictusCoreTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // DictusCore
            .deletingLastPathComponent()
    }

    private static var assetCatalog: URL {
        repositoryRoot.appendingPathComponent("DictusApp/Assets.xcassets")
    }

    private static func pngURL(set: String, variant: Variant) -> URL {
        assetCatalog.appendingPathComponent("\(set).appiconset/\(set)-1024\(variant.suffix).png")
    }

    // MARK: - Tests

    /// The renderer is trusted only because, given the brand colours, it draws the brand
    /// icon that ships today (rendered from `assets/brand/*.svg`, not by this code).
    func testTheRendererDrawsTheShippedBrandIcon() throws {
        for variant in Variant.allCases {
            let shipped = try Self.pixels(of: Self.pngURL(set: "AppIcon", variant: variant))
            let rendered = try Self.pixels(of: try Self.render(.dictusBlue, variant))
            Self.assertClose(rendered, shipped, "brand \(variant)", edgeShare: 0.012)
        }
    }

    /// Every committed pastel icon is what the renderer draws today. Fails when the colours
    /// or the geometry changed without the PNGs being regenerated (see the file header).
    func testTheCommittedIconsMatchTheRenderer() throws {
        let regenerate = ProcessInfo.processInfo.environment["DICTUS_RENDER_APP_ICONS"] == "1"
        for icon in AppIconColor.allCases {
            guard let set = icon.alternateIconName else { continue }
            if regenerate { try Self.write(icon, set: set) }
            for variant in Variant.allCases {
                let url = Self.pngURL(set: set, variant: variant)
                XCTAssertTrue(FileManager.default.fileExists(atPath: url.path), "missing \(url.lastPathComponent)")
                let committed = try Self.pixels(of: url)
                let rendered = try Self.pixels(of: try Self.render(icon, variant))
                Self.assertClose(rendered, committed, "\(set) \(variant)", edgeShare: 0.001)
            }
        }
    }

    // MARK: - Drawing

    /// The icon of `icon` in `variant`, 1024 × 1024, opaque (App Store icons carry no
    /// alpha), sRGB. Drawn in the SVG's 80-unit space, as `assets/brand/appicon-dark.svg`:
    ///
    /// - light and dark: black canvas, the tile (corner radius 18) in its 135° gradient, the
    ///   rim stroke fading from half-opaque accent to clear, the three bars (side bars white at
    ///   45 % and 65 %, centre bar in the accent gradient). Dark repeats light, as the brand
    ///   set does: the tile is already dark (every colour since #1248).
    /// - tinted: three white bars on black, the same for every colour, because iOS draws the
    ///   tinted icon from its luminance in the user's tint.
    static func render(_ icon: AppIconColor, _ variant: Variant) throws -> CGImage {
        let space = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(
            data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
            space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ) else { throw RenderError.draw("bitmap context") }
        // SVG space: origin top-left, 80 units across.
        let scale = CGFloat(side) / DictusLogoGeometry.referenceTileSide
        context.translateBy(x: 0, y: CGFloat(side))
        context.scaleBy(x: scale, y: -scale)

        func color(_ rgb: UInt, _ alpha: CGFloat = 1) -> CGColor {
            CGColor(colorSpace: space, components: [
                CGFloat((rgb >> 16) & 0xFF) / 255, CGFloat((rgb >> 8) & 0xFF) / 255, CGFloat(rgb & 0xFF) / 255, alpha,
            ]) ?? CGColor(gray: 0, alpha: 1)
        }
        /// Fills the current clip with a linear gradient. Not `drawLinearGradient`: that one
        /// dithers, and the noise made each PNG twelve times the brand one's size.
        func fillGradient(_ from: (UInt, CGFloat), _ to: (UInt, CGFloat), start: CGPoint, end: CGPoint) throws {
            let image = try gradientImage(from: from, to: to, start: start, end: end, scale: scale, space: space)
            context.saveGState()
            // The image is drawn in an unflipped space; the clip stays where it was set.
            context.translateBy(x: 0, y: DictusLogoGeometry.referenceTileSide)
            context.scaleBy(x: 1, y: -1)
            context.draw(image, in: CGRect(x: 0, y: 0, width: DictusLogoGeometry.referenceTileSide, height: DictusLogoGeometry.referenceTileSide))
            context.restoreGState()
        }

        let tileSide = DictusLogoGeometry.referenceTileSide
        let corner = DictusLogoGeometry.referenceTileCornerRadius
        let tile = CGRect(x: 0, y: 0, width: tileSide, height: tileSide)
        let tilePath = CGPath(roundedRect: tile, cornerWidth: corner, cornerHeight: corner, transform: nil)
        let diagonal = (CGPoint(x: 0, y: 0), CGPoint(x: tileSide, y: tileSide))
        let colors = icon.colors

        context.setFillColor(color(0x000000))
        context.fill(tile)

        if variant != .tinted {
            context.saveGState()
            context.addPath(tilePath)
            context.clip()
            try fillGradient((colors.tileStart, 1), (colors.tileEnd, 1), start: diagonal.0, end: diagonal.1)
            context.restoreGState()

            context.saveGState()
            context.addPath(tilePath)
            context.setLineWidth(DictusLogoGeometry.referenceTileStrokeWidth)
            context.replacePathWithStrokedPath()
            context.clip()
            try fillGradient((colors.rim, 0.5), (colors.rim, 0), start: diagonal.0, end: diagonal.1)
            context.restoreGState()
        }

        // The bars, centred on the tile both ways, from the logo's ratios. The SVG puts each
        // bar's top on a whole unit, so the 27-unit bar sits at 26, half a unit above centre.
        let height = DictusLogoGeometry.referenceBarHeight
        let width = DictusLogoGeometry.barWidth(forHeight: height)
        let gap = DictusLogoGeometry.gap(forHeight: height)
        let left = (tileSide - DictusLogoGeometry.logoWidth(forHeight: height)) / 2
        let sideOpacities: [CGFloat] = [0.45, 1, 0.65]
        for (index, ratio) in DictusLogoGeometry.barHeightRatios.enumerated() {
            let barHeight = height * ratio
            let bar = CGRect(x: left + CGFloat(index) * (width + gap), y: ((tileSide - barHeight) / 2).rounded(.down), width: width, height: barHeight)
            context.saveGState()
            context.addPath(CGPath(roundedRect: bar, cornerWidth: width / 2, cornerHeight: width / 2, transform: nil))
            context.clip()
            if variant == .tinted {
                context.setFillColor(color(0xFFFFFF))
                context.fill(bar)
            } else if index == 1 {
                // The SVG's gradient runs from the bar's top-left to its bottom-right.
                try fillGradient((colors.barStart, 1), (colors.barEnd, 1),
                             start: CGPoint(x: bar.minX, y: bar.minY), end: CGPoint(x: bar.maxX, y: bar.maxY))
            } else {
                context.setFillColor(color(colors.sideBar, sideOpacities[index]))
                context.fill(bar)
            }
            context.restoreGState()
        }
        guard let image = context.makeImage() else { throw RenderError.draw("icon image") }
        return image
    }

    /// A `side` × `side` image of a linear gradient from `start` to `end` (SVG units, top-left
    /// origin), each pixel computed at its centre, interpolated in sRGB as `CGGradient` does,
    /// clamped beyond both ends.
    private static func gradientImage(
        from: (rgb: UInt, alpha: CGFloat), to: (rgb: UInt, alpha: CGFloat),
        start: CGPoint, end: CGPoint, scale: CGFloat, space: CGColorSpace
    ) throws -> CGImage {
        func channels(_ rgb: UInt) -> [CGFloat] {
            [CGFloat((rgb >> 16) & 0xFF), CGFloat((rgb >> 8) & 0xFF), CGFloat(rgb & 0xFF)]
        }
        let a = channels(from.rgb), b = channels(to.rgb)
        let axis = CGPoint(x: end.x - start.x, y: end.y - start.y)
        let length = axis.x * axis.x + axis.y * axis.y
        // One colour per step of t: 4096 steps are finer than an 8-bit channel can show.
        let steps = 4096
        var palette = [UInt32](repeating: 0, count: steps + 1)
        for step in 0...steps {
            let t = CGFloat(step) / CGFloat(steps)
            let alpha = from.alpha + (to.alpha - from.alpha) * t
            // Premultiplied, as the image's alpha info says. Bytes in memory: R, G, B, A.
            let rgb = (0..<3).map { UInt32((a[$0] + (b[$0] - a[$0]) * t) * alpha + 0.5) }
            palette[step] = rgb[0] | rgb[1] << 8 | rgb[2] << 16 | UInt32(alpha * 255 + 0.5) << 24
        }
        // Each column's share of the projection, the same on every row.
        let across = (0..<side).map { ((CGFloat($0) + 0.5) / scale - start.x) * axis.x }
        var pixels = [UInt32](repeating: 0, count: side * side)
        // `while` and raw buffers: `swift test` builds without optimisation, where a `for` over a
        // range and an array subscript cost several calls each, a million times per image.
        pixels.withUnsafeMutableBufferPointer { buffer in
            palette.withUnsafeBufferPointer { palette in
                across.withUnsafeBufferPointer { across in
                    let last = CGFloat(steps), width = side
                    var index = 0
                    var row = 0
                    while row < width {
                        let down = ((CGFloat(row) + 0.5) / scale - start.y) * axis.y
                        var column = 0
                        while column < width {
                            var t = (across[column] + down) / length
                            if t < 0 { t = 0 } else if t > 1 { t = 1 }
                            buffer[index] = palette[Int(t * last + 0.5)]
                            index += 1
                            column += 1
                        }
                        row += 1
                    }
                }
            }
        }
        let bytes = pixels.withUnsafeBytes { Data($0) }
        guard let provider = CGDataProvider(data: bytes as CFData),
              let image = CGImage(width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: side * 4, space: space,
                                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                                  provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
        else { throw RenderError.draw("gradient image") }
        return image
    }

    // MARK: - Files

    private static func write(_ icon: AppIconColor, set: String) throws {
        let folder = assetCatalog.appendingPathComponent("\(set).appiconset")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for variant in Variant.allCases {
            let url = pngURL(set: set, variant: variant)
            guard let destination = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil) else {
                throw RenderError.write(url)
            }
            CGImageDestinationAddImage(destination, try render(icon, variant), nil)
            guard CGImageDestinationFinalize(destination) else { throw RenderError.write(url) }
        }
        try contentsJSON(set: set).write(to: folder.appendingPathComponent("Contents.json"), atomically: true, encoding: .utf8)
    }

    /// The brand set's `Contents.json` with this set's file names.
    private static func contentsJSON(set: String) -> String {
        func image(_ variant: Variant) -> String {
            let appearance: String
            switch variant {
            case .light: appearance = ""
            case .dark, .tinted:
                let value = variant == .dark ? "dark" : "tinted"
                appearance = """
                      "appearances" : [
                        {
                          "appearance" : "luminosity",
                          "value" : "\(value)"
                        }
                      ],

                """
            }
            return """
                {
            \(appearance)      "filename" : "\(set)-1024\(variant.suffix).png",
                  "idiom" : "universal",
                  "platform" : "ios",
                  "size" : "1024x1024"
                }
            """
        }
        return """
        {
          "images" : [
        \(Variant.allCases.map(image).joined(separator: ",\n"))
          ],
          "info" : {
            "author" : "xcode",
            "version" : 1
          }
        }

        """
    }

    enum RenderError: Error {
        case draw(String)
        case read(URL)
        case write(URL)
    }

    // MARK: - Comparing

    /// RGBA8 sRGB pixels of an image, whatever its encoding.
    private static func pixels(of image: CGImage) throws -> [UInt8] {
        var buffer = [UInt8](repeating: 0, count: side * side * 4)
        let space = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        buffer.withUnsafeMutableBytes { raw in
            let context = CGContext(data: raw.baseAddress, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
                                    space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
            context?.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
        }
        return buffer
    }

    private static func pixels(of url: URL) throws -> [UInt8] {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { throw RenderError.read(url) }
        XCTAssertEqual(image.width, side, url.lastPathComponent)
        XCTAssertFalse([.first, .last, .premultipliedFirst, .premultipliedLast].contains(image.alphaInfo),
                       "\(url.lastPathComponent) carries an alpha channel")
        return try pixels(of: image)
    }

    /// Close enough to be the same icon: the mean channel difference under 1 (of 255), and
    /// under `edgeShare` of the pixels off by more than 24.
    ///
    /// Against the brand icon, rendered from the SVG by another rasterizer, 0.80 % of the
    /// pixels are that far, every one on the anti-aliased edge of a bar or of the rim
    /// (measured 2026-12-12), hence 1.2 % there. That margin would let a half-unit bar shift
    /// through (0.94 %), so the committed icons, drawn by this same renderer, get 0.1 %.
    private static func assertClose(_ a: [UInt8], _ b: [UInt8], _ label: String, edgeShare: Double, file: StaticString = #filePath, line: UInt = #line) {
        var total = 0
        var far = 0
        XCTAssertEqual(a.count, b.count, label, file: file, line: line)
        // Equal bytes have no difference to add up. Otherwise `while` and raw buffers, as in
        // `gradientImage`: every pixel is compared either way.
        if a != b {
            a.withUnsafeBufferPointer { a in
                b.withUnsafeBufferPointer { b in
                    let count = min(a.count, b.count)
                    var pixel = 0
                    while pixel < count {
                        var worst = 0
                        var channel = pixel
                        while channel < pixel + 3 {
                            var delta = Int(a[channel]) - Int(b[channel])
                            if delta < 0 { delta = -delta }
                            total += delta
                            if delta > worst { worst = delta }
                            channel += 1
                        }
                        if worst > 24 { far += 1 }
                        pixel += 4
                    }
                }
            }
        }
        let mean = Double(total) / Double(side * side * 3)
        let farShare = Double(far) / Double(side * side)
        XCTAssertLessThan(mean, 1, "\(label): mean channel difference \(mean)", file: file, line: line)
        XCTAssertLessThan(farShare, edgeShare, "\(label): \(farShare * 100) % of the pixels differ by more than 24", file: file, line: line)
    }
}
