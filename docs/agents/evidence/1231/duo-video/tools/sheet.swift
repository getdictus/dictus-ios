// sheet <out.png> <cols> <cellW> <png...>: a contact sheet, each image scaled into its cell, bottom-aligned.
import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
let a = CommandLine.arguments
let cols = Int(a[2])!, cellW = Double(a[3])!
let urls = a.dropFirst(4).map { URL(fileURLWithPath: $0) }
let imgs = urls.compactMap { CGImageSourceCreateWithURL($0 as CFURL, nil).flatMap { CGImageSourceCreateImageAtIndex($0, 0, nil) } }
let cellH = imgs.map { cellW * Double($0.height) / Double($0.width) }.max() ?? cellW
let rows = (imgs.count + cols - 1) / cols
let W = Int(cellW) * cols + 8 * (cols + 1), H = Int(cellH) * rows + 8 * (rows + 1)
let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
ctx.setFillColor(CGColor(red: 0.3, green: 0.3, blue: 0.3, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))
ctx.interpolationQuality = .high
for (i, img) in imgs.enumerated() {
    let r = i / cols, c = i % cols
    let h = cellW * Double(img.height) / Double(img.width)
    let x = 8 + Double(c) * (cellW + 8), yTop = 8 + Double(r) * (cellH + 8)
    ctx.draw(img, in: CGRect(x: x, y: Double(H) - yTop - cellH, width: cellW, height: h))
}
let dst = CGImageDestinationCreateWithURL(URL(fileURLWithPath: a[1]) as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dst, ctx.makeImage()!, nil); CGImageDestinationFinalize(dst)
