// stack: throwaway proof tool for #1181 K6a. Crops a horizontal band from each screenshot and
// stacks the bands vertically, 6 px of grey between them, into one PNG.
// usage: stack <out.png> <scale> <png> <yTopPt> <heightPt> [<png> <yTopPt> <heightPt> ...]
import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let a = CommandLine.arguments
guard a.count >= 6, (a.count - 3) % 3 == 0, let scale = Double(a[2]) else { print("usage"); exit(1) }
var bands: [CGImage] = []
var i = 3
while i < a.count {
    guard let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: a[i]) as CFURL, nil),
          let img = CGImageSourceCreateImageAtIndex(src, 0, nil),
          let top = Double(a[i + 1]), let h = Double(a[i + 2]),
          let band = img.cropping(to: CGRect(x: 0, y: top * scale, width: Double(img.width), height: h * scale)) else {
        print("cannot read \(a[i])"); exit(2)
    }
    bands.append(band); i += 3
}
let gap = 6, w = bands.map(\.width).max() ?? 0, h = bands.map(\.height).reduce(0, +) + gap * (bands.count - 1)
guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                          space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { exit(3) }
ctx.setFillColor(CGColor(gray: 0.5, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
var y = h
for b in bands { y -= b.height; ctx.draw(b, in: CGRect(x: 0, y: y, width: b.width, height: b.height)); y -= gap }
guard let out = ctx.makeImage(), let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: a[1]) as CFURL, UTType.png.identifier as CFString, 1, nil) else { exit(4) }
CGImageDestinationAddImage(dest, out, nil); CGImageDestinationFinalize(dest)
