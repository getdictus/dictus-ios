// DictusCore/Sources/DictusCore/TrackpadFinger.swift
// Which finger the space-bar trackpad follows while it is on (#950).
import CoreGraphics

/// The finger that started the space-bar trackpad, the only one it follows while it is on
/// (#950, behind the « Trackpad : un seul doigt » Experiments switch,
/// `KeyboardFeatureSettings.isTrackpadOwnFingerEffective`).
///
/// Every other finger is ignored: its moves move nothing, and its lift does not end the
/// trackpad. The keyboard view also gives it no haptic and types nothing for it.
///
/// The rule is Hex's (https://github.com/anomalyco/hex, branch `dev` at 5f009c91, MIT
/// License, Copyright (c) 2026 Christopher Langton): `FullKeyboardEngine.touchBegan` returns
/// before registering a touch that lands while the trackpad is on, so its `touchMoved` and
/// `touchEnded` find no touch of that id and do nothing; the trackpad's state lives in the
/// one touch that held the space bar (`FullKeyboardEngine+Trackpad.swift`). The rule was
/// re-implemented here, not copied: Dictus's trackpad is a UIKit controller fed by a view.
///
/// One case Hex does not have, seen in the #950 simulator run: with a second finger held,
/// the thumb lifting reached the keyboard as the *other* touch object ending where the thumb
/// was, and the trackpad's own touch object then slid to where the second finger was. Develop
/// follows the object, so the cursor followed the second finger up four lines
/// (docs/research/950-spacebar-trackpad, §1.6). Two fingers are never at the same point, so a
/// touch that lifts where the trackpad's finger was last seen is that finger lifting, whatever
/// object UIKit names it with.
///
/// Generic over the touch's identity so it can be tested without UIKit: the keyboard uses
/// `ObjectIdentifier` of its `UITouch`.
public struct TrackpadFinger<ID: Hashable> {

    /// How close a lift must be to the trackpad finger's last point to be that finger's: the
    /// simulator reported exactly the same point.
    public static var handOffDistance: CGFloat { 1 }

    /// The finger that started the trackpad. Nil when the view did not know it: the first
    /// finger that moves or lifts is then taken as the trackpad's, and kept.
    public private(set) var owner: ID?

    /// Where the trackpad's finger was last seen.
    public private(set) var lastPoint: CGPoint

    /// - Parameters:
    ///   - owner: the finger holding the space bar, when the view knows it.
    ///   - point: where the trackpad starts.
    public init(owner: ID?, at point: CGPoint) {
        self.owner = owner
        lastPoint = point
    }

    /// Finger `id` moved to `point`: whether it is the trackpad's, whose move the cursor
    /// follows. Any other finger: false, and nothing changes.
    public mutating func follows(_ id: ID, at point: CGPoint) -> Bool {
        if owner == nil { owner = id }
        guard id == owner else { return false }
        lastPoint = point
        return true
    }

    /// Finger `id` lifted at `point`: whether that ends the trackpad. True for the trackpad's
    /// own finger, and for a finger lifting where the trackpad's was last seen (the hand-off
    /// above); false for any other.
    public mutating func isLifted(by id: ID, at point: CGPoint) -> Bool {
        if owner == nil { owner = id }
        if id == owner { return true }
        return hypot(point.x - lastPoint.x, point.y - lastPoint.y) <= Self.handOffDistance
    }
}
