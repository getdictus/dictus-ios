// kbtop <png> <scale> <fromPt>: the keyboard's top in points, scanning down at 3/4 width from
// fromPt (below the host's text) to the first pixel that is not white, and the screen's height.
import Foundation; import CoreGraphics; import ImageIO
let a = CommandLine.arguments
let s = CGImageSourceCreateWithURL(URL(fileURLWithPath: a[1]) as CFURL, nil)!; let img = CGImageSourceCreateImageAtIndex(s, 0, nil)!
let sc = Double(a[2])!; let w = img.width, h = img.height; var px = [UInt8](repeating: 0, count: w * h * 4)
let c = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
c.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
let x = w * 3 / 4; var y = Int(Double(a[3])! * sc)
while y < h - 1 { let i = (y * w + x) * 4; if !(px[i] > 245 && px[i+1] > 245 && px[i+2] > 245) { break }; y += 1 }
print(String(format: "top %.1f of %.1f: keyboard %.1f pt", Double(y) / sc, Double(h) / sc, Double(h - y) / sc))
