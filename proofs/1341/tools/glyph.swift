// glyph: ink box of the dark glyph inside a keycap (grey flick hints ignored), and the cap's corner.
// usage: glyph <png> <scale> <x> <y> <w> <h>   (the keycap, in points)
import Foundation
import CoreGraphics
import ImageIO
let a = CommandLine.arguments
let img = CGImageSourceCreateImageAtIndex(CGImageSourceCreateWithURL(URL(fileURLWithPath: a[1]) as CFURL, nil)!, 0, nil)!
let s = Double(a[2])!, v = a[3...6].map { Int((Double($0)! * s).rounded()) }
let w = img.width, h = img.height
var px = [UInt8](repeating: 0, count: w * h * 4)
CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(),
          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
func l(_ x: Int, _ y: Int) -> Int { let i = (y * w + x) * 4; return (Int(px[i]) + Int(px[i + 1]) + Int(px[i + 2])) / 3 }
var x0 = Int.max, x1 = -1, y0 = Int.max, y1 = -1
for y in (v[1] + 4)..<(v[1] + v[3] - 4) { for x in (v[0] + 4)..<(v[0] + v[2] - 4) where l(x, y) < 110 {
    x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y) } }
var r = 0; while r < v[2] / 2, l(v[0] + r, v[1]) < 250 { r += 1 }
func f(_ i: Int) -> String { String(format: "%.1f", Double(i) / s) }
print("ink w \(f(x1 - x0 + 1)) h \(f(y1 - y0 + 1)) centre dx \(f((x0 + x1) / 2 - v[0] - v[2] / 2)) dy \(f((y0 + y1) / 2 - v[1] - v[3] / 2)) | corner \(f(r))")
