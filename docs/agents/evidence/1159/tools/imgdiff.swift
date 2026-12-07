// imgdiff <a.png> <b.png> [yFromPt scale]: counts pixels that differ between two screenshots
// (any channel > 8), below yFromPt if given, and prints their bounding box in points.
import Foundation
import CoreGraphics
import ImageIO
func load(_ p: String) -> (Int, Int, [UInt8]) {
    let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: p) as CFURL, nil)!
    let img = CGImageSourceCreateImageAtIndex(src, 0, nil)!
    let w = img.width, h = img.height
    var px = [UInt8](repeating: 0, count: w * h * 4)
    let ctx = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
    return (w, h, px)
}
let a = CommandLine.arguments
let (w1, h1, p1) = load(a[1]); let (w2, h2, p2) = load(a[2])
guard w1 == w2, h1 == h2 else { print("SIZE DIFFERS \(w1)x\(h1) vs \(w2)x\(h2)"); exit(1) }
let scale = a.count > 4 ? Double(a[4])! : 1
let y0 = a.count > 3 ? Int(Double(a[3])! * scale) : 0
var n = 0, minX = w1, minY = h1, maxX = -1, maxY = -1
for y in y0..<h1 { for x in 0..<w1 {
    let i = (y * w1 + x) * 4
    if abs(Int(p1[i]) - Int(p2[i])) > 8 || abs(Int(p1[i+1]) - Int(p2[i+1])) > 8 || abs(Int(p1[i+2]) - Int(p2[i+2])) > 8 {
        n += 1; minX = min(minX, x); minY = min(minY, y); maxX = max(maxX, x); maxY = max(maxY, y)
    }
} }
let total = w1 * (h1 - y0)
if n == 0 { print("identical: 0 of \(total) px differ (\(w1)x\(h1), from y \(y0) px)") }
else { print("DIFFER: \(n) of \(total) px, box x \(Double(minX)/scale)-\(Double(maxX+1)/scale) y \(Double(minY)/scale)-\(Double(maxY+1)/scale) pt") }
