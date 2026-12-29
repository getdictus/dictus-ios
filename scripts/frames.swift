// frames.swift <video> <outdir>: every distinct frame, with its time
import AVFoundation
import CoreImage
import ImageIO
import UniformTypeIdentifiers
let a = AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[1])), out = CommandLine.arguments[2]
let track = try await a.loadTracks(withMediaType: .video)[0]
let r = try AVAssetReader(asset: a)
let o = AVAssetReaderTrackOutput(track: track, outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
r.add(o); r.startReading()
let ctx = CIContext(); var n = 0
while let b = o.copyNextSampleBuffer() {
    guard let p = CMSampleBufferGetImageBuffer(b) else { continue }
    let t = CMSampleBufferGetPresentationTimeStamp(b).seconds
    let i = CIImage(cvPixelBuffer: p).transformed(by: .init(scaleX: 0.25, y: 0.25))
    let c = ctx.createCGImage(i, from: i.extent)!
    let u = URL(fileURLWithPath: out + String(format: "/f%04d-%06.3f.png", n, t))
    let d = CGImageDestinationCreateWithURL(u as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(d, c, nil); CGImageDestinationFinalize(d); n += 1
}
print(n, "frames")
