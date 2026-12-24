// pxdiff a.png b.png <top>: pixels that differ below `top` (pixels), any channel.
import Foundation; import CoreGraphics; import ImageIO
func load(_ p: String) -> (Int, Int, [UInt8]) {
    let i = CGImageSourceCreateImageAtIndex(CGImageSourceCreateWithURL(URL(fileURLWithPath: p) as CFURL, nil)!, 0, nil)!
    var b = [UInt8](repeating: 0, count: i.width * i.height * 4)
    CGContext(data: &b, width: i.width, height: i.height, bitsPerComponent: 8, bytesPerRow: i.width * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!.draw(i, in: CGRect(x: 0, y: 0, width: i.width, height: i.height))
    return (i.width, i.height, b)
}
let a = load(CommandLine.arguments[1]), b = load(CommandLine.arguments[2]), top = Int(CommandLine.arguments[3])!
precondition(a.0 == b.0 && a.1 == b.1)
var n = 0, m = 0
for p in top * a.0 ..< a.0 * a.1 { let d = (0..<3).map { abs(Int(a.2[p*4+$0]) - Int(b.2[p*4+$0])) }.max()!; if d > 0 { n += 1; m = max(m, d) } }
print("\(n) px differ of \(a.0 * (a.1 - top)), largest \(m)")
