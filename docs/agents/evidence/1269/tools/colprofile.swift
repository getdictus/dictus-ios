// colprofile <png> <x_pt> <y0_pt> <y1_pt> [row|col]: luminance along a vertical line (col)
// or horizontal line (row, then x_pt is y and y0/y1 are x), per point (scale 3), as runs.
import Foundation
import ImageIO
import CoreGraphics
let a = CommandLine.arguments
let url = URL(fileURLWithPath: a[1]) as CFURL
guard let src = CGImageSourceCreateWithURL(url, nil), let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else { exit(1) }
let w = img.width, h = img.height
var buf = [UInt8](repeating: 0, count: w * h * 4)
let ctx = CGContext(data: &buf, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                    space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
let fixed = Double(a[2]) ?? 0, lo = Double(a[3]) ?? 0, hi = Double(a[4]) ?? 0
let horizontal = a.count > 5 && a[5] == "row"
var p = lo
while p <= hi {
    let px = Int(p * 3), fx = Int(fixed * 3)
    let x = horizontal ? px : fx, y = horizontal ? fx : px
    let i = (y * w + x) * 4; _ = h
    let l: Double = 0.299 * Double(buf[i]) + 0.587 * Double(buf[i + 1]) + 0.114 * Double(buf[i + 2])
    print(String(format: "%.2f\t%.0f", p, l))
    p += 1.0 / 3.0
}
