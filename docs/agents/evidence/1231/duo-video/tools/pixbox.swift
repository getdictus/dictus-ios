// pixbox a.png b.png: the differing pixels of two screenshots grouped in 20-pt tiles (scale 3),
// each tile's count and box in points, so a blink or an animation shows where it is.
import Foundation; import CoreGraphics; import ImageIO
func load(_ p: String) -> (Int, Int, [UInt8]) {
    let s = CGImageSourceCreateWithURL(URL(fileURLWithPath: p) as CFURL, nil)!; let i = CGImageSourceCreateImageAtIndex(s, 0, nil)!
    var px = [UInt8](repeating: 0, count: i.width * i.height * 4)
    let c = CGContext(data: &px, width: i.width, height: i.height, bitsPerComponent: 8, bytesPerRow: i.width * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.draw(i, in: CGRect(x: 0, y: 0, width: i.width, height: i.height)); return (i.width, i.height, px)
}
let a = CommandLine.arguments; let (w, h, p) = load(a[1]); let (_, _, q) = load(a[2])
var boxes: [Int: (n: Int, x0: Int, y0: Int, x1: Int, y1: Int)] = [:]
for y in 0..<h { for x in 0..<w { let i = (y * w + x) * 4
    if p[i] != q[i] || p[i+1] != q[i+1] || p[i+2] != q[i+2] {
        let k = (y / 120) * 1000 + x / 120; var b = boxes[k] ?? (0, x, y, x, y)
        b.n += 1; b.x0 = min(b.x0, x); b.y0 = min(b.y0, y); b.x1 = max(b.x1, x); b.y1 = max(b.y1, y); boxes[k] = b } } }
for (_, b) in boxes.sorted(by: { $0.key < $1.key }) { print("\(b.n) px in x \(b.x0/3)-\(b.x1/3) y \(b.y0/3)-\(b.y1/3) pt") }
