// imgdiff: throwaway proof helper for #1178. Compares two screenshots below a given row.
//   imgdiff <a.png> <b.png> <fromRowPx>   -> "same N" or "diff K of N"
import Foundation
import CoreGraphics
import ImageIO

func pixels(_ path: String) -> (Int, Int, [UInt8]) {
    guard let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
          let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else { fatalError("cannot read \(path)") }
    let w = img.width, h = img.height
    var buf = [UInt8](repeating: 0, count: w * h * 4)
    let ctx = CGContext(data: &buf, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
    return (w, h, buf)
}
let a = pixels(CommandLine.arguments[1]), b = pixels(CommandLine.arguments[2])
let from = Int(CommandLine.arguments[3]) ?? 0
guard a.0 == b.0, a.1 == b.1 else { print("size \(a.0)x\(a.1) vs \(b.0)x\(b.1)"); exit(1) }
var diff = 0
for y in from..<a.1 { for x in 0..<a.0 {
    let i = (y * a.0 + x) * 4
    if a.2[i] != b.2[i] || a.2[i+1] != b.2[i+1] || a.2[i+2] != b.2[i+2] { diff += 1 }
} }
let total = (a.1 - from) * a.0
print(diff == 0 ? "same \(total)" : "diff \(diff) of \(total)")
exit(diff == 0 ? 0 : 2)
