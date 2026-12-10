// stack.swift: stacks PNGs vertically into one sheet. Throwaway, not product code.
//   stack <out.png> <in1.png> <in2.png> ...
import AppKit
let a = CommandLine.arguments
let reps = a.dropFirst(2).map { NSBitmapImageRep(data: try! Data(contentsOf: URL(fileURLWithPath: $0)))! }
let w = reps.map(\.pixelsWide).max()!, h = reps.map(\.pixelsHigh).reduce(0, +)
let out = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: out)
NSColor.white.setFill(); NSRect(x: 0, y: 0, width: w, height: h).fill()
var y = h
for r in reps { y -= r.pixelsHigh; r.draw(in: NSRect(x: 0, y: y, width: r.pixelsWide, height: r.pixelsHigh)) }
NSGraphicsContext.restoreGraphicsState()
try! out.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: a[1]))
