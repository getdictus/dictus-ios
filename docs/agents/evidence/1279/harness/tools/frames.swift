// frames.swift <video> <out.png> <t0> <t1> <step> <cropY0> <cropY1>: stacks frames from t0 to t1
// (seconds), cropped to the band cropY0..cropY1 (points, 402 wide), into one labelled image.
import AVFoundation
import AppKit
let a = CommandLine.arguments
let asset = AVURLAsset(url: URL(fileURLWithPath: a[1]))
let t0 = Double(a[3])!, t1 = Double(a[4])!, step = Double(a[5])!
let y0 = CGFloat(Double(a[6])!), y1 = CGFloat(Double(a[7])!)
let g = AVAssetImageGenerator(asset: asset)
g.requestedTimeToleranceBefore = .zero; g.requestedTimeToleranceAfter = .zero
g.maximumSize = CGSize(width: 402, height: 874)
var times: [Double] = []; var t = t0; while t <= t1 + 1e-6 { times.append(t); t += step }
let bandH = y1 - y0, cols = 2, W: CGFloat = 402
let rows = (times.count + cols - 1) / cols
let size = NSSize(width: W * CGFloat(cols) + 10, height: CGFloat(rows) * (bandH + 4))
let canvas = NSImage(size: size); canvas.lockFocus()
NSColor.white.setFill(); NSRect(origin: .zero, size: size).fill()
for (i, time) in times.enumerated() {
  guard let img = try? g.copyCGImage(at: CMTime(seconds: time, preferredTimescale: 600), actualTime: nil) else { continue }
  let sc = CGFloat(img.width) / W
  guard let part = img.cropping(to: CGRect(x: 0, y: y0 * sc, width: W * sc, height: bandH * sc)) else { continue }
  let x = CGFloat(i % cols) * (W + 10), top = size.height - CGFloat(i / cols) * (bandH + 4)
  NSImage(cgImage: part, size: NSSize(width: W, height: bandH)).draw(in: NSRect(x: x, y: top - bandH, width: W, height: bandH))
  (String(format: "%.2f s", time) as NSString).draw(at: NSPoint(x: x + 340, y: top - 14), withAttributes: [.font: NSFont.boldSystemFont(ofSize: 11), .foregroundColor: NSColor.red])
}
canvas.unlockFocus()
let rep = NSBitmapImageRep(data: canvas.tiffRepresentation!)!
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: a[2]))
print(a[2], times.count)
