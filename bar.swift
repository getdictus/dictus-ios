// bar <png> x0 y0 x1 y1 (points) width(points): text and ink of the suggestion bar
import AppKit
import Vision
let a = CommandLine.arguments
let img = NSImage(contentsOfFile: a[1])!.cgImage(forProposedRect: nil, context: nil, hints: nil)!
let v = a[2...6].map { Double($0)! }, s = Double(img.width) / v[4]
let c = img.cropping(to: CGRect(x: v[0]*s, y: v[1]*s, width: (v[2]-v[0])*s, height: (v[3]-v[1])*s))!
let w = c.width, h = c.height
var px = [UInt8](repeating: 0, count: w*h)
CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0)!.draw(c, in: CGRect(x: 0, y: 0, width: w, height: h))
let med = Int(px.sorted()[px.count/2])
let ink = px.filter { abs(Int($0)-med) > 60 }.count
let r = VNRecognizeTextRequest(); r.recognitionLevel = .accurate; r.recognitionLanguages = ["fr-FR"]; r.usesLanguageCorrection = false
try VNImageRequestHandler(cgImage: c).perform([r])
print("ink=\(ink) text=\((r.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: " | "))")
