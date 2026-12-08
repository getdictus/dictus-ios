// crop.swift <video> <t> <x> <y> <w> <h> <out.png>: one full-resolution frame crop (points).
import AVFoundation
import AppKit
let a = CommandLine.arguments
let g = AVAssetImageGenerator(asset: AVURLAsset(url: URL(fileURLWithPath: a[1])))
g.requestedTimeToleranceBefore = .zero; g.requestedTimeToleranceAfter = .zero
let img = try! g.copyCGImage(at: CMTime(seconds: Double(a[2])!, preferredTimescale: 600), actualTime: nil)
let sc = CGFloat(img.width) / 402
let r = CGRect(x: CGFloat(Double(a[3])!) * sc, y: CGFloat(Double(a[4])!) * sc, width: CGFloat(Double(a[5])!) * sc, height: CGFloat(Double(a[6])!) * sc)
let part = img.cropping(to: r)!
let rep = NSBitmapImageRep(cgImage: part)
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: a[7]))
