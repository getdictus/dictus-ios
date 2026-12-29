// Replay for #1404 (scratch, not in the repo): the same finger paths through develop's and the PR's TrackpadCursor.
// Host: the unit tests' LineHost (iPadOS 27.2's UITextView: 40 characters before the caret, its own line after it).
// Unlike the unit tests, the keyboard's looks at +30 and +120 ms also run between two slow moves, as in the app.
import CoreGraphics
import CoreText
import Foundation
var debug = false
var showsBelow = false // the host also shows the two lines after the caret's
var how = ""
var jumpAt = -1 // the move that first took the caret to a line below
let font = CTFontCreateUIFontForLanguage(.system, 17, nil)!
var widths: [Character: CGFloat] = [:]
func width(_ c: Character) -> CGFloat {
    if let w = widths[c] { return w }
    let a = CFAttributedStringCreate(nil, String(c) as CFString, [kCTFontAttributeName: font] as CFDictionary)!
    let w = CGFloat(CTLineGetTypographicBounds(CTLineCreateWithAttributedString(a), nil, nil, nil)); widths[c] = w; return w
}
final class LineHost {
    let text = Array((1...5).map { "Line \($0) has some words in it" }.joined(separator: "\n")); var caret = 69
    var context: (before: String, after: String) {
        var end = text[caret...].firstIndex(of: "\n") ?? text.count
        if showsBelow { for _ in 0..<2 where end < text.count { end = text[(end + 1)...].firstIndex(of: "\n") ?? text.count } }
        return (String(text[max(0, caret - 40)..<caret]), String(text[caret..<end]))
    }
    func move(by o: Int) { if (0...text.count).contains(caret + o) { caret += o } }
    var place: String { let l = String(text[..<caret]).components(separatedBy: "\n"); return "\(l.count):\(l.last!.count)" }
}
struct Move { var dx, dy, dt: Double } // dt in ms, since the move before (the first: since the trackpad's start)
func play(_ moves: [Move], _ pace: TrackpadCursor.Pace) -> String {
    how = "stays"; jumpAt = -1
    let host = LineHost(), c = host.context
    let state = TrackpadCursor.State(before: c.before, after: c.after, wrapWidth: 716, lineHeight: 20.3, width: width)
    var g = TrackpadCursor.Gesture(state: state, at: .zero, time: 0, pace: pace); var t = 0.0, p = CGPoint.zero, looks: [Double] = []
    func look(until end: Double) { while let l = looks.first, l < end { looks.removeFirst(); host.move(by: g.refresh(at: l, context: { host.context }, width: width)) } }
    for (index, m) in moves.enumerated() {
        t += m.dt / 1000; look(until: t); p.x += m.dx; p.y += m.dy
        let was = host.place.prefix(1), s = g.state, known = s.layout.rows.count - 1 > s.layout.row(of: s.cursor)
        let bottom = known ? CGFloat(s.layout.row(of: s.cursor) + 1) * s.layout.lineHeight : CGFloat(s.layout.rows.count) * s.layout.lineHeight
        host.move(by: g.move(to: p, at: t, context: { host.context }, width: width))
        let past = bottom - s.point.y // before the move, how far above the row's lower edge the point was
        if host.place.prefix(1) > was, how == "stays" {
            jumpAt = index
            how = (known ? "edge of a known row" : TrackpadCursor.isVertical(g.path) ? "vertical drag past the known text" : "slant rule past the known text") + String(format: ", at %.0f ms, point %.2f pt above the edge before the move, moved %.2f down", t * 1000, past, m.dy * g.lastVerticalGain)
        }
        if debug { print(String(format: "    t=%.1f move (%.2f, %.2f) dt=%.1f -> point y=%.2f, caret %@", t * 1000, m.dx, m.dy, m.dt, g.state.point.y, host.place)) }
        looks = [t + 0.03, t + 0.12]
    }
    look(until: t + 0.05); host.move(by: g.lift(at: t + 0.05)); return host.place
}
/// A finger path (points from the start), reported with positions rounded to `grain` (0: exact) from a start at `phase`.
func path(_ pts: [CGPoint], _ dts: [Double], grain: Double, phase: CGPoint = .zero) -> [Move] {
    func r(_ v: Double) -> Double { grain == 0 ? v : (v / grain).rounded() * grain }
    var last = CGPoint(x: r(phase.x), y: r(phase.y))
    return zip(pts, dts).map { q, dt in let n = CGPoint(x: r(phase.x + q.x), y: r(phase.y + q.y)); defer { last = n }; return Move(dx: n.x - last.x, dy: n.y - last.y, dt: dt) }
}
let paces: [(String, TrackpadCursor.Pace)] = [("off", .hex), ("on", .apple)]
switch CommandLine.arguments[1] {
case "file": // lines: "dx,dy,dt dx,dy,dt ..."
    debug = CommandLine.arguments.count > 3
    showsBelow = ProcessInfo.processInfo.environment["KNOWN"] == "1"
    for l in try! String(contentsOfFile: CommandLine.arguments[2], encoding: .utf8).split(separator: "\n") {
        let m = l.split(separator: " ").map { s -> Move in let v = s.split(separator: ",").map { Double($0)! }; return Move(dx: v[0], dy: v[1], dt: v[2]) }
        print(paces.map { n, p in if debug { print("  switch \(n)") }; return n + "=" + play(m, p) + " [" + how + "]" }.joined(separator: " ; "))
    }
case "grid": // the gesture at fixed cadences, exact and rounded, then mixed times around 50 ms (each gap 48 or 52)
    let pts = (1...4).map { CGPoint(x: -13 * Double($0), y: 5.07 * Double($0)) } + [CGPoint(x: -49, y: 21.45)]
    for grain in [0, 0.5, 1.0] {
        for dt in [17.0, 40, 49, 52, 60] { print("grain \(grain) | \(Int(dt)) ms | " + paces.map { play(path(pts, [812] + Array(repeating: dt, count: 4), grain: grain), $0.1) }.joined(separator: " ")) }
        for k in 0..<16 { let d = (0..<4).map { k >> $0 & 1 == 1 ? 52.0 : 48 }; print("grain \(grain) | " + d.map { String(Int($0)) }.joined(separator: ",") + " | " + paces.map { play(path(pts, [812] + d, grain: grain), $0.1) }.joined(separator: " ")) }
    }
case "wide": // one line a case: family, cadence, longest gap after the first move, slope of the whole drag, grain, then per switch the final line and the slope so far when it left line 3
    var cad: [(String, [Double])] = [8.0, 17, 33, 49, 52, 70, 90].map { ("\(Int($0))", [$0]) }
    cad += [("mixed50", [52, 48]), ("mixed50", [52, 48, 48, 48]), ("mixed50", [52, 17, 17, 17, 17, 17]), ("mixed50", [48, 52, 52, 48, 52]), ("mixed100", [98, 102]), ("mixed100", [102, 17, 17, 17, 17, 17]), ("mixed100", [95, 99, 98])]
    struct Shape { let name: String; let parts: [(dx: Double, dy: Double)]; var gap = 0.0 }
    var shapes: [Shape] = []
    for a in [8.0, 14, 18, 20, 21, 21.4, 21.7, 21.95] { for l in [40.0, 60, 80, 120] { shapes.append(Shape(name: "straight", parts: [(l, l * tan(a * .pi / 180))])) } }
    for l in [60.0, 80, 120] { for total in [14.0, 18, 21, 21.9] { for first in [0.4, 0.7] { for share in [0.1, 0.25, 0.45] { let d = l * tan(total * .pi / 180)
        for gap in [0.0, 52, 90] { shapes.append(Shape(name: "steep at the end", parts: [(l * first, d * share * first / 0.7), (l * (1 - first), d * (1 - share * first / 0.7))], gap: gap)) }
        shapes.append(Shape(name: "steep at the start", parts: [(l * (1 - first), d * (1 - share * first / 0.7)), (l * first, d * share * first / 0.7)])) } } } }
    for shape in shapes { for (name, pat) in cad { for step in [2.0, 5, 13] { for side in [-1.0, 1] {
        var pts: [CGPoint] = [], dts: [Double] = [], o = CGPoint.zero, k = 0
        for (i, part) in shape.parts.enumerated() { let n = max(1, Int(part.dx / step))
            for j in 1...n { pts.append(CGPoint(x: o.x + side * part.dx * Double(j) / Double(n), y: o.y + part.dy * Double(j) / Double(n))); dts.append(k == 0 ? 812 : j == 1 && i == 1 && shape.gap > 0 ? max(shape.gap, pat[k % pat.count]) : pat[k % pat.count]); k += 1 }
            o = pts.last! }
        let whole = atan2(o.y, abs(o.x)) * 180 / .pi
        for grain in [0.0, 1.0 / 3, 0.5, 1] { for ph in (grain == 0 ? [0.0] : [0, 0.35, 0.7]) { let m = path(pts, dts, grain: grain, phase: CGPoint(x: ph * grain, y: (1 - ph) * grain * 0.9))
            print(shape.name, name, Int(dts.dropFirst().max() ?? 0), String(format: "%.1f", whole), String(format: "%.2f", grain), paces.map { let e = play(m, $0.1).prefix(1); let q = jumpAt < 0 ? 0 : atan2(pts[jumpAt].y, abs(pts[jumpAt].x)) * 180 / .pi; return "\(e)," + String(format: "%.2f", q) }.joined(separator: "|"), "l\(Int(abs(o.x))) step\(Int(step)) side\(Int(side)) ph\(ph) gap\(Int(shape.gap)) d1=\(String(format: "%.1f", shape.parts[0].dx)),\(String(format: "%.1f", shape.parts[0].dy))", separator: ";")
        } } } } } }
case "limits": // what the rule misses: the lowest slope that still reaches the line below, then a slant after a short stop
    func steady(_ dx: Double, _ dy: Double, _ n: Int, from o: CGPoint = .zero) -> [CGPoint] { (1...n).map { CGPoint(x: o.x + dx * Double($0) / Double(n), y: o.y + dy * Double($0) / Double(n)) } }
    for length in [45.0, 50, 60, 75, 90, 120] { for (n, p) in paces { var lowest = "none"
        for tenth in stride(from: 210, through: 300, by: 1) { let m = path(steady(length, length * tan(Double(tenth) / 10 * .pi / 180), Int(length / 2)), [812] + Array(repeating: 16.7, count: Int(length / 2) - 1), grain: 0.5)
            if play(m, p).first != "3" { lowest = String(Double(tenth) / 10); break } }
        print("lowest slope, \(Int(length)) pt along at 120 pt/s, \(n): \(lowest)") } }
    for stop in [40.0, 60, 80, 99, 101, 150] { for (n, p) in paces { var ok: [String] = []
        for flat in [6.0, 10, 14, 20, 30, 40] { let a = steady(-flat, 0, Int(flat / 2)), pts = a + steady(-60, 30, 30, from: a.last!)
            let m = path(pts, [812] + Array(repeating: 16.7, count: a.count - 1) + [stop] + Array(repeating: 16.7, count: 29), grain: 0.5)
            if play(m, p).first != "3" { ok.append(String(Int(flat))) } }
        print("60 by 30 after a stop of \(Int(stop)) ms, \(n): reaches the line below after a flat run of \(ok.isEmpty ? "none" : ok.joined(separator: ", ")) pt") } }
case "issue": // 60 by 30 pt, steady, both ways: read at 60 or 120 Hz, reported when the rounded position changes; how many start phases reach line 4
    for hz in [60.0, 120] { for grain in [0.0, 1.0 / 3, 0.5, 1] { for (n, p) in paces { var out: [String] = []
        for speed in [5.0, 6, 7, 8, 9, 10, 11, 12, 14, 16, 18, 20, 22, 25, 30, 40, 60, 80, 120, 200, 400] { var ok = 0, all = 0
            for side in [-1.0, 1] { for px in [0.0, 0.2, 0.4, 0.6, 0.8] { for py in [0.0, 0.3, 0.6, 0.9] {
                func r(_ v: Double) -> Double { grain == 0 ? v : (v / grain).rounded() * grain }
                let o = CGPoint(x: px * grain, y: py * grain); var last = CGPoint(x: r(o.x), y: r(o.y)), lastT = -800.0, m: [Move] = []
                for i in 1...Int((60 / speed * hz).rounded(.up)) { let s = min(Double(i) / hz, 60 / speed), q = CGPoint(x: r(o.x + side * speed * s), y: r(o.y + speed / 2 * s))
                    if q != last { m.append(Move(dx: q.x - last.x, dy: q.y - last.y, dt: s * 1000 - lastT)); last = q; lastT = s * 1000 } }
                all += 1; ok += play(m, p).first == "4" || play(m, p).first == "5" ? 1 : 0
            } } }
            out.append("\(Int(speed)):" + (ok == all ? "ok" : "\(ok)/\(all)")) }
        print("\(Int(hz)) Hz, \(String(format: "%.2f", grain)) pt, \(n) |", out.joined(separator: " ")) } } }
case "finger": // a real finger at a steady speed and slope, read at 60 or 120 Hz, reported when the rounded position changes
    for hz in [60.0, 120] { for speed in [8.0, 12, 16, 20, 25, 30, 40, 60, 100, 200] { for tenth in stride(from: 100, through: 250, by: 2) { let a = Double(tenth) / 10 * .pi / 180
        for total in [40.0, 60, 90] { for side in [-1.0, 1] { for grain in [1.0 / 3, 0.5, 1] { for ph in [0.0, 0.3, 0.6] {
            func r(_ v: Double) -> Double { (v / grain).rounded() * grain }
            let o = CGPoint(x: ph * grain, y: (1 - ph) * grain * 0.9); var last = CGPoint(x: r(o.x), y: r(o.y)), lastT = -800.0, m: [Move] = []
            for i in 1...Int(total / speed * hz) { let s = Double(i) / hz, q = CGPoint(x: r(o.x + side * speed * s), y: r(o.y + speed * tan(a) * s))
                if q != last { m.append(Move(dx: q.x - last.x, dy: q.y - last.y, dt: s * 1000 - lastT)); last = q; lastT = s * 1000 } }
            print("\(Int(hz))Hz", Int(speed), Double(tenth) / 10, total, side, String(format: "%.2f", grain), ph, play(m, .hex).prefix(1), play(m, .apple).prefix(1))
        } } } } } } }
default: // sweep: straight drags of one real slope; prints one line a case, the caret's line only
    // slope 5 to 25 degrees, 2 to 16 pt along a move, 40 to 120 pt in all, both ways, five cadences and five mixed ones, three grains, start phases
    let patterns: [(String, [Double])] = [("17", [17]), ("40", [40]), ("49", [49]), ("52", [52]), ("60", [60]), ("52,48", [52, 48]), ("52,48,48", [52, 48, 48]), ("52,48x3", [52, 48, 48, 48]), ("52,48x5", [52, 48, 48, 48, 48, 48]), ("52,17x7", [52, 17, 17, 17, 17, 17, 17, 17])]
    for (name, pat) in patterns { for tenth in stride(from: 50, through: 250, by: 2) { let slope = tan(Double(tenth) / 10 * .pi / 180)
        for step in [2.0, 3, 5, 8, 13, 16] { for total in [40.0, 60, 80, 120] { let n = Int(total / step); if n < 2 { continue }
            for side in [-1.0, 1] { for grain in [0, 1.0 / 3, 0.5, 1] { for ph in (grain == 0 ? [0.0] : [0, 0.35, 0.7]) { for shift in 0..<min(pat.count, 3) {
                let pts = (1...n).map { CGPoint(x: side * step * Double($0), y: step * slope * Double($0)) }
                let dts = [812] + (1..<n).map { pat[($0 + shift) % pat.count] }
                let m = path(pts, dts, grain: grain, phase: CGPoint(x: ph * grain, y: (1 - ph) * grain * 0.9))
                print(name, Double(tenth) / 10, step, total, side, String(format: "%.2f", grain), ph, shift, play(m, .hex).prefix(1), play(m, .apple).prefix(1))
            } } } } } } } }
}
