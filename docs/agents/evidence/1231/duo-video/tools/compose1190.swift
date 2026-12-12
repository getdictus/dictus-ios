// compose: throwaway helper for the #1161 proofs, reused for #1190 (applies each recording's
// preferred transform). Chains simulator recordings into one video,
// each segment turned upright (0, 90, 180 or 270 degrees clockwise) and fitted into a square
// canvas, so recordings of the cover and of the inner panel, in either pose, play in a row.
//   compose <out.mp4> <side px> <file>:<degrees>[:<last seconds kept>] ...
import AVFoundation
import CoreGraphics

let args = CommandLine.arguments
guard args.count >= 4, let side = Double(args[2]) else {
    print("usage: compose <out.mp4> <side px> <file>:<degrees> ..."); exit(1)
}
let canvas = CGSize(width: side, height: side)
let composition = AVMutableComposition()
guard let track = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid) else { exit(1) }
var instructions: [AVMutableVideoCompositionInstruction] = []
var cursor = CMTime.zero
let sem = DispatchSemaphore(value: 0)

Task {
  do {
    for spec in args.dropFirst(3) {
        let parts = spec.split(separator: ":")
        let asset = AVURLAsset(url: URL(fileURLWithPath: String(parts[0])))
        let degrees = Double(parts.count > 1 ? String(parts[1]) : "0") ?? 0
        guard let source = try await asset.loadTracks(withMediaType: .video).first else { continue }
        let full = try await asset.load(.duration)
        // Optional third field: keep only the last N seconds of the segment.
        let keep = parts.count > 2 ? Double(String(parts[2])) ?? full.seconds : full.seconds
        let start = CMTime(seconds: max(0, full.seconds - keep), preferredTimescale: 600)
        let duration = full - start
        let natural = try await source.load(.naturalSize)
        // #1190: the recording's own orientation first (simctl tags a turned display with a
        // preferred transform instead of turning its pixels), then the segment's rotation.
        let preferred = try await source.load(.preferredTransform)
        let tagged = CGRect(origin: .zero, size: natural).applying(preferred)
        let upright = preferred.concatenating(CGAffineTransform(translationX: -tagged.minX, y: -tagged.minY))
        let size = tagged.size
        try track.insertTimeRange(CMTimeRange(start: start, duration: duration), of: source, at: cursor)
        // Rotate about the origin, move back into positive space, then fit and centre.
        let radians = degrees * .pi / 180
        let rotated = CGRect(origin: .zero, size: size).applying(CGAffineTransform(rotationAngle: radians))
        let scale = min(canvas.width / rotated.width, canvas.height / rotated.height)
        var transform = upright.concatenating(CGAffineTransform(rotationAngle: radians))
            .concatenating(CGAffineTransform(translationX: -rotated.minX, y: -rotated.minY))
            .concatenating(CGAffineTransform(scaleX: scale, y: scale))
        transform = transform.concatenating(CGAffineTransform(
            translationX: (canvas.width - rotated.width * scale) / 2,
            y: (canvas.height - rotated.height * scale) / 2))
        let layer = AVMutableVideoCompositionLayerInstruction(assetTrack: track)
        layer.setTransform(transform, at: cursor)
        let instruction = AVMutableVideoCompositionInstruction()
        instruction.timeRange = CMTimeRange(start: cursor, duration: duration)
        instruction.layerInstructions = [layer]
        instruction.backgroundColor = CGColor(gray: 0, alpha: 1)
        instructions.append(instruction)
        print("\(spec): \(Int(size.width))x\(Int(size.height)), \(String(format: "%.1f", duration.seconds)) s")
        cursor = cursor + duration
    }
    let video = AVMutableVideoComposition()
    video.renderSize = canvas
    video.frameDuration = CMTime(value: 1, timescale: 30)
    video.instructions = instructions
    let out = URL(fileURLWithPath: args[1])
    try? FileManager.default.removeItem(at: out)
    guard let export = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetHighestQuality) else { exit(1) }
    export.videoComposition = video
    try await export.export(to: out, as: .mp4)
    print("wrote \(args[1]), \(String(format: "%.1f", cursor.seconds)) s")
  } catch { print("error: \(error)"); exit(1) }
    sem.signal()
}
sem.wait()
