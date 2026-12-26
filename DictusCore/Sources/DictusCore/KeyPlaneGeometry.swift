// DictusCore/Sources/DictusCore/KeyPlaneGeometry.swift
// Where Apple's keyboard draws its keys, per iPhone size and orientation, and the key
// grid Dictus lays out from it.
//
// The approach — a table of Apple's measured key plane per phone size, keycaps laid out
// from the bottom of the height the keyboard has, and touch targets that tile the whole
// view so the outer keys reach the screen edges — is the one Hex uses
// (https://github.com/anomalyco/hex, `ios/HEXShared/FullKeyboard/KeyboardLayout.swift`
// and `ios/HEXMobileTests/KeyboardLayoutTests.swift`, MIT, Copyright (c) 2026
// Christopher Langton). No Hex code is copied; the numbers are Dictus's own, measured on
// iOS 26.5 (Hex measured iOS 27.2, whose key plane differs).
import CoreGraphics

/// The three iPhone sizes Apple's key plane differs on, from the screen's longer side.
///
/// WHY the longer side and not the model: a keyboard extension only sees its screen, and
/// the three key planes Apple draws follow it (iOS 26.5 simulators, 2026-11-22): a
/// Home-button iPhone (667 pt, SE), the 844 to 874 pt iPhones (16e to 17 Pro), and the
/// 900 pt and taller ones (Air, Plus, Pro Max).
public enum KeyPlaneSizeClass: String, CaseIterable, Sendable {
    /// Home-button iPhones (the SE, 667 pt).
    case small
    /// 700 to 899 pt (16e, 16, 17, 17 Pro).
    case standard
    /// 900 pt and taller (Air, Plus, Pro Max).
    case large

    public static func forScreen(_ size: CGSize) -> KeyPlaneSizeClass {
        let tall = max(size.width, size.height)
        if tall < 700 { return .small }
        return tall < 900 ? .standard : .large
    }
}

public enum KeyPlaneOrientation: String, CaseIterable, Sendable {
    case portrait
    case landscape
}

/// The iPhone Duo postures whose key plane Apple draws differently from any iPhone (#1157),
/// from the size of the screen the keyboard is on.
///
/// WHY the screen and not the size classes or the orientation: on the open panel both poses
/// are regular/regular, and the upright one is a landscape interface (951×669). Only the
/// screen's shape tells them apart, which is what Hex's `KeyboardPosture.current(screenSize:
/// isFoldable:)` reads (https://github.com/anomalyco/hex, branch `dev`,
/// `ios/HEXShared/FullKeyboard/KeyboardLayout.swift:148-189`, MIT, Copyright (c) 2026
/// Christopher Langton). No Hex code is copied.
public enum KeyPlaneDuoPosture: String, CaseIterable, Sendable {
    /// Folded, upright: the 466×678 cover.
    case cover
    /// Open, held upright: the inner panel, wider than tall (951×669).
    case openUpright
    /// Open, turned: the inner panel, taller than wide (669×951).
    case openTurned

    /// The posture for the screen the keyboard is on, or nil for the folded device turned
    /// (678×466), which keeps the iPhone plane: Apple's rows there were not part of #1157.
    ///
    /// The cover is the screen whose shorter side is under 600 pt, as in Hex.
    public static func forScreen(_ size: CGSize) -> KeyPlaneDuoPosture? {
        guard size.width > 0, size.height > 0 else { return nil }
        if min(size.width, size.height) < 600 {
            return size.height > size.width ? .cover : nil
        }
        return size.width > size.height ? .openUpright : .openTurned
    }
}

/// Apple's letter keys as they sit inside Dictus's key grid: the grid is the view under the
/// toolbar whose height `KeyboardHeightProvider` declares, and that height is not this type's
/// business (#166). Everything here is measured from the grid's own edges.
///
/// Measured on the iOS 26.5 simulator, Apple's keyboard and Dictus's (develop 4ebcf0d4) in
/// the same `UITextField`, the same screen position: see
/// `docs/study-captures/disposition-apple-etude.md` on `study/disposition-apple-captures`.
public struct KeyPlaneGeometry: Equatable, Sendable {
    /// Height of a keycap.
    public let keyHeight: CGFloat
    /// From the top of one row's keycaps to the top of the next row's.
    public let rowPitch: CGFloat
    /// From the last row's keycaps down to the grid's bottom edge.
    public let bottomInset: CGFloat
    /// From the grid's side edge to the outer edge of the first (and last) keycap.
    public let sideInset: CGFloat
    /// Between two keycaps of a row.
    public let keyGap: CGFloat
    /// How many rows this table describes: four, five on the 13" iPad (its number row, #1355).
    public let rowCount: Int

    public init(
        keyHeight: CGFloat, rowPitch: CGFloat, bottomInset: CGFloat, sideInset: CGFloat, keyGap: CGFloat,
        rowCount: Int = Self.phoneRowCount
    ) {
        self.keyHeight = keyHeight
        self.rowPitch = rowPitch
        self.bottomInset = bottomInset
        self.sideInset = sideInset
        self.keyGap = keyGap
        self.rowCount = rowCount
    }

    /// The rows of every iPhone's table. An iPhone page with another count (the digit row,
    /// #331) keeps the even grid it always had: Apple has no five-row iPhone keyboard to copy.
    public static let phoneRowCount = 4

    /// Apple's key plane for a size and orientation (iOS 26.5).
    ///
    /// - Upright, every iPhone puts its keycaps 6.5 pt in from each side with 6 pt between
    ///   them, where Dictus's sat 3 pt in. The SE and the 17 draw them on a 54 pt pitch, 42 and
    ///   43 pt tall, and both sat 2 pt below Dictus's rows: Apple's last row ends 4 pt (SE) and
    ///   3 pt (17) above the bottom of the grid Dictus has, where Dictus left 5.5. The Pro Max
    ///   (45 pt on 56 pt, 5.5 pt under) already matched since #117 and keeps its values.
    /// - Turned, the SE's keys are 32 pt on a 40 pt pitch, 72 pt in from each side; the 17's and
    ///   the Pro Max's are 27.3 pt on a 35.3 pt pitch, 4 pt in from the grid's sides (the
    ///   grid already starts at the safe area). Every turned keyboard leaves 4 pt under its last
    ///   row. Dictus drew 36.7 pt keys on a 43.8 pt pitch there.
    public static func apple(_ sizeClass: KeyPlaneSizeClass, _ orientation: KeyPlaneOrientation) -> KeyPlaneGeometry {
        switch (sizeClass, orientation) {
        case (.small, .portrait):
            return KeyPlaneGeometry(keyHeight: 42, rowPitch: 54, bottomInset: 4, sideInset: 6.5, keyGap: 6)
        case (.standard, .portrait):
            return KeyPlaneGeometry(keyHeight: 43, rowPitch: 54, bottomInset: 3, sideInset: 6.5, keyGap: 6)
        case (.large, .portrait):
            return KeyPlaneGeometry(keyHeight: 45, rowPitch: 56, bottomInset: 5.5, sideInset: 6.5, keyGap: 6)
        case (.small, .landscape):
            return KeyPlaneGeometry(keyHeight: 32, rowPitch: 40, bottomInset: 4, sideInset: 72, keyGap: 6)
        case (.standard, .landscape), (.large, .landscape):
            // 82 and 106 device pixels at 3x: 27.33 pt keycaps on a 35.33 pt pitch.
            return KeyPlaneGeometry(keyHeight: 82.0 / 3, rowPitch: 106.0 / 3, bottomInset: 4, sideInset: 4, keyGap: 6)
        }
    }

    /// Apple's key plane on the iPhone Duo (iOS 27.2 Duo simulator, runtime 24B91016s, #785
    /// keyboard study, `docs/research/785-keyboard-iphone-duo/`), in Dictus's grid. iOS sets a
    /// third-party keyboard in a platter 7 pt in from the screen's sides on the cover and on
    /// the open panel turned, 75 pt in on the open panel upright, so the side insets are
    /// Apple's keycaps' screen x less that platter inset.
    ///
    /// - Cover: 45 pt keys on a 56 pt pitch (11 pt between rows), 40 pt wide, from screen x 6.7:
    ///   flush with the platter, 6 pt apart. Apple's last row ends 7 pt above where Dictus's
    ///   216 pt grid ends; the four rows need 213 pt, so the inset under them is the 3 pt that
    ///   grid has left until the Duo's heights (#1158).
    /// - Open, upright: 39 pt keys on a 51.7 pt pitch, 69 pt wide and 10 pt apart, from
    ///   screen x 85 (10 pt in the platter); last row 4 pt above the grid's bottom.
    /// - Open, turned: 46 pt keys on a 59.7 pt pitch, 55.2 pt wide and 9 pt apart, from
    ///   screen x 18 (11 pt in the platter); last row 3 pt above the grid's bottom.
    ///
    /// The three rows match Hex's (`KeyboardLayout.swift:459-475`). Both open postures need
    /// a taller grid than the Duo has today (198 and 228 pt against 170 and 216): until #1158
    /// gives it, `layout` answers nil there and the keyboard keeps its even grid, as on any
    /// grid too short for Apple's rows.
    public static func appleDuo(_ posture: KeyPlaneDuoPosture) -> KeyPlaneGeometry {
        switch posture {
        case .cover:
            return KeyPlaneGeometry(keyHeight: 45, rowPitch: 56, bottomInset: 3, sideInset: 0, keyGap: 6)
        case .openUpright:
            return KeyPlaneGeometry(keyHeight: 39, rowPitch: 51.7, bottomInset: 4, sideInset: 10, keyGap: 10)
        case .openTurned:
            return KeyPlaneGeometry(keyHeight: 46, rowPitch: 59.7, bottomInset: 3, sideInset: 11, keyGap: 9)
        }
    }

    /// The key plane the keyboard draws (`KeyboardView.keyPlaneSlots`).
    ///
    /// - `duoLayout` off (the default, and always in Release): today's plane, from
    ///   `mainScreen` (`UIScreen.main`), exactly as before #1157.
    /// - `duoLayout` on: the screen the keyboard's window is on (`sceneScreen`, or
    ///   `mainScreen` when the view has no window yet). On a foldable iPhone in one of the
    ///   three `KeyPlaneDuoPosture`s, Apple's Duo plane; anywhere else, the iPhone plane of
    ///   that screen, which on an ordinary iPhone is the same screen and so the same plane.
    ///
    /// WHY the scene's screen: on the Duo `UIScreen.main` is the cover even while the
    /// keyboard is on the inner panel, so every pose got the iPhone SE's plane (#1157).
    /// Apple deprecated `UIScreen.main` in iOS 26 for the same reason.
    public static func forKeyboard(
        mainScreen: CGSize,
        sceneScreen: CGSize?,
        orientation: KeyPlaneOrientation,
        isFoldable: Bool,
        duoLayout: Bool
    ) -> KeyPlaneGeometry {
        guard duoLayout else { return apple(.forScreen(mainScreen), orientation) }
        let screen = sceneScreen ?? mainScreen
        if isFoldable, let posture = KeyPlaneDuoPosture.forScreen(screen) {
            return appleDuo(posture)
        }
        return apple(.forScreen(screen), orientation)
    }

    /// Apple's iPad key plane for `pose` inside Dictus's key grid (#1309, K2), or nil when
    /// floating (K5) or while the pose is unknown.
    public static func applePad(_ pose: PadKeyboardPose?) -> KeyPlaneGeometry? {
        guard case .docked(let size, let orientation)? = pose else { return nil }
        return PadKeyboardGeometry.apple(size, orientation).keyPlane
    }

    /// Apple's iPad key plane on docked iPad hardware (#1309, K2), aligned with
    /// `KeyboardToolbarMetrics.resolve(device:screen:keyboardWidth:)`.
    ///
    /// - Non-iPad hardware (`!device.isIPad`): nil, so every iPhone keeps its own key plane
    ///   unchanged (even in landscape where width exceeds `PadKeyboardPose.floatingWidthLimit`).
    /// - Docked iPad (`PadKeyboardPose.docked`): `PadKeyboardGeometry.apple(size, orientation).keyPlane`.
    /// - Floating iPad (`keyboardWidth < 500`, K5) or unlaid-out view (`<= 0`): nil.
    public static func forPadKeyboard(
        device: DeviceCapabilities,
        screen: CGSize,
        keyboardWidth: CGFloat
    ) -> KeyPlaneGeometry? {
        guard device.isIPad else { return nil }
        return applePad(PadKeyboardPose.resolve(screen: screen, keyboardWidth: keyboardWidth))
    }

    /// The height the rows need: keycaps, the gaps between them, and the inset under them.
    public var requiredHeight: CGFloat {
        CGFloat(rowCount - 1) * rowPitch + keyHeight + bottomInset
    }
}

/// One key of the grid: where a touch types it, and where its keycap is drawn.
public struct KeyPlaneSlot: Equatable, Sendable {
    /// The touch target. The targets of a page tile the grid with no gap and no overlap.
    public let hit: CGRect
    /// The keycap, always inside `hit`.
    public let cap: CGRect

    public init(hit: CGRect, cap: CGRect) {
        self.hit = hit
        self.cap = cap
    }
}

public extension KeyPlaneGeometry {
    /// Lays out a page of keys in a grid `width` × `height`, or nil when this table does not
    /// apply (another row count, or a grid too short for Apple's rows) and the caller keeps its
    /// even grid.
    ///
    /// `rows` holds each key's width in key units, row by row, as `KeyDefinition.size.width`
    /// gives it (a spacer is a key here).
    ///
    /// - Keycaps: the last row ends `bottomInset` above the grid's bottom, each row above it
    ///   `rowPitch` higher. Across a row, the keys share the width between the two side insets
    ///   in proportion to their units, `keyGap` apart.
    /// - Touch targets: each keycap's slot, half a gap on each side. Row boundaries are midway
    ///   between two rows of keycaps; the first row reaches up to the grid's top and the last
    ///   down to its bottom, and the first and last key of a row reach the grid's sides, so a
    ///   tap anywhere in the grid types a key (Apple's outer keys reach the edges the same way).
    /// - `indentsShortRows` (the iPad's rows, `PadKeyRows`): every row is drawn at the widest
    ///   row's scale, and a row with fewer units starts further in, as Apple's row 2 does. Off,
    ///   which is every iPhone, each row fills the width.
    func layout(
        rows: [[CGFloat]], width: CGFloat, height: CGFloat, indentsShortRows: Bool = false
    ) -> [[KeyPlaneSlot]]? {
        guard rows.count == rowCount, height >= requiredHeight, width > 2 * sideInset else { return nil }
        let rowGap = rowPitch - keyHeight
        let last = rows.count - 1
        let widest = rows.map { $0.reduce(0, +) }.max() ?? 0
        var result: [[KeyPlaneSlot]] = []
        for (r, units) in rows.enumerated() {
            let capBottom = height - bottomInset - CGFloat(last - r) * rowPitch
            let capTop = capBottom - keyHeight
            let hitTop = r == 0 ? 0 : capTop - rowGap / 2
            let hitBottom = r == last ? height : capBottom + rowGap / 2

            let rowUnits = units.reduce(0, +)
            guard rowUnits > 0 else { return nil }
            let totalUnits = indentsShortRows ? widest : rowUnits
            // The slots span from half a gap outside the first keycap to half a gap outside
            // the last, so every keycap is its slot less half a gap on each side.
            let slotsStart = sideInset - keyGap / 2
            let unitWidth = (width - 2 * slotsStart) / totalUnits
            var x = slotsStart + (totalUnits - rowUnits) * unitWidth
            var row: [KeyPlaneSlot] = []
            for (i, unit) in units.enumerated() {
                let slotWidth = unit * unitWidth
                let cap = CGRect(x: x + keyGap / 2, y: capTop, width: slotWidth - keyGap, height: keyHeight)
                let hitLeft = i == 0 ? 0 : x
                let hitRight = i == units.count - 1 ? width : x + slotWidth
                let hit = CGRect(x: hitLeft, y: hitTop, width: hitRight - hitLeft, height: hitBottom - hitTop)
                row.append(KeyPlaneSlot(hit: hit, cap: cap))
                x += slotWidth
            }
            result.append(row)
        }
        return result
    }

    /// A key as `spatialKeys(slots:rows:)` sees it: a letter, the space bar, or anything else.
    enum SpatialKeyKind: Equatable, Sendable {
        case letter(Character)
        case space
        case other
    }

    /// One key's kind and unit width, matching the `rows` passed to `layout(rows:width:height:)`.
    struct SpatialKeyItem: Equatable, Sendable {
        public let kind: SpatialKeyKind
        public let units: CGFloat

        public init(kind: SpatialKeyKind, units: CGFloat) {
            self.kind = kind
            self.units = units
        }
    }

    /// Builds `SpatialDecoder.Keys` from laid-out `slots` using visible keycaps (`slot.cap`)
    /// and this plane's `keyGap` and `rowPitch` (#1309).
    ///
    /// WHY `cap` + `rowPitch` instead of `hit` cells: when the grid is taller than the key
    /// plane (e.g. iPad Pro 13" landscape before K3, where row 1's `hit` spans y=0…224.5 while
    /// its keycap spans y=145…220), `hit.midY` sits far above the visible keys and `hit.height`
    /// inflates `pitch.height`, pulling taps in the lower half of row 1 toward row 2. Using
    /// `cap` centres and `(cap.width + keyGap) / units × rowPitch` keeps spatial autocorrect,
    /// swipe decoding, and Adaptive touch aligned with the visible keycaps while `hit` keeps
    /// tiling the grid for touch routing.
    func spatialKeys(slots: [[KeyPlaneSlot]], rows: [[SpatialKeyItem]]) -> SpatialDecoder.Keys? {
        var centres: [Character: CGPoint] = [:]
        var pitch = CGSize.zero
        var bottom: CGFloat = 0
        var space: CGRect?
        for (section, row) in rows.enumerated() where section < slots.count {
            let slotRow = slots[section]
            for (item, key) in row.enumerated() where item < slotRow.count {
                let cap = slotRow[item].cap
                switch key.kind {
                case .space:
                    space = cap
                case .letter(let letter):
                    centres[letter] = CGPoint(x: cap.midX, y: cap.midY)
                    bottom = max(bottom, cap.midY)
                    if pitch == .zero, key.units > 0 {
                        pitch = CGSize(width: (cap.width + keyGap) / key.units, height: rowPitch)
                    }
                case .other:
                    continue
                }
            }
        }
        guard !centres.isEmpty, pitch.width > 0, pitch.height > 0 else { return nil }
        return SpatialDecoder.Keys(centres: centres, pitch: pitch, bottomRowY: bottom, space: space)
    }

    /// The ghost frame and popup sizing derived from a key's slot when opening an accent
    /// overlay on the docked iPad key plane (#1313).
    ///
    /// WHY anchor to `slot.cap` instead of `slot.hit`: on tall iPad grids (e.g. Pro 13"
    /// landscape before K3, where row 1's `hit` spans y=0…224.5 while `cap` spans y=145…220),
    /// initializing `GhostKeyView` from the full `hit` cell vertically recenters the cap at
    /// ~y=150 and inflates popup sizing to 224.5 pt, pushing first-row accent choices above
    /// the toolbar. Anchoring directly to `slot.cap` keeps the popup over the visible keycap
    /// while `slot.hit` continues handling touch and gesture routing.
    struct PopupAnchor: Equatable, Sendable {
        public let ghostFrame: CGRect
        public let overlayBottomY: CGFloat
        public let overlayMinHeight: CGFloat
        public let optionHeight: CGFloat
        public let contentBottomY: CGFloat
    }

    /// Computes the visible-cap popup ghost frame and sizing for `slot` on the docked iPad
    /// key plane (#1313).
    func popupAnchor(for slot: KeyPlaneSlot, popupCornerRadius: CGFloat) -> PopupAnchor {
        let cap = slot.cap
        let overlayBottomY = cap.maxY + 0.5
        let optionHeight = max(24.0, (cap.height - popupCornerRadius * 2) * 0.6)
        let contentBottomY = overlayBottomY - cap.height - popupCornerRadius
        return PopupAnchor(
            ghostFrame: cap,
            overlayBottomY: overlayBottomY,
            overlayMinHeight: cap.height,
            optionHeight: optionHeight,
            contentBottomY: contentBottomY
        )
    }
}
