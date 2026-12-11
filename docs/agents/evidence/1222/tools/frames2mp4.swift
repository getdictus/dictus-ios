// frames2mp4: a captioned MP4 from screenshot sequences (#1200 proofs, not product code).
// usage: frames2mp4 <out.mp4> <caption>|<dir> ...   each dir holds 00.png, 01.png, … in order.
// Every frame is fitted under a caption band on a fixed 1200x1100 canvas, shown 1/3 s;
// the first and last frame of each segment are held 1 s.
import AVFoundation
import AppKit

let W = 1200, H = 1100, band = 110
let args = Array(CommandLine.arguments.dropFirst())
let out = URL(fileURLWithPath: args[0])
try? FileManager.default.removeItem(at: out)
let writer = try! AVAssetWriter(outputURL: out, fileType: .mp4)
let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
    AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: W, AVVideoHeightKey: H])
let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32ARGB, kCVPixelBufferWidthKey as String: W,
    kCVPixelBufferHeightKey as String: H])
writer.add(input); writer.startWriting(); writer.startSession(atSourceTime: .zero)
var t = 0 // in thirds of a second

func frame(_ image: NSImage, _ caption: String) -> CVPixelBuffer {
    var pb: CVPixelBuffer?
    CVPixelBufferCreate(nil, W, H, kCVPixelFormatType_32ARGB, nil, &pb)
    let buf = pb!
    CVPixelBufferLockBaseAddress(buf, [])
    let ctx = CGContext(data: CVPixelBufferGetBaseAddress(buf), width: W, height: H, bitsPerComponent: 8,
                        bytesPerRow: CVPixelBufferGetBytesPerRow(buf), space: CGColorSpaceCreateDeviceRGB(),
                        bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
    NSColor.white.setFill(); NSRect(x: 0, y: 0, width: W, height: H).fill()
    let area = NSSize(width: W - 40, height: H - band - 20)
    let s = min(area.width / image.size.width, area.height / image.size.height)
    let w = image.size.width * s, h = image.size.height * s
    image.draw(in: NSRect(x: (CGFloat(W) - w) / 2, y: (CGFloat(H - band) - h) / 2, width: w, height: h))
    let style = NSMutableParagraphStyle(); style.alignment = .center
    NSString(string: caption).draw(in: NSRect(x: 10, y: CGFloat(H - band) + 10, width: CGFloat(W - 20), height: CGFloat(band - 20)),
        withAttributes: [.font: NSFont.systemFont(ofSize: 34, weight: .semibold), .foregroundColor: NSColor.black, .paragraphStyle: style])
    NSGraphicsContext.restoreGraphicsState()
    CVPixelBufferUnlockBaseAddress(buf, [])
    return buf
}
func append(_ buf: CVPixelBuffer, thirds: Int) {
    while !input.isReadyForMoreMediaData { usleep(5000) }
    adaptor.append(buf, withPresentationTime: CMTime(value: CMTimeValue(t), timescale: 3))
    t += thirds
}
for seg in args.dropFirst() {
    let parts = seg.split(separator: "|", maxSplits: 1).map(String.init)
    let caption = parts[0], dir = parts[1]
    let files = (try! FileManager.default.contentsOfDirectory(atPath: dir)).filter { $0.hasSuffix(".png") }.sorted()
    for (i, f) in files.enumerated() {
        let img = NSImage(contentsOfFile: "\(dir)/\(f)")!
        append(frame(img, caption), thirds: (i == 0 || i == files.count - 1) ? 4 : 1)
    }
}
// The last frame's duration: one more sample at the end time.
input.markAsFinished()
writer.endSession(atSourceTime: CMTime(value: CMTimeValue(t), timescale: 3))
let sem = DispatchSemaphore(value: 0)
writer.finishWriting { sem.signal() }; sem.wait()
print("status", writer.status.rawValue, "seconds", Double(t) / 3)
