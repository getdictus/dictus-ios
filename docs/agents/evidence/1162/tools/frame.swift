import AVFoundation
import AppKit
let a = CommandLine.arguments
let asset = AVURLAsset(url: URL(fileURLWithPath: a[1]))
print("duration", CMTimeGetSeconds(asset.duration))
let g = AVAssetImageGenerator(asset: asset); g.appliesPreferredTrackTransform = true
g.requestedTimeToleranceBefore = .zero; g.requestedTimeToleranceAfter = .zero
for (i, s) in a.dropFirst(2).enumerated() {
    let t = CMTime(seconds: Double(s)!, preferredTimescale: 600)
    if let cg = try? g.copyCGImage(at: t, actualTime: nil) {
        let rep = NSBitmapImageRep(cgImage: cg); let d = rep.representation(using: .png, properties: [:])!
        try! d.write(to: URL(fileURLWithPath: "\(a[1]).f\(i).png")); print("frame", s, cg.width, cg.height)
    }
}
