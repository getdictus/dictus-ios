// colscan <png> <scale> <xPt> <yTopPt> <yBottomPt> [bgXpt]: runs of pixels down one column that
// differ from the keyboard background (read at bgX on the same line): keycaps crossed at x.
import Foundation; import CoreGraphics; import ImageIO
let a = CommandLine.arguments
let s = CGImageSourceCreateWithURL(URL(fileURLWithPath: a[1]) as CFURL, nil)!; let img = CGImageSourceCreateImageAtIndex(s, 0, nil)!
let sc = Double(a[2])!, x = Int(Double(a[3])! * sc), y0 = Int(Double(a[4])! * sc), y1 = min(img.height - 1, Int(Double(a[5])! * sc))
let bx = Int((a.count > 6 ? Double(a[6])! : 1) * sc)
let w = img.width, h = img.height; var px = [UInt8](repeating: 0, count: w * h * 4)
let c = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
c.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
func d(_ x1: Int, _ x2: Int, _ y: Int) -> Int { let i = (y * w + x1) * 4, j = (y * w + x2) * 4; return abs(Int(px[i]) - Int(px[j])) + abs(Int(px[i+1]) - Int(px[j+1])) + abs(Int(px[i+2]) - Int(px[j+2])) }
var start: Int? = nil; var out: [String] = []
for y in y0...y1 { let on = d(x, bx, y) > 24
  if on, start == nil { start = y }
  if !on, let s0 = start { if y - s0 > Int(10 * sc) { out.append(String(format: "%.1f-%.1f (%.1f)", Double(s0) / sc, Double(y) / sc, Double(y - s0) / sc)) }; start = nil } }
print(out.joined(separator: "  "))
