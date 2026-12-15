#if os(iOS)
// DictusCore/Sources/DictusCore/Design/AccentTitle.swift
// A title in the accent: blue's gradient text, or a Pro colour's underline (#1248 rule v2).
import SwiftUI

/// Draws a title such as « Dictus Pro » in the accent.
///
/// - On blue, as it ships: the text gradient, `dictusGradientStart` to `dictusGradientEnd`.
/// - On a Pro colour (#1248 rule v2): the label colour (black in light mode, white in dark
///   mode) with a capsule of the colour under the baseline. A pastel drawn as the letters
///   would be 1.9:1 on white; the underline keeps the colour, as a fill, in both modes.
///
/// WHY not a marker behind the letters: tried on the round 2 board and dropped, white
/// letters over a pastel in dark mode fall to about 2:1.
struct AccentTitleModifier: ViewModifier {
    let startPoint: UnitPoint
    let endPoint: UnitPoint

    /// The underline's thickness and its gap under the text, in points.
    static let underlineHeight: CGFloat = 4
    static let underlineGap: CGFloat = 3

    func body(content: Content) -> some View {
        // Reading the theme here makes the title redraw when the colour changes.
        if AccentTheme.shared.drawsBrandBlue {
            content.foregroundStyle(
                LinearGradient(colors: [.dictusGradientStart, .dictusGradientEnd],
                               startPoint: startPoint, endPoint: endPoint)
            )
        } else {
            content
                .foregroundStyle(.primary)
                .padding(.bottom, Self.underlineHeight + Self.underlineGap)
                .background(alignment: .bottom) {
                    Capsule()
                        .fill(Color.dictusAccentSurface)
                        .frame(height: Self.underlineHeight)
                        .accessibilityHidden(true)
                }
        }
    }
}

public extension View {
    /// A title in the accent: the gradient on blue, the label colour underlined in the Pro
    /// colour otherwise (`AccentTitleModifier`).
    func dictusAccentTitle(startPoint: UnitPoint = .topLeading, endPoint: UnitPoint = .bottomTrailing) -> some View {
        modifier(AccentTitleModifier(startPoint: startPoint, endPoint: endPoint))
    }
}
#endif
