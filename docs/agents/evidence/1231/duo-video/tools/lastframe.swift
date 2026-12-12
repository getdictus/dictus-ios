// lastframe <mp4> <out.png> [seconds before the end]: one frame near a recording's end, to
// check what a segment shows before it is chained.
import AVFoundation; import ImageIO; import UniformTypeIdentifiers
let a = CommandLine.arguments; let sem = DispatchSemaphore(value: 0)
Task {
    let asset = AVURLAsset(url: URL(fileURLWithPath: a[1]))
    let d = try await asset.load(.duration).seconds
    let g = AVAssetImageGenerator(asset: asset); g.appliesPreferredTrackTransform = true
    g.requestedTimeToleranceBefore = .zero; g.requestedTimeToleranceAfter = .zero
    let t = CMTime(seconds: max(0, d - (a.count > 3 ? Double(a[3])! : 0.3)), preferredTimescale: 600)
    let (img, _) = try await g.image(at: t)
    let dst = CGImageDestinationCreateWithURL(URL(fileURLWithPath: a[2]) as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dst, img, nil); CGImageDestinationFinalize(dst)
    print(String(format: "%@ %.1f s", a[1], d)); sem.signal()
}
sem.wait()
