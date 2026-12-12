// pixdiff a.png b.png yTopPt yBottomPt: differing pixels between two screenshots in a band (scale 3).
import Foundation; import CoreGraphics; import ImageIO
func load(_ p: String) -> (Int, Int, [UInt8]) {
    let s = CGImageSourceCreateWithURL(URL(fileURLWithPath: p) as CFURL, nil)!; let i = CGImageSourceCreateImageAtIndex(s, 0, nil)!
    var px = [UInt8](repeating: 0, count: i.width * i.height * 4)
    let c = CGContext(data: &px, width: i.width, height: i.height, bitsPerComponent: 8, bytesPerRow: i.width * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.draw(i, in: CGRect(x: 0, y: 0, width: i.width, height: i.height)); return (i.width, i.height, px)
}
let a = CommandLine.arguments; let (w, h, p) = load(a[1]); let (_, _, q) = load(a[2])
let y0 = Int(Double(a[3])! * 3), y1 = min(h, Int(Double(a[4])! * 3)); var n = 0
for y in y0..<y1 { for x in 0..<w { let i = (y * w + x) * 4; if p[i] != q[i] || p[i+1] != q[i+1] || p[i+2] != q[i+2] { n += 1 } } }
print("differing pixels: \(n) of \(w * (y1 - y0))")
