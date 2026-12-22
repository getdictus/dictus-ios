// DictusApp/Views/GlassCloseLabel.swift
// The label of the close crosses that float over a screen with no navigation bar.
import SwiftUI
import DictusCore

/// A cross on a glass circle, tappable over the whole circle and at least 44 × 44 pt.
///
/// WHY the content shape is set here and not left to each button (#1335): without it, on
/// iOS 26.5, the button's element is the 14 × 14 pt symbol and not the 44 pt circle drawn
/// around it, and no tap on the Pro hub's cross closed the screen. On iOS 27.2 the same
/// button answers over the whole circle.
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

    /// Where a screen puts this cross: top left on an iPhone, top right on an iPad (#1163).
    ///
    /// WHY: in a window, iPadOS draws its window controls (close, minimise, tile) at the
    /// top left, over anything there, and a tap meant for the cross reaches them instead:
    /// on the recording screen it could close the app (#1335).
    ///
    /// WHY the hardware identifier: the same rule as `DeviceNoun` (#612).
    static let corner: Alignment = DeviceCapabilities.current().isIPad ? .topTrailing : .topLeading
}
