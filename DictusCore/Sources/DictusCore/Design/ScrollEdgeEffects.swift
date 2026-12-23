#if canImport(UIKit)
// DictusCore/Sources/DictusCore/Design/ScrollEdgeEffects.swift
import UIKit

public extension UIScrollView {
    /// Hides the four scroll edge effects of iOS 26, for a scroll view inside the keyboard.
    ///
    /// iOS 26 and later soften and blur a scroll view's edges where it meets glass. In the
    /// keyboard that means:
    ///
    /// - on the key grid, a collection view that never scrolls, a paler band across the keyboard
    ///   under the toolbar, with the tops of the first row blurred (iOS 27, #1336 and #991);
    /// - on the emoji panel, blurred emoji and section names (TestFlight build 32);
    /// - on the accent popup, blurred letters (iOS 27, #884).
    ///
    /// Nothing sits over these scroll views, so they need no edge effect. Outside a keyboard it
    /// does not show, so a snapshot of these views proves nothing.
    func hideEdgeEffects() {
        guard #available(iOS 26.0, *) else { return }
        for edge in [topEdgeEffect, bottomEdgeEffect, leftEdgeEffect, rightEdgeEffect] {
            edge.isHidden = true
        }
    }
}
#endif
