// DictusKeyboard/Vendored/Views/TallReturnKey.swift
// The 13" iPad's return key on AZERTY and QWERTZ: one keycap over rows 2 and 3 (#1355).

import DictusCore
import UIKit

/// The page has two return keys, one ending each row, and both type a return. The upper one
/// draws the whole keycap; the lower one draws nothing.
enum TallReturnPart: Equatable {
    case upper(TallReturnShape)
    case lower
}

/// The keycap's outline: as wide as its row on top, then `step` narrower on the left.
struct TallReturnShape: Equatable {
    /// How much further in the lower part starts.
    let step: CGFloat
    /// Height of the lower part, one keycap.
    let lowerHeight: CGFloat
    /// Height of the wide part, down to the bottom of row 2's keycaps.
    let upperHeight: CGFloat

    /// The two keycaps' slots, from the key plane.
    init(upper: KeyPlaneSlot, lower: KeyPlaneSlot) {
        step = lower.cap.minX - upper.cap.minX
        lowerHeight = lower.cap.height
        upperHeight = upper.cap.height
    }

    func path(in rect: CGRect, cornerRadius radius: CGFloat) -> CGPath {
        let path = CGMutablePath()
        let inner = min(radius, step / 2)
        let notch = CGPoint(x: rect.minX + step, y: rect.minY + upperHeight)
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addArc(tangent1End: CGPoint(x: rect.maxX, y: rect.minY), tangent2End: CGPoint(x: rect.maxX, y: rect.maxY), radius: radius)
        path.addArc(tangent1End: CGPoint(x: rect.maxX, y: rect.maxY), tangent2End: CGPoint(x: notch.x, y: rect.maxY), radius: radius)
        path.addArc(tangent1End: CGPoint(x: notch.x, y: rect.maxY), tangent2End: notch, radius: radius)
        path.addArc(tangent1End: notch, tangent2End: CGPoint(x: rect.minX, y: notch.y), radius: inner)
        path.addArc(tangent1End: CGPoint(x: rect.minX, y: notch.y), tangent2End: CGPoint(x: rect.minX, y: rect.minY), radius: inner)
        path.addArc(tangent1End: CGPoint(x: rect.minX, y: rect.minY), tangent2End: CGPoint(x: rect.midX, y: rect.minY), radius: radius)
        path.closeSubpath()
        return path
    }
}
