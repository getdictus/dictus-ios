// frameat <mp4> <out-prefix> <t1> <t2> ...: frames of a video at the given seconds, to check a
// composed proof video without playing it.
import AVFoundation; import ImageIO; import UniformTypeIdentifiers
let a = CommandLine.arguments; let sem = DispatchSemaphore(value: 0)
Task {
    let g = AVAssetImageGenerator(asset: AVURLAsset(url: URL(fileURLWithPath: a[1])))
    g.requestedTimeToleranceBefore = .zero; g.requestedTimeToleranceAfter = .zero
    for (i, s) in a.dropFirst(3).enumerated() {
        if let (img, _) = try? await g.image(at: CMTime(seconds: Double(s)!, preferredTimescale: 600)) {
            let dst = CGImageDestinationCreateWithURL(URL(fileURLWithPath: String(format: "%@-%02d.png", a[2], i)) as CFURL, UTType.png.identifier as CFString, 1, nil)!
            CGImageDestinationAddImage(dst, img, nil); CGImageDestinationFinalize(dst)
        }
    }
    sem.signal()
}
sem.wait()
