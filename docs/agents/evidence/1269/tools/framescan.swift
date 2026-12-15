// framescan.swift <video.mp4> <x,y,w,h> [<x,y,w,h> ...]
// Prints one line per decoded frame: presentation time (s), then the mean luminance (0-255)
// of each box, boxes in pixels from the top-left. simctl's recorder is variable-rate: a frame
// is written when the screen changes, so each timestamp is a real display change (#507).
import AVFoundation
import CoreVideo
import Foundation

let args = CommandLine.arguments
guard args.count >= 3 else {
    FileHandle.standardError.write("usage: framescan <video> <x,y,w,h>...\n".data(using: .utf8)!)
    exit(2)
}
let boxes: [(Int, Int, Int, Int)] = args.dropFirst(2).map { spec in
    let v = spec.split(separator: ",").compactMap { Int($0) }
    return (v[0], v[1], v[2], v[3])
}
let asset = AVURLAsset(url: URL(fileURLWithPath: args[1]))
let semaphore = DispatchSemaphore(value: 0)
var track: AVAssetTrack?
Task {
    track = try? await asset.loadTracks(withMediaType: .video).first
    semaphore.signal()
}
semaphore.wait()
guard let videoTrack = track, let reader = try? AVAssetReader(asset: asset) else {
    FileHandle.standardError.write("cannot read video\n".data(using: .utf8)!)
    exit(1)
}
let output = AVAssetReaderTrackOutput(track: videoTrack, outputSettings: [
    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
])
reader.add(output)
reader.startReading()
while let sample = output.copyNextSampleBuffer() {
    guard let buffer = CMSampleBufferGetImageBuffer(sample) else { continue }
    let time = CMSampleBufferGetPresentationTimeStamp(sample).seconds
    CVPixelBufferLockBaseAddress(buffer, .readOnly)
    let base = CVPixelBufferGetBaseAddress(buffer)!.assumingMemoryBound(to: UInt8.self)
    let stride = CVPixelBufferGetBytesPerRow(buffer)
    let width = CVPixelBufferGetWidth(buffer), height = CVPixelBufferGetHeight(buffer)
    var line = String(format: "%.4f", time)
    for (bx, by, bw, bh) in boxes {
        var sum = 0.0
        var count = 0
        for y in max(0, by)..<min(height, by + bh) {
            let row = base + y * stride
            for x in max(0, bx)..<min(width, bx + bw) {
                let p = row + x * 4
                sum += 0.114 * Double(p[0]) + 0.587 * Double(p[1]) + 0.299 * Double(p[2])
                count += 1
            }
        }
        line += String(format: "\t%.2f", count > 0 ? sum / Double(count) : 0)
    }
    CVPixelBufferUnlockBaseAddress(buffer, .readOnly)
    print(line)
}
