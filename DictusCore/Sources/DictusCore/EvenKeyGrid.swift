// DictusCore/Sources/DictusCore/EvenKeyGrid.swift
// The size of a key's cell on the even grid, where Apple's key plane does not apply.
import CoreGraphics

/// The key grid that shares its width and height evenly: a floating iPad keyboard, the digit
/// row's five rows, or a grid `KeyPlaneGeometry` cannot lay out.
public enum EvenKeyGrid {

    /// No cell is smaller than this in either direction. Every key on screen is many times
    /// larger, so it only acts while the grid has no real size yet.
    public static let minimumSide: CGFloat = 1

    /// The size of a key `units` wide, in a row of `rowUnits`, on a page of `rowCount` rows.
    ///
    /// WHY the floor (#1367): switching to Dictus from Apple's floating keyboard lays the grid
    /// out once with its height but no width. One point is kept off the width against
    /// rounding, so that pass asked for cells of (0 - 1) / 10 = -0.1 pt, and
    /// `UICollectionViewFlowLayout` raises on a negative size, which killed the extension. The
    /// view asks again as soon as it has its width.
    public static func cellSize(units: CGFloat, rowUnits: CGFloat, rowCount: Int, in grid: CGSize) -> CGSize {
        let width = rowUnits > 0 ? units * ((grid.width - 1) / rowUnits) : 0
        let height = rowCount > 0 ? grid.height / CGFloat(rowCount) : 0
        return CGSize(width: max(minimumSide, width), height: max(minimumSide, height))
    }
}
