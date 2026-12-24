// DictusCore/Sources/DictusCore/PadGridHeight.swift
// The key grid's declared height on iPad, from Apple's measured rows in PadKeyboardGeometry
// (#1310, K3 of docs/research/ipad-keyboard/README.md).
import CoreGraphics

/// Host presentation idiom passed by `KeyboardHeightProvider` into `PadGridHeight.decideGridHeight`.
///
/// Native iPad apps report `.pad` in `UITraitCollection.userInterfaceIdiom`, while iPhone-only
/// apps running on iPad in compatibility mode report `.phone`. Both receive the same docked K3
/// height; floating keyboards (< 500 pt) preserve their pre-K3 height until K5.
public enum PadHostIdiom: String, CaseIterable, Sendable {
    /// Native iPad host (`traitCollection.userInterfaceIdiom == .pad`).
    case nativePad
    /// iPhone compatibility host (`traitCollection.userInterfaceIdiom == .phone`).
    case compatibilityPhone
}

/// The outcome of `PadGridHeight.decideGridHeight`: the grid height to declare, plus the
/// resolved `PadGridHeight` when K3's docked Apple table applied (or nil when the legacy
/// path ran on iPhone or a floating iPad keyboard).
public struct PadHeightDecision: Equatable, Sendable {
    public let gridHeight: CGFloat
    public let appliedPadGrid: PadGridHeight?

    public init(gridHeight: CGFloat, appliedPadGrid: PadGridHeight?) {
        self.gridHeight = gridHeight
        self.appliedPadGrid = appliedPadGrid
    }
}

/// The key grid's declared height on docked iPads (#1310, K3), derived from `PadKeyboardGeometry`
/// using the screen's shorter side rather than DeviceKit's diagonal table.
///
/// WHY a dedicated type in DictusCore: the keyboard extension has no test bundle, so keeping
/// the height decision here lets `swift test` pin every iPad size (including models unknown
/// to DeviceKit like the iPad mini A20 Pro, `iPad19,2`), both orientations, native and
/// compatibility host parity on the production entry point, the floating-width bypass
/// (< 500 pt, deferred to K5), and the unchanged iPhone guard.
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

    /// Whether a laid-out input-view width belongs to iPadOS's floating keyboard
    /// (`0 < width < PadKeyboardPose.floatingWidthLimit`, 320 pt on every iPad).
    ///
    /// Nil or zero means the view has not been laid out yet (e.g. `viewDidLoad`) and is
    /// treated as docked until layout reports a real width.
    public static func isFloatingWidth(_ keyboardWidth: CGFloat?) -> Bool {
        guard let keyboardWidth, keyboardWidth > 0 else { return false }
        return keyboardWidth < PadKeyboardPose.floatingWidthLimit
    }

    /// Resolves the docked iPad key grid height for `device`, or returns nil on any non-iPad
    /// or floating iPad keyboard (`0 < keyboardWidth < 500`, deferred to K5).
    ///
    /// `screen` is an autoclosure evaluated only when `device.isIPad` is true and the width is
    /// not floating, so every iPhone stops at the hardware check without touching the screen.
    public static func resolve(
        device: DeviceCapabilities,
        screen: @autoclosure () -> CGSize,
        isLandscape: Bool,
        keyboardWidth: CGFloat? = nil,
        rowCount: Int? = nil
    ) -> PadGridHeight? {
        resolve(
            isIPad: device.isIPad,
            screen: screen(),
            isLandscape: isLandscape,
            keyboardWidth: keyboardWidth,
            rowCount: rowCount
        )
    }

    /// Same resolution from a precomputed hardware `isIPad` flag (`DeviceCapabilities.isIPad`).
    public static func resolve(
        isIPad: Bool,
        screen: @autoclosure () -> CGSize,
        isLandscape: Bool,
        keyboardWidth: CGFloat? = nil,
        rowCount: Int? = nil
    ) -> PadGridHeight? {
        guard isIPad else { return nil }
        guard !isFloatingWidth(keyboardWidth) else { return nil }
        let screenSize = screen()
        guard screenSize.width > 0, screenSize.height > 0 else { return nil }
        let padSize = PadKeyboardSize.forScreen(screenSize)
        let orientation: KeyPlaneOrientation = isLandscape ? .landscape : .portrait
        let rows = rowCount ?? defaultRowCount
        let grid = PadKeyboardGeometry.apple(padSize, orientation).gridHeight(rows: rows)
        return PadGridHeight(size: padSize, orientation: orientation, rowCount: rows, gridHeight: grid)
    }

    /// Production height entry point called by `KeyboardHeightProvider.height`:
    /// - Docked iPad (`.nativePad` and `.compatibilityPhone` alike): applies Apple's K3 4-row
    ///   grid height and bypasses `legacyHeight`.
    /// - Floating iPad (`0 < keyboardWidth < 500`) or iPhone (`!isIPad`): falls through to
    ///   `legacyHeight(hostIdiom)` unchanged, preserving pre-K3 floating heights until K5 and
    ///   keeping every iPhone byte-identical.
    public static func decideGridHeight(
        isIPad: Bool,
        hostIdiom: PadHostIdiom,
        screen: @autoclosure () -> CGSize,
        isLandscape: Bool,
        keyboardWidth: CGFloat? = nil,
        rowCount: Int? = nil,
        legacyHeight: (PadHostIdiom) -> CGFloat
    ) -> PadHeightDecision {
        if let resolved = resolve(
            isIPad: isIPad,
            screen: screen(),
            isLandscape: isLandscape,
            keyboardWidth: keyboardWidth,
            rowCount: rowCount
        ) {
            return PadHeightDecision(gridHeight: resolved.gridHeight, appliedPadGrid: resolved)
        }
        return PadHeightDecision(gridHeight: legacyHeight(hostIdiom), appliedPadGrid: nil)
    }
}
