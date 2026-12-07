// frames <video> <outdir> <t1> [t2 ...]: PNG frames at the given seconds, and the duration.
import AVFoundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
let a = CommandLine.arguments
let asset = AVURLAsset(url: URL(fileURLWithPath: a[1]))
let gen = AVAssetImageGenerator(asset: asset)
gen.requestedTimeToleranceBefore = .zero; gen.requestedTimeToleranceAfter = .zero
let sem = DispatchSemaphore(value: 0)
Task {
    let d = try await asset.load(.duration)
    print("duration \(String(format: "%.2f", d.seconds)) s")
    for t in a.dropFirst(3) {
        guard let s = Double(t) else { continue }
        let (img, _) = try await gen.image(at: CMTime(seconds: s, preferredTimescale: 600))
        let url = URL(fileURLWithPath: "\(a[2])/frame-\(t).png")
        let dst = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(dst, img, nil); CGImageDestinationFinalize(dst)
        print("\(t): \(img.width)x\(img.height)")
    }
    sem.signal()
}
sem.wait()
