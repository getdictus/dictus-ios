// drawmap.swift: draws a tapmap.py result over the keyboard screenshot. Throwaway, not product code.
//   swift drawmap.swift <screenshot.png> <map.json> <out.png> <title> <cropTopPt> <cropBottomPt>
import AppKit
let a = CommandLine.arguments
let shot = NSImage(contentsOfFile: a[1])!
let rep = NSBitmapImageRep(data: shot.tiffRepresentation!)!
let scale = CGFloat(rep.pixelsWide) / 402
let json = try! JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: a[2]))) as! [String: Any]
let args = json["args"] as! [String: Any]
let res = json["results"] as! [[String: Any]]
let title = a[4]
let top = CGFloat(Double(a[5])!), bottom = CGFloat(Double(a[6])!)
let stepX = CGFloat(args["step"] as! Double)
let stepY = CGFloat((args["ystep"] as? Double).flatMap { $0 > 0 ? $0 : nil } ?? (args["step"] as! Double))
let base = args["text"] as! String
func norm(_ t: String) -> String { t.trimmingCharacters(in: .whitespaces) }
// Slots: distinct suggestion outcomes ordered by mean x.
var xsByText: [String: [CGFloat]] = [:]
for r in res where (r["r"] as! String) == "text" { xsByText[norm(r["text"] as! String), default: []].append(CGFloat(r["x"] as! Double)) }
let slots = xsByText.keys.sorted { xsByText[$0]!.reduce(0,+)/CGFloat(xsByText[$0]!.count) < xsByText[$1]!.reduce(0,+)/CGFloat(xsByText[$1]!.count) }
let greens: [NSColor] = [NSColor(srgbRed: 0.09, green: 0.40, blue: 0.20, alpha: 1), NSColor(srgbRed: 0.13, green: 0.77, blue: 0.37, alpha: 1), NSColor(srgbRed: 0.52, green: 0.80, blue: 0.09, alpha: 1), NSColor(srgbRed: 0.05, green: 0.58, blue: 0.53, alpha: 1)]
let red = NSColor(srgbRed: 0.94, green: 0.27, blue: 0.27, alpha: 1), grey = NSColor(srgbRed: 0.42, green: 0.45, blue: 0.50, alpha: 1)
let blue = NSColor(srgbRed: 0.24, green: 0.49, blue: 1, alpha: 1)
let s: CGFloat = 3 // output px per pt
let W = 402 * s, cropH = (bottom - top) * s, legendH: CGFloat = 110 * s
let H = cropH + 44 * s + legendH
let out = NSImage(size: NSSize(width: W, height: H))
out.lockFocus()
NSColor.white.setFill(); NSRect(x: 0, y: 0, width: W, height: H).fill()
// Title on top (AppKit origin is bottom-left).
let tAttrs: [NSAttributedString.Key: Any] = [.font: NSFont.boldSystemFont(ofSize: 13 * s), .foregroundColor: NSColor.black]
(title as NSString).draw(at: NSPoint(x: 8 * s, y: H - 30 * s), withAttributes: tAttrs)
let cropRect = NSRect(x: 0, y: H - 44 * s - cropH, width: W, height: cropH)
let src = NSRect(x: 0, y: CGFloat(rep.pixelsHigh) - bottom * scale, width: 402 * scale, height: (bottom - top) * scale)
shot.draw(in: cropRect, from: NSRect(x: src.minX * shot.size.width / CGFloat(rep.pixelsWide), y: src.minY * shot.size.height / CGFloat(rep.pixelsHigh), width: src.width * shot.size.width / CGFloat(rep.pixelsWide), height: src.height * shot.size.height / CGFloat(rep.pixelsHigh)), operation: .copy, fraction: 1)
func toOut(_ x: CGFloat, _ y: CGFloat) -> NSPoint { NSPoint(x: x * s, y: cropRect.maxY - (y - top) * s) }
var counts: [String: Int] = [:]
for r in res {
    let x = CGFloat(r["x"] as! Double), y = CGFloat(r["y"] as! Double)
    let kind = r["r"] as! String
    var c: NSColor
    switch kind {
    case "none": c = red
    case "key": c = grey
    case "skipped": c = blue
    default:
        let t = norm(r["text"] as! String)
        c = slots.firstIndex(of: t).map { greens[$0 % greens.count] } ?? .orange
    }
    counts[kind == "text" ? norm(r["text"] as! String) : kind, default: 0] += 1
    let p = toOut(x, y)
    let cell = NSRect(x: p.x - stepX * s / 2 + 1, y: p.y - stepY * s / 2 + 1, width: stepX * s - 2, height: stepY * s - 2)
    c.withAlphaComponent(kind == "skipped" ? 0.25 : 0.55).setFill(); NSBezierPath(rect: cell).fill()
}
// Legend.
let lAttrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 11 * s), .foregroundColor: NSColor.black]
var items: [(NSColor, String)] = slots.enumerated().map { (greens[$0.offset % greens.count], "slot \($0.offset + 1): \u{201C}\(base)\u{201D} \u{2192} \u{201C}\($0.element)\u{201D} (\(counts[$0.element] ?? 0))") }
items.append((red, "nothing (\(counts["none"] ?? 0))"))
items.append((grey, "a key typed (\(counts["key"] ?? 0))"))
if counts["skipped"] != nil { items.append((blue, "mic, not tapped")) }
var lx: CGFloat = 8 * s, ly = cropRect.minY - 22 * s
for (c, t) in items {
    let w = (t as NSString).size(withAttributes: lAttrs).width + 20 * s
    if lx + w > W { lx = 8 * s; ly -= 18 * s }
    c.withAlphaComponent(0.75).setFill(); NSBezierPath(rect: NSRect(x: lx, y: ly + 2 * s, width: 10 * s, height: 10 * s)).fill()
    (t as NSString).draw(at: NSPoint(x: lx + 14 * s, y: ly), withAttributes: lAttrs)
    lx += w
}
let grid = "grid \(Int(stepX)) x \(Int(stepY)) pt, one tap per cell, cell centred on the tap; y \(Int(top))-\(Int(bottom)) pt of a 402 x 874 pt screen"
(grid as NSString).draw(at: NSPoint(x: 8 * s, y: ly - 18 * s), withAttributes: [.font: NSFont.systemFont(ofSize: 9 * s), .foregroundColor: NSColor.darkGray])
out.unlockFocus()
let png = NSBitmapImageRep(data: out.tiffRepresentation!)!.representation(using: .png, properties: [:])!
try! png.write(to: URL(fileURLWithPath: a[3]))
print(counts)
