// DictusApp/Views/GlassCloseLabel.swift
// The label of the close crosses that float over a screen with no navigation bar.
import SwiftUI
import DictusCore

/// A cross on a glass circle, tappable over the whole circle and at least 44 × 44 pt.
///
/// WHY the content shape is set here and not left to each button (#1335): a SwiftUI
/// button answers only where its label is hit-testable, and on iOS 26 neither the frame
/// around a symbol nor `glassEffect` is. The Pro hub's cross was a 14 × 14 pt target
/// drawn as a 44 pt circle, and on iOS 26.5 no tap on it closed the screen. iOS 27
/// counts the glass, which is why the same button worked there.
struct GlassCloseLabel: View {
    var font: Font = .body.weight(.semibold)
    var color: Color = .dictusAccent
    var diameter: CGFloat = 44

    var body: some View {
        Image(systemName: "xmark")
            .font(font)
            .foregroundColor(color)
            .frame(width: diameter, height: diameter)
            .dictusGlass(in: Circle())
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Circle())
    }
}
