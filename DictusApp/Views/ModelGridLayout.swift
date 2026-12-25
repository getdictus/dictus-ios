// DictusApp/Views/ModelGridLayout.swift
// Column rules of the iPad Models grid (#1179, #1348).
import SwiftUI

/// The sizes the iPad design study gives the Models grid (choice 5).
enum ModelGridLayout {
    static let minimumCardWidth: CGFloat = 300

    /// The widest the grid gets: three columns, never four.
    static let maxContentWidth: CGFloat = 1100

    static let spacing: CGFloat = 16

    /// As many columns as fit at `minimumCardWidth`; one at the accessibility text sizes,
    /// where the corner buttons alone take most of a 300 pt card.
    static func columns(for size: DynamicTypeSize) -> [GridItem] {
        let item: GridItem.Size = size.isAccessibilitySize ? .flexible() : .adaptive(minimum: minimumCardWidth)
        return [GridItem(item, spacing: spacing, alignment: .top)]
    }
}
