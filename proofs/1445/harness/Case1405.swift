import CoreGraphics
import XCTest
@testable import DictusCore
final class Case1405Tests: XCTestCase {
    func testCases() {
        let line3 = [String(repeating: "a", count: 100), String(repeating: "b", count: 100), String(repeating: "c", count: 100)]
        for pace in [TrackpadCursor.Pace.apple, .hex] {
            let all = Array(line3.joined(separator: "\n")); var caret = 202 + 10; let w: (Character) -> CGFloat = { _ in 4 }
            func ctx() -> (before: String, after: String) {
                var a = caret, b = caret
                while a > 0, all[a - 1] != "\n" { a -= 1 }; while b < all.count, all[b] != "\n" { b += 1 }
                return (String(all[a..<caret]), String(all[caret..<b]))
            }
            var g = TrackpadCursor.Gesture(state: .init(before: ctx().before, after: ctx().after, wrapWidth: 1000, lineHeight: 20, width: w), at: .zero, time: 0, pace: pace)
            let y0 = g.state.point.y; var crossed = false
            for (p, t) in [(CGPoint(x: 25, y: 0), 0.7), (CGPoint(x: 50, y: 0), 0.7 + 1/120.0), (CGPoint(x: 50, y: -22), 0.7 + 3/120.0)] { caret += g.move(to: p, at: t, context: ctx, width: w); crossed = crossed || g.state.crossing != nil }
            let up = y0 - g.state.point.y
            for i in 1...4 { caret += g.refresh(at: 0.72 + 0.03 * Double(i), context: ctx, width: w) }
            caret += g.lift(at: 0.9)
            print("\(ProcessInfo.processInfo.environment["TAG"] ?? "") CASE1 \(pace) up=\(up) requested=\(crossed) line=\(all[..<caret].filter { $0 == "\n" }.count + 1) col=\(caret - (all[..<caret].lastIndex(of: "\n").map { $0 + 1 } ?? 0))")
            let l = String(repeating: "a", count: 80)
            let before = (Array(repeating: l, count: 4) + [String(l.prefix(10))]).joined(separator: "\n"), after = ([String(l.dropFirst(10))] + Array(repeating: l, count: 3)).joined(separator: "\n")
            for mid in [false, true] {
                var h = TrackpadCursor.Gesture(state: .init(before: before, after: after, wrapWidth: 1000, lineHeight: 20, width: w), at: .zero, time: 0, pace: pace)
                let y = h.state.point.y
                for (p, k) in [(CGPoint(x: 30, y: 0), 0), (CGPoint(x: 60, y: 0), 1)] + (mid ? [(CGPoint(x: 60, y: -12), 3)] : []) + [(CGPoint(x: 60, y: -24), 5)] { _ = h.move(to: p, at: 0.7 + Double(k) / 120, context: { (before, after) }, width: w) }
                print("\(ProcessInfo.processInfo.environment["TAG"] ?? "") CASE2 \(pace) mid=\(mid) up=\(y - h.state.point.y) row=\(h.state.layout.row(of: h.state.cursor))")
            }
        }
    }
}
