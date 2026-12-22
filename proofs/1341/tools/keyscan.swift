// keyscan: finds keycap rows and key edges in a simulator screenshot.
// usage: keyscan <png> <scale> <yTopPt> <yBottomPt> [bgXpt] [threshold]
// Background = the colour at x = 1 px on each scanned line (the keyboard's edge).
// A row band is a run of lines where >= 35 % of pixels differ from it; in each band the
// middle line is split into runs of differing pixels: the keycaps.
import Foundation
import CoreGraphics
import ImageIO

let a = CommandLine.arguments
guard a.count >= 5, let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: a[1]) as CFURL, nil),
      let img = CGImageSourceCreateImageAtIndex(src, 0, nil),
      let scale = Double(a[2]), let top = Double(a[3]), let bottom = Double(a[4]) else {
    print("usage: keyscan <png> <scale> <yTopPt> <yBottomPt> [bgXpt] [threshold]"); exit(1)
}
let bgX = a.count > 5 ? Int((Double(a[5]) ?? 0.34) * scale) : 1
let thr = a.count > 6 ? Int(a[6]) ?? 24 : 24
let w = img.width, h = img.height
var px = [UInt8](repeating: 0, count: w * h * 4)
let ctx = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                    space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
func p(_ x: Int, _ y: Int) -> (Int, Int, Int) { let i = (y * w + x) * 4; return (Int(px[i]), Int(px[i + 1]), Int(px[i + 2])) }
func diff(_ c: (Int, Int, Int), _ d: (Int, Int, Int)) -> Int { abs(c.0 - d.0) + abs(c.1 - d.1) + abs(c.2 - d.2) }
let y0 = max(0, Int(top * scale)), y1 = min(h - 1, Int(bottom * scale))
var bands: [(Int, Int)] = []
var start: Int? = nil
for y in y0...y1 {
    let bg = p(bgX, y)
    var n = 0
    for x in stride(from: 0, to: w, by: 2) where diff(p(x, y), bg) > thr { n += 1 }
    let on = Double(n) / Double(w / 2) >= 0.35
    if on, start == nil { start = y }
    if !on, let s = start { if y - s >= Int(10 * scale) { bands.append((s, y - 1)) }; start = nil }
}
if let s = start, y1 - s >= Int(10 * scale) { bands.append((s, y1)) }
func pt(_ v: Int) -> String { String(format: "%.1f", Double(v) / scale) }
print("image \(w)x\(h) px, scale \(scale), scanned y \(top)-\(bottom) pt, \(bands.count) bands")
for (i, b) in bands.enumerated() {
    let mid = (b.0 + b.1) / 2
    let bg = p(bgX, mid)
    var runs: [(Int, Int)] = []
    var rs: Int? = nil
    for x in 0..<w {
        let on = diff(p(x, mid), bg) > thr
        if on, rs == nil { rs = x }
        if !on, let s = rs { if x - s >= Int(8 * scale) { runs.append((s, x - 1)) }; rs = nil }
    }
    if let s = rs, w - s >= Int(8 * scale) { runs.append((s, w - 1)) }
    // Merge runs split by a glyph's antialiased edge (gaps under 2 pt).
    var merged: [(Int, Int)] = []
    for r in runs { if let l = merged.last, r.0 - l.1 - 1 < Int(2 * scale) { merged[merged.count - 1] = (l.0, r.1) } else { merged.append(r) } }
    runs = merged.filter { $0.0 > bgX + Int(scale) }
    let widths = runs.map { pt($0.1 - $0.0 + 1) }.joined(separator: " ")
    let gaps = zip(runs, runs.dropFirst()).map { pt($1.0 - $0.1 - 1) }.joined(separator: " ")
    print("row \(i + 1): y \(pt(b.0))-\(pt(b.1 + 1)) h \(pt(b.1 - b.0 + 1)) | \(runs.count) keys, first x \(runs.first.map { pt($0.0) } ?? "-"), last end \(runs.last.map { pt($0.1 + 1) } ?? "-")")
    print("   widths: \(widths)")
    print("   gaps:   \(gaps)")
}
