// pixdiff: throwaway proof tool for #1181 K6a. Compares two screenshots pixel for pixel from a
// point row down to the bottom (the keyboard), and prints how many pixels differ and their box.
// usage: pixdiff <a.png> <b.png> <scale> <yTopPt>
import Foundation
import CoreGraphics
import ImageIO

func load(_ path: String) -> (Int, Int, [UInt8]) {
    guard let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
          let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else { print("cannot read \(path)"); exit(1) }
    let w = img.width, h = img.height
    var px = [UInt8](repeating: 0, count: w * h * 4)
    let ctx = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    ctx?.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
    return (w, h, px)
}
let a = CommandLine.arguments
guard a.count == 5, let scale = Double(a[3]), let top = Double(a[4]) else { print("usage: pixdiff a b scale yTopPt"); exit(1) }
let (w1, h1, p1) = load(a[1]), (w2, h2, p2) = load(a[2])
guard w1 == w2, h1 == h2 else { print("size differs: \(w1)x\(h1) vs \(w2)x\(h2)"); exit(2) }
let y0 = Int(top * scale)
var n = 0, x0 = Int.max, x1 = -1, ya = Int.max, yb = -1
for y in y0..<h1 { for x in 0..<w1 {
    let i = (y * w1 + x) * 4
    if p1[i] != p2[i] || p1[i + 1] != p2[i + 1] || p1[i + 2] != p2[i + 2] {
        n += 1; x0 = min(x0, x); x1 = max(x1, x); ya = min(ya, y); yb = max(yb, y)
    }
} }
let total = (h1 - y0) * w1
if n == 0 { print("identical: 0 of \(total) px differ (y \(top) pt to bottom)") }
else { print("DIFFER: \(n) of \(total) px, box x \(Double(x0) / scale)-\(Double(x1 + 1) / scale) y \(Double(ya) / scale)-\(Double(yb + 1) / scale) pt") }
