// DictusCore/Sources/DictusCore/KeyBorderCushion.swift
// A tap that drifts a little past its key's border still types that key (#1089).
import CoreGraphics
import Foundation

/// How far past its key's border a finger may drift before the key under it takes over.
///
/// A letter is typed on touch-up, and between touch-down and touch-up the finger moves:
/// a thumb rolls as it lifts, a quick tap glances. Until #1089 every move re-read the key
/// under the finger, so a tap that landed near a border and drifted 1 pt across it typed
/// the neighbour. Users read a letter that does not come out as having to "press harder"
/// than on Apple's keyboard, whose taps are pressed still.
///
/// Apple's keyboard keeps the key the finger went down on through a cushion past its
/// border. Measured on Apple's French AZERTY (iOS 26.5 simulator, iPhone 17, 2026-12-01,
/// keys 39.5 pt wide and 54 pt tall, 20 taps each starting 6 pt inside a key's edge and
/// sliding over 50 ms): sideways it kept the key 10 pt past the border and typed the
/// neighbour 14 pt past it; downward it kept the key 10 pt past and typed the row below
/// 18 pt past. Dictus typed the neighbour 1 pt past the side border and about 3 pt past
/// the bottom one. The cushion sits inside both of Apple's bounds.
///
/// Hex keeps a touch on its key through a few points of border drift for the same reason
/// (anomalyco/hex `f5f73978`, `borderCushion`); the value here is Apple's, measured above.
public enum KeyBorderCushion {

    /// Points past the key's border within which the finger still means that key.
    public static let reach: CGFloat = 12

    /// Whether a finger at `point` still holds the key whose touch target is `frame`:
    /// inside it, or no further than `reach` from its nearest edge (corners included, by
    /// straight-line distance).
    public static func holds(_ frame: CGRect, at point: CGPoint) -> Bool {
        let dx = max(frame.minX - point.x, 0, point.x - frame.maxX)
        let dy = max(frame.minY - point.y, 0, point.y - frame.maxY)
        return hypot(dx, dy) <= reach
    }
}
