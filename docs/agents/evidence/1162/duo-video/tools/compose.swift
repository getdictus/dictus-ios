// compose: joins simulator recordings into one captioned MP4 (not product code).
// usage: compose <spec.txt> <out.mp4> <width> <height>
// spec lines: file|start|end|extraRotationDeg|caption   (end 0 = to the end of the file)
// Each part keeps its recording's own orientation (preferredTransform), is turned by the extra
// rotation if any, fitted below a white caption band, and centred.
import AVFoundation
import AppKit
import QuartzCore

let a = CommandLine.arguments
let W = CGFloat(Double(a[3])!), H = CGFloat(Double(a[4])!), band: CGFloat = 90
struct Part { let url: URL; let start: Double; let end: Double; let rot: CGFloat; let caption: String }
let parts: [Part] = try! String(contentsOfFile: a[1], encoding: .utf8).split(separator: "\n").compactMap { line in
    let f = line.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
    guard f.count == 5 else { return nil }
    return Part(url: URL(fileURLWithPath: f[0]), start: Double(f[1])!, end: Double(f[2])!, rot: CGFloat(Double(f[3])!), caption: f[4])
}
func captionImage(_ text: String, width: Int, height: Int) -> CGImage {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                               bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    NSColor.white.setFill(); NSRect(x: 0, y: 0, width: width, height: height).fill()
    let style = NSMutableParagraphStyle(); style.alignment = .center
    let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 36, weight: .semibold),
                                                .foregroundColor: NSColor.black, .paragraphStyle: style]
    NSString(string: text).draw(in: NSRect(x: 0, y: (CGFloat(height) - 46) / 2, width: CGFloat(width), height: 46), withAttributes: attrs)
    NSGraphicsContext.restoreGraphicsState()
    return rep.cgImage!
}

let comp = AVMutableComposition()
let track = comp.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)!
var instructions: [AVMutableVideoCompositionInstruction] = []
var captions: [(String, CMTime, CMTime)] = []
var cursor = CMTime.zero
let sem = DispatchSemaphore(value: 0)
for p in parts {
    let asset = AVURLAsset(url: p.url)
    var src: AVAssetTrack!
    Task { src = try! await asset.loadTracks(withMediaType: .video).first!; sem.signal() }; sem.wait()
    let total = CMTimeGetSeconds(asset.duration)
    let end = p.end > 0 ? min(p.end, total) : total
    let range = CMTimeRange(start: CMTime(seconds: p.start, preferredTimescale: 600), end: CMTime(seconds: end, preferredTimescale: 600))
    try! track.insertTimeRange(range, of: src, at: cursor)
    // Orientation: the recording's own, then the extra rotation, then fit and centre.
    var t = src.preferredTransform
    if p.rot != 0 { t = t.concatenating(CGAffineTransform(rotationAngle: p.rot * .pi / 180)) }
    let box = CGRect(origin: .zero, size: src.naturalSize).applying(t)
    t = t.concatenating(CGAffineTransform(translationX: -box.minX, y: -box.minY))
    let s = min(W / box.width, (H - band) / box.height)
    t = t.concatenating(CGAffineTransform(scaleX: s, y: s))
    t = t.concatenating(CGAffineTransform(translationX: (W - box.width * s) / 2, y: band + (H - band - box.height * s) / 2))
    let ins = AVMutableVideoCompositionInstruction()
    ins.timeRange = CMTimeRange(start: cursor, duration: range.duration)
    ins.backgroundColor = CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)
    let li = AVMutableVideoCompositionLayerInstruction(assetTrack: track)
    li.setTransform(t, at: cursor)
    ins.layerInstructions = [li]
    instructions.append(ins)
    captions.append((p.caption, cursor, range.duration))
    cursor = cursor + range.duration
}
let vc = AVMutableVideoComposition()
vc.renderSize = CGSize(width: W, height: H)
vc.frameDuration = CMTime(value: 1, timescale: 30)
vc.instructions = instructions
// Captions: one text layer per part, shown during that part only (Core Animation y is up).
let parent = CALayer(); parent.frame = CGRect(x: 0, y: 0, width: W, height: H)
let video = CALayer(); video.frame = parent.frame; parent.addSublayer(video)
let bandLayer = CALayer(); bandLayer.frame = CGRect(x: 0, y: H - band, width: W, height: band)
bandLayer.backgroundColor = CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1); parent.addSublayer(bandLayer)
for (text, start, dur) in captions {
    // CATextLayer does not render in an offline export: the caption is drawn into a bitmap.
    let l = CALayer()
    l.frame = CGRect(x: 0, y: H - band, width: W, height: band)
    l.contents = captionImage(text, width: Int(W), height: Int(band)); l.opacity = 0
    let anim = CABasicAnimation(keyPath: "opacity")
    anim.fromValue = 1; anim.toValue = 1
    anim.beginTime = CMTimeGetSeconds(start) == 0 ? AVCoreAnimationBeginTimeAtZero : CMTimeGetSeconds(start)
    anim.duration = CMTimeGetSeconds(dur); anim.isRemovedOnCompletion = true
    l.add(anim, forKey: "show"); parent.addSublayer(l)
}
vc.animationTool = AVVideoCompositionCoreAnimationTool(postProcessingAsVideoLayer: video, in: parent)
let out = URL(fileURLWithPath: a[2])
try? FileManager.default.removeItem(at: out)
let ex = AVAssetExportSession(asset: comp, presetName: AVAssetExportPresetHighestQuality)!
ex.videoComposition = vc; ex.outputURL = out; ex.outputFileType = .mp4
ex.exportAsynchronously { sem.signal() }; sem.wait()
print("status", ex.status.rawValue, ex.error?.localizedDescription ?? "", "duration", CMTimeGetSeconds(cursor))
