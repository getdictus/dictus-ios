// DictusCore/Sources/DictusCore/PadGridHeight.swift
// The key grid's declared height on iPad, from Apple's measured rows in PadKeyboardGeometry
// (#1310, K3 of docs/research/ipad-keyboard/README.md).
import CoreGraphics

/// The key grid's declared height on iPad (#1310, K3), derived from `PadKeyboardGeometry`
/// using the screen's shorter side rather than DeviceKit's diagonal table.
///
/// WHY a dedicated type in DictusCore: the keyboard extension has no test bundle, so keeping
/// the height decision here lets `swift test` pin every iPad size (including models unknown
/// to DeviceKit like the iPad mini A20 Pro, `iPad19,2`), both orientations, native and
/// compatibility hosts, and the unchanged iPhone guard.
///
/// WHY four rows for now: Dictus's pages have four rows on every iPad until K4b adds the 13"
/// number row. `rowCount` still passes through so K4b can request five rows on 13" without
/// reshaping this API.
public struct PadGridHeight: Equatable, Sendable {
    /// The iPad size class read from the screen's shorter side (mini < 800, 11" < 1000, 13").
    public let size: PadKeyboardSize
    /// The keyboard's orientation.
    public let orientation: KeyPlaneOrientation
    /// The number of key rows the grid height is computed for (4 until K4b).
    public let rowCount: Int
    /// The key grid height under Dictus's 52 pt toolbar (`PadKeyboardGeometry.gridHeight(rows:)`).
    public let gridHeight: CGFloat

    public init(
        size: PadKeyboardSize,
        orientation: KeyPlaneOrientation,
        rowCount: Int,
        gridHeight: CGFloat
    ) {
        self.size = size
        self.orientation = orientation
        self.rowCount = rowCount
        self.gridHeight = gridHeight
    }

    /// The total keyboard height declared to iPadOS: grid plus the fixed 52 pt toolbar.
    /// iPadOS adds its own 75 pt shortcut/bottom chrome above and below this frame.
    public var declaredHeight: CGFloat {
        gridHeight + KeyboardToolbarMetrics.barHeight
    }

    /// Four rows on every iPad in K3; K4b brings five rows on the 13" iPad.
    public static let defaultRowCount = 4

    /// Resolves the iPad key grid height for `device`, or returns nil on any non-iPad.
    ///
    /// `screen` is an autoclosure evaluated only when `device.isIPad` is true, so every iPhone
    /// stops at the hardware check without touching the screen and keeps its existing height
    /// path byte for byte. Native and compatibility hosts on iPad receive the exact same height.
    public static func resolve(
        device: DeviceCapabilities,
        screen: @autoclosure () -> CGSize,
        isLandscape: Bool,
        rowCount: Int? = nil
    ) -> PadGridHeight? {
        resolve(
            isIPad: device.isIPad,
            screen: screen(),
            isLandscape: isLandscape,
            rowCount: rowCount
        )
    }

    /// Same resolution from a precomputed hardware `isIPad` flag (`DeviceCapabilities.isIPad`).
    public static func resolve(
        isIPad: Bool,
        screen: @autoclosure () -> CGSize,
        isLandscape: Bool,
        rowCount: Int? = nil
    ) -> PadGridHeight? {
        guard isIPad else { return nil }
        let screenSize = screen()
        guard screenSize.width > 0, screenSize.height > 0 else { return nil }
        let padSize = PadKeyboardSize.forScreen(screenSize)
        let orientation: KeyPlaneOrientation = isLandscape ? .landscape : .portrait
        let rows = rowCount ?? defaultRowCount
        let grid = PadKeyboardGeometry.apple(padSize, orientation).gridHeight(rows: rows)
        return PadGridHeight(size: padSize, orientation: orientation, rowCount: rows, gridHeight: grid)
    }

    /// Returns the resolved iPad grid height when present, or `today` unchanged otherwise.
    public static func gridHeight(today: @autoclosure () -> CGFloat, resolved: PadGridHeight?) -> CGFloat {
        resolved?.gridHeight ?? today()
    }
}
