// DictusCore/Sources/DictusCore/TwoSymbolFlick.swift
// A flick down on an iPad two-symbol key types its upper symbol (#1354).
import CoreGraphics

/// Whether a finger moving on a two-symbol key is flicking it down, and how far.
///
/// Only a move that goes down more than it goes sideways is a flick, and only a flick keeps
/// the key whatever the finger passes over. Any other move is a slide, read as on every other
/// key: `KeyBorderCushion`, then the key under the finger.
public enum TwoSymbolFlick {
    /// Points down that a tap may drift before the flick starts.
    static let deadZone: CGFloat = 6
    /// Points from there to a whole flick. The lift types the upper symbol past half of it,
    /// 18 pt below where the finger landed.
    static let travel: CGFloat = 24

    /// How much of the flick is done, 0 to 1, or nil when the move is not one. Both points are
    /// in the same coordinates, `landing` being where the finger came down on the key.
    public static func progress(from landing: CGPoint, to point: CGPoint) -> CGFloat? {
        let down = point.y - landing.y
        guard down > deadZone, down > abs(point.x - landing.x) else { return nil }
        return min((down - deadZone) / travel, 1)
    }
}
