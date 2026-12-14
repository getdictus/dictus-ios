// Contact sheet of the top 180 px of frames at given times: one PNG, rows labelled by time.
import AVFoundation
import AppKit
let a = CommandLine.arguments
let asset = AVURLAsset(url: URL(fileURLWithPath: a[1]))
let gen = AVAssetImageGenerator(asset: asset)
gen.requestedTimeToleranceBefore = .zero; gen.requestedTimeToleranceAfter = .zero
let times = a.dropFirst(3).compactMap(Double.init)
let w = 1206, h = Int(ProcessInfo.processInfo.environment["H"] ?? "180")!, rows = times.count
let ctx = CGContext(data: nil, width: w, height: h*rows, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
for (i, t) in times.enumerated() {
    guard let img = try? gen.copyCGImage(at: CMTime(seconds: t, preferredTimescale: 600), actualTime: nil),
          let top = img.cropping(to: CGRect(x: 0, y: 0, width: img.width, height: h)) else { continue }
    ctx.draw(top, in: CGRect(x: 0, y: h*(rows-1-i), width: w, height: h))
    let label = NSAttributedString(string: String(format: "%.1fs", t), attributes: [.font: NSFont.boldSystemFont(ofSize: 34), .foregroundColor: NSColor.red])
    let line = CTLineCreateWithAttributedString(label)
    ctx.textPosition = CGPoint(x: 10, y: h*(rows-1-i) + 10)
    CTLineDraw(line, ctx)
}
let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: a[2]))
print("ok", CMTimeGetSeconds(asset.duration))
