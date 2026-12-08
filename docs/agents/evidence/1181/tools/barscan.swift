// barscan: throwaway measuring tool for #1181. Finds the objects (buttons, glyphs, words) in a
// horizontal band of a simulator screenshot, the toolbar or the shortcut bar above a keyboard.
// usage: barscan <png> <scale> <yTopPt> <yBottomPt> [threshold] [mergeGapPt] [xFromPt] [xToPt]
// Background = the most frequent colour in the band (quantised to 8 levels per channel).
// A pixel is "on" when its summed RGB distance to the background exceeds the threshold
// (default 18). Columns holding an on pixel form runs; runs closer than mergeGapPt (default 3)
// merge into one object. Each object is printed with its box in points (x, y, w, h) and its
// centre, measured on the on pixels inside its columns.
import Foundation
import CoreGraphics
import ImageIO

let a = CommandLine.arguments
guard a.count >= 5, let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: a[1]) as CFURL, nil),
      let img = CGImageSourceCreateImageAtIndex(src, 0, nil),
      let scale = Double(a[2]), let top = Double(a[3]), let bottom = Double(a[4]) else {
    print("usage: barscan <png> <scale> <yTopPt> <yBottomPt> [threshold] [mergeGapPt] [xFromPt] [xToPt]"); exit(1)
}
let thr = a.count > 5 ? Int(a[5]) ?? 18 : 18
let gap = a.count > 6 ? Double(a[6]) ?? 3 : 3
let w = img.width, h = img.height
let xFrom = a.count > 7 ? max(0, Int((Double(a[7]) ?? 0) * scale)) : 0
let xTo = a.count > 8 ? min(w - 1, Int((Double(a[8]) ?? 0) * scale)) : w - 1
var px = [UInt8](repeating: 0, count: w * h * 4)
let ctx = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                    space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
func p(_ x: Int, _ y: Int) -> (Int, Int, Int) { let i = (y * w + x) * 4; return (Int(px[i]), Int(px[i + 1]), Int(px[i + 2])) }
func diff(_ c: (Int, Int, Int), _ d: (Int, Int, Int)) -> Int { abs(c.0 - d.0) + abs(c.1 - d.1) + abs(c.2 - d.2) }
let y0 = max(0, Int(top * scale)), y1 = min(h - 1, Int(bottom * scale) - 1)
var counts: [Int: Int] = [:]
for y in stride(from: y0, through: y1, by: 2) { for x in stride(from: xFrom, through: xTo, by: 3) {
    let c = p(x, y); counts[(c.0 >> 5) << 6 | (c.1 >> 5) << 3 | (c.2 >> 5), default: 0] += 1 } }
let key = counts.max { $0.value < $1.value }!.key
// Mean colour of the pixels in the winning bucket.
var sum = (0, 0, 0), n = 0
for y in stride(from: y0, through: y1, by: 2) { for x in stride(from: xFrom, through: xTo, by: 3) {
    let c = p(x, y); if ((c.0 >> 5) << 6 | (c.1 >> 5) << 3 | (c.2 >> 5)) == key { sum.0 += c.0; sum.1 += c.1; sum.2 += c.2; n += 1 } } }
let bg = (sum.0 / n, sum.1 / n, sum.2 / n)
var colOn = [Bool](repeating: false, count: w)
for x in xFrom...xTo { for y in y0...y1 where diff(p(x, y), bg) > thr { colOn[x] = true; break } }
var runs: [(Int, Int)] = []
var s: Int? = nil
for x in xFrom...xTo {
    if colOn[x], s == nil { s = x }
    if !colOn[x], let st = s { runs.append((st, x - 1)); s = nil }
}
if let st = s { runs.append((st, xTo)) }
var merged: [(Int, Int)] = []
for r in runs { if let l = merged.last, Double(r.0 - l.1 - 1) < gap * scale { merged[merged.count - 1] = (l.0, r.1) } else { merged.append(r) } }
func pt(_ v: Double) -> String { String(format: "%.1f", v / scale) }
print(String(format: "image %dx%d px, scale %.0f, band y %.1f-%.1f pt, x %.1f-%.1f pt, bg rgb(%d,%d,%d), thr %d, %d objects",
             w, h, scale, top, bottom, Double(xFrom) / scale, Double(xTo + 1) / scale, bg.0, bg.1, bg.2, thr, merged.count))
for (i, r) in merged.enumerated() {
    var ya = Int.max, yb = Int.min
    for x in r.0...r.1 { for y in y0...y1 where diff(p(x, y), bg) > thr { ya = min(ya, y); yb = max(yb, y) } }
    let x0 = Double(r.0), x1 = Double(r.1 + 1), yt = Double(ya), ybt = Double(yb + 1)
    print("obj \(i + 1): x \(pt(x0))-\(pt(x1)) w \(pt(x1 - x0)) | y \(pt(yt))-\(pt(ybt)) h \(pt(ybt - yt)) | centre \(pt((x0 + x1) / 2)),\(pt((yt + ybt) / 2))")
}
