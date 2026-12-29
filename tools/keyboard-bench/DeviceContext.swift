// tools/keyboard-bench/DeviceContext.swift
// Stands in for DictusKeyboard/Vendored/Models/DeviceContext.swift, which needs
// DeviceKit, a package the bench does not build. The layout code asks it two
// questions: is this an iPad (no), and is it landscape (no). The bench replays an
// iPhone 17 held upright, so those are its real answers, not placeholders.
import UIKit

struct DeviceContext {
    static let current = DeviceContext()
    let isLandscape = false
    let isPad = false
    let isHardwareIPad = false
    let padScreenSize: CGSize? = nil
    let isLargeIPad = false

    func shouldUseIPadLayout(traitCollection: UITraitCollection) -> Bool { false }
}
