// page: reads which keyboard page a screenshot shows, by the page key's label (#1200 proofs).
// The letters page has a "123" key; the 123 and #+= pages have an "ABC" key.
// usage: page <png>...   prints "<file> letters|123|?"
import Foundation
import Vision
import AppKit
for path in CommandLine.arguments.dropFirst() {
    guard let img = NSImage(contentsOfFile: path),
          let cg = img.cgImage(forProposedRect: nil, context: nil, hints: nil) else { print("\(path) ?"); continue }
    let req = VNRecognizeTextRequest()
    req.recognitionLevel = .accurate
    req.usesLanguageCorrection = false
    try? VNImageRequestHandler(cgImage: cg).perform([req])
    let words = (req.results ?? []).compactMap { $0.topCandidates(1).first?.string.trimmingCharacters(in: .whitespaces) }
    if ProcessInfo.processInfo.environment["PAGE_DEBUG"] != nil { print(words) }
    // PAGE_FIND=<label>: the label's centre in points (3x screenshots), top-left origin.
    if let target = ProcessInfo.processInfo.environment["PAGE_FIND"] {
        for r in req.results ?? [] where r.topCandidates(1).first?.string == target {
            let b = r.boundingBox
            print("find \(Int(b.midX * Double(cg.width) / 3)) \(Int((1 - b.midY) * Double(cg.height) / 3))")
        }
    }
    // Vision sometimes reads ABC in Cyrillic (АВС); "#+=" only shows on the 123 page.
    let abc = words.contains { $0.uppercased().replacingOccurrences(of: "А", with: "A").replacingOccurrences(of: "В", with: "B").replacingOccurrences(of: "С", with: "C") == "ABC" || $0 == "#+=" }, n123 = words.contains { $0 == "123" }
    let page = abc ? "123" : (n123 ? "letters" : "?")
    print("\((path as NSString).lastPathComponent) \(page)")
}
