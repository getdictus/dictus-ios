// sheet: a contact sheet of PNGs, each scaled to a fixed height, laid out in a grid with its name.
// usage: sheet <out.png> <cols> <cellHeight> <png>...
import AppKit
let a = CommandLine.arguments
let out = a[1], cols = Int(a[2])!, ch = CGFloat(Double(a[3])!)
let files = Array(a.dropFirst(4))
let imgs = files.map { NSImage(contentsOfFile: $0)! }
let cw = imgs.map { $0.size.width / $0.size.height * ch }.max()!
let rows = (imgs.count + cols - 1) / cols
let W = CGFloat(cols) * (cw + 20) + 20, H = CGFloat(rows) * (ch + 50) + 20
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(W), pixelsHigh: Int(H), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
NSColor.white.setFill(); NSRect(x: 0, y: 0, width: W, height: H).fill()
for (i, img) in imgs.enumerated() {
    let r = i / cols, c = i % cols
    let w = img.size.width / img.size.height * ch
    let x = 20 + CGFloat(c) * (cw + 20), y = H - 20 - CGFloat(r + 1) * (ch + 50) + 50
    img.draw(in: NSRect(x: x, y: y, width: w, height: ch))
    NSString(string: (files[i] as NSString).lastPathComponent).draw(at: NSPoint(x: x, y: y - 30), withAttributes: [.font: NSFont.systemFont(ofSize: 20)])
}
NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
