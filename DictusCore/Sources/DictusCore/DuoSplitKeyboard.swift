// DictusCore/Sources/DictusCore/DuoSplitKeyboard.swift
// The iPhone Duo's split keyboard (#1190): when it applies, where each half's keys sit, and
// how a touch on either half reads as a touch on the joined keyboard.
//
// The approach is Hex's (https://github.com/anomalyco/hex, branch `dev` at `3acd4fb3`, MIT,
// Copyright (c) 2026 Christopher Langton): the split follows the posture read from the
// screen (`KeyboardPosture.splitsKeyboard`, `ios/HEXShared/FullKeyboard/KeyboardLayout.swift:
// 160-170`); a row's middle key goes to both halves (`SplitGeometry.halves`, `:1387-1396`);
// the halves start at the keyboard's sides with Apple's split keys, 46.3 pt keycaps 10.7 pt
// apart (`SplitGeometry`, `:1362-1385`, measured by Hex on the iOS 27.2 Duo simulator); the
// middle between the halves belongs to no key (`KeyboardLayout+Split.swift:145-163`); and a
// touch is read as on the unsplit keyboard, so the key on both halves is one key for spatial
// autocorrect (`KeyboardLayout.unsplitX`, `KeyboardLayout.swift:921-926`). No Hex code is
// copied: Hex lays out named keys in points, Dictus lays out its rows in key units.
import CoreGraphics

/// When the Dictus keyboard is split in two halves (#1190).
///
/// Only on the iPhone Duo open and held upright (the inner panel wider than tall), with the
/// Experiments switch on and « Séparé » chosen in the ☰ panel. Folded, turned, or on any
/// other iPhone or iPad, the keyboard is joined, whatever is stored.
///
/// WHY a choice and not the posture alone (Hex splits whenever the Duo is open upright):
/// Apple's keyboard splits only half folded and stays joined flat, and a keyboard extension
/// gets no hinge angle on iOS 27.2 (#1181, `docs/research/785-keyboard-iphone-duo/`). So the
/// user says when (Pierre, 2026-12-08: option 2 of the study).
public enum DuoSplitKeyboard {

    /// Whether the keyboard is split. `enabled`, `selected` and `screen` are autoclosures,
    /// read in that order and only on a foldable iPhone: any other device reads neither the
    /// store nor the screen, so it computes its keys from exactly what it did before #1190.
    ///
    /// - Parameters:
    ///   - isFoldable: the hardware (`Device.isFoldable`, the Duo and its simulator).
    ///   - enabled: the Experiments switch as it acts (`KeyboardFeatureSettings.isDuoSplitEffective`).
    ///   - selected: the ☰ panel's choice (`KeyboardFeatureSettings.duoSplitSelected`).
    ///   - screen: the screen the keyboard is on, as it is turned now.
    public static func applies(
        isFoldable: Bool,
        enabled: @autoclosure () -> Bool,
        selected: @autoclosure () -> Bool,
        screen: @autoclosure () -> CGSize
    ) -> Bool {
        guard isFoldable, enabled(), selected() else { return false }
        return KeyPlaneDuoPosture.forScreen(screen()) == .openUpright
    }
}

/// A page of keys split in two halves at the grid's sides, and the map back to the joined
/// keyboard. Built from the page's rows in key units (`KeyDefinition.size.width`), so every
/// layout and page splits by one rule: AZERTY, QWERTY, QWERTZ, the 123 and #+= pages.
///
/// - **Which half.** A key that ends before the row's middle is the left half's, one that
///   starts after it the right half's. A key across the middle: a character goes to both
///   halves (QWERTY's G and V, AZERTY's V, QWERTZ's Z and H, the 123 page's ?), the space bar
///   is cut in two space bars at the middle, a spacer is left out (the middle is no key's),
///   and any other key goes to the half that holds more of it.
/// - **Where.** The left half starts at the grid's left side, the right half ends at its
///   right side, `sideInset` in. One key unit is `keyPitch` wide (Apple's split keys), less
///   where the grid is too narrow for both halves and a middle of `minimumMiddle`.
/// - **Rows.** Apple's vertical plane for the grid (`base`), or the iPhone SE's turned one
///   when the grid is too short for it, exactly what the joined keyboard draws there.
/// - **Touches.** Each half tiles from its side to half a gap past its inner key; the middle
///   between them is one item of its own (`Item.source == nil`) that types nothing.
///
/// The grid's height does not move: Apple's split keyboard keeps the joined frame (951 × 264
/// both ways, #785 study), and the declared height is #166's zone.
public struct SplitKeyPlane: Equatable, Sendable {

    /// What a key of the joined page is, as far as splitting it goes.
    public enum Kind: Equatable, Sendable {
        /// A key that types a character: across the middle, it goes to both halves.
        case character
        /// The space bar: across the middle, it is cut in two.
        case space
        /// An empty cell (QWERTY's half-key indents): across the middle, it is left out.
        case spacer
        /// Any other key (shift, delete, 123, return…): across the middle, the half that
        /// holds more of it takes it whole.
        case other
    }

    /// One key of a joined row: its width in key units and its kind.
    public struct Key: Equatable, Sendable {
        public let units: CGFloat
        public let kind: Kind

        public init(units: CGFloat, kind: Kind) {
            self.units = units
            self.kind = kind
        }
    }

    public enum Half: Equatable, Sendable {
        case left
        case middle
        case right
    }

    /// One item of a split row.
    public struct Item: Equatable, Sendable {
        /// The key's index in its joined row, or nil for the middle between the halves.
        public let source: Int?
        public let half: Half
        /// Where the item starts and ends in key units, counted from the joined row's start:
        /// both copies of a duplicated key carry the same span.
        public let start: CGFloat
        public let end: CGFloat

        /// The item's width in key units at the split's own pitch.
        public var units: CGFloat { end - start }
    }

    /// Apple's split keyboard on the Duo open upright (Hex's measures, iOS 27.2 simulator,
    /// confirmed by the #1181 study: halves at screen x 85–360 and 591–866 in a platter 75 pt
    /// in, so 10 pt in from the keyboard's sides, 275 pt wide for five keys).
    public static let sideInset: CGFloat = 10
    /// Between two keycaps of a half.
    public static let keyGap: CGFloat = 10.7
    /// One key unit: a 46.3 pt letter keycap and its gap.
    public static let keyPitch: CGFloat = 57
    /// The narrowest middle kept between the halves, at the row where they come closest.
    public static let minimumMiddle: CGFloat = 57

    /// The split rows, each the left half's items, the middle, then the right half's items.
    public let rows: [[Item]]
    /// The split rows' slots, item for item: what the key grid draws and hit-tests.
    public let slots: [[KeyPlaneSlot]]
    /// The joined page's slots, key for key: the keyboard the touches are read on.
    public let joined: [[KeyPlaneSlot]]
    /// The split plane as a `KeyPlaneGeometry`: Apple's rows, the split's side inset and gap.
    public let geometry: KeyPlaneGeometry
    /// One key unit in points on the split keyboard.
    public let pitch: CGFloat

    private let rowMaps: [RowMap]

    /// How one row's points go back to the joined keyboard.
    private struct RowMap: Equatable, Sendable {
        let totalUnits: CGFloat
        /// Unit 0 of the left half (its first slot's left edge).
        let leftOrigin: CGFloat
        /// The last unit of the right half (its last slot's right edge).
        let rightEnd: CGFloat
        /// Unit 0 on the joined keyboard, and one unit there.
        let joinedOrigin: CGFloat
        let joinedUnit: CGFloat
        /// The row's touch band, top to bottom.
        let top: CGFloat
        let bottom: CGFloat
    }

    /// The split page for `rows` in a grid `width` × `height`, or nil where the page does
    /// not split: not four rows, a row with no key, or a grid too short or too narrow.
    public init?(rows keys: [[Key]], width: CGFloat, height: CGFloat, base: KeyPlaneGeometry) {
        guard keys.count == KeyPlaneGeometry.rowCount, width > 0, height > 0 else { return nil }
        let units = keys.map { row in row.map(\.units) }
        let fallback = KeyPlaneGeometry.apple(.small, .landscape)
        let vertical: KeyPlaneGeometry
        let joined: [[KeyPlaneSlot]]
        if let laid = base.layout(rows: units, width: width, height: height) {
            vertical = base
            joined = laid
        } else if let laid = fallback.layout(rows: units, width: width, height: height) {
            vertical = fallback
            joined = laid
        } else {
            return nil
        }

        let plans = keys.map(Self.items(for:))
        let totals = units.map { $0.reduce(0, +) }
        guard !totals.contains(where: { $0 <= 0 }) else { return nil }

        // Unit 0 of the left half and the right half's last unit are half a gap outside the
        // outer keycaps, as on the joined plane (`KeyPlaneGeometry.layout`).
        let leftOrigin = Self.sideInset - Self.keyGap / 2
        let rightEnd = width - Self.sideInset + Self.keyGap / 2
        // One unit: Apple's, or narrower where some row's halves would leave less than
        // `minimumMiddle` between them.
        var pitch = Self.keyPitch
        for (plan, total) in zip(plans, totals) {
            let left = plan.filter { $0.half == .left }.map(\.end).max() ?? 0
            let right = plan.filter { $0.half == .right }.map(\.start).min() ?? total
            let spanned = left + (total - right)
            guard spanned > 0 else { continue }
            pitch = min(pitch, (rightEnd - leftOrigin - Self.minimumMiddle) / spanned)
        }
        guard pitch > Self.keyGap else { return nil }

        let rowGap = vertical.rowPitch - vertical.keyHeight
        let last = keys.count - 1
        let joinedOrigin = vertical.sideInset - vertical.keyGap / 2
        var rows: [[Item]] = []
        var slots: [[KeyPlaneSlot]] = []
        var maps: [RowMap] = []
        for (r, plan) in plans.enumerated() {
            let total = totals[r]
            let capBottom = height - vertical.bottomInset - CGFloat(last - r) * vertical.rowPitch
            let capTop = capBottom - vertical.keyHeight
            let hitTop = r == 0 ? 0 : capTop - rowGap / 2
            let hitBottom = r == last ? height : capBottom + rowGap / 2

            func leftX(_ unit: CGFloat) -> CGFloat { leftOrigin + unit * pitch }
            func rightX(_ unit: CGFloat) -> CGFloat { rightEnd - (total - unit) * pitch }
            func slot(_ x0: CGFloat, _ x1: CGFloat, hit: (CGFloat, CGFloat)) -> KeyPlaneSlot {
                KeyPlaneSlot(
                    hit: CGRect(x: hit.0, y: hitTop, width: hit.1 - hit.0, height: hitBottom - hitTop),
                    cap: CGRect(x: x0 + Self.keyGap / 2, y: capTop, width: x1 - x0 - Self.keyGap, height: vertical.keyHeight)
                )
            }

            let lefts = plan.filter { $0.half == .left }
            let rights = plan.filter { $0.half == .right }
            let middleStart = leftX(lefts.map(\.end).max() ?? 0)
            let middleEnd = rightX(rights.map(\.start).min() ?? total)
            var rowItems: [Item] = []
            var rowSlots: [KeyPlaneSlot] = []
            for (i, item) in lefts.enumerated() {
                let x0 = leftX(item.start), x1 = leftX(item.end)
                rowItems.append(item)
                rowSlots.append(slot(x0, x1, hit: (i == 0 ? 0 : x0, x1)))
            }
            // The middle: no keycap, and a touch there types nothing.
            let middleUnits = (middleEnd - middleStart) / pitch
            let middleStartUnit = lefts.map(\.end).max() ?? 0
            rowItems.append(Item(source: nil, half: .middle, start: middleStartUnit, end: middleStartUnit + middleUnits))
            rowSlots.append(KeyPlaneSlot(
                hit: CGRect(x: middleStart, y: hitTop, width: middleEnd - middleStart, height: hitBottom - hitTop),
                cap: CGRect(x: (middleStart + middleEnd) / 2, y: capTop, width: 0, height: vertical.keyHeight)
            ))
            for (i, item) in rights.enumerated() {
                let x0 = rightX(item.start), x1 = rightX(item.end)
                rowItems.append(item)
                rowSlots.append(slot(x0, x1, hit: (x0, i == rights.count - 1 ? width : x1)))
            }
            rows.append(rowItems)
            slots.append(rowSlots)
            maps.append(RowMap(
                totalUnits: total, leftOrigin: leftOrigin, rightEnd: rightEnd,
                joinedOrigin: joinedOrigin, joinedUnit: (width - 2 * joinedOrigin) / total,
                top: hitTop, bottom: hitBottom
            ))
        }

        self.rows = rows
        self.slots = slots
        self.joined = joined
        self.pitch = pitch
        self.rowMaps = maps
        self.geometry = KeyPlaneGeometry(
            keyHeight: vertical.keyHeight, rowPitch: vertical.rowPitch, bottomInset: vertical.bottomInset,
            sideInset: Self.sideInset, keyGap: Self.keyGap
        )
    }

    /// One joined row's split items: the left half's in order, then the right half's (the
    /// middle is added by the layout).
    public static func items(for row: [Key]) -> [Item] {
        let total = row.reduce(0) { $0 + $1.units }
        let middle = total / 2
        // A hundredth of a unit: rows are sums of halves, fifths and quarters of a unit.
        let tolerance: CGFloat = 0.01
        var lefts: [Item] = []
        var rights: [Item] = []
        var start: CGFloat = 0
        for (index, key) in row.enumerated() {
            let end = start + key.units
            defer { start = end }
            if end <= middle + tolerance {
                lefts.append(Item(source: index, half: .left, start: start, end: end))
            } else if start >= middle - tolerance {
                rights.append(Item(source: index, half: .right, start: start, end: end))
            } else {
                switch key.kind {
                case .character:
                    lefts.append(Item(source: index, half: .left, start: start, end: end))
                    rights.append(Item(source: index, half: .right, start: start, end: end))
                case .space:
                    lefts.append(Item(source: index, half: .left, start: start, end: middle))
                    rights.append(Item(source: index, half: .right, start: middle, end: end))
                case .spacer:
                    continue
                case .other:
                    if middle - start >= end - middle {
                        lefts.append(Item(source: index, half: .left, start: start, end: end))
                    } else {
                        rights.append(Item(source: index, half: .right, start: start, end: end))
                    }
                }
            }
        }
        return lefts + rights
    }

    /// `point` on the split keyboard as it would be on the joined one, so spatial autocorrect
    /// and swipe typing read one keyboard: both copies of a duplicated key land on that key of
    /// the joined page (Hex's `KeyboardLayout.unsplitX`, see the file's header).
    ///
    /// Across a row, a point on the left half keeps its distance in key units from the row's
    /// start, one on the right half its distance from the row's end, and a point in the middle
    /// between the halves reads as the row's middle, so a swipe from one half to the other has
    /// no jump. The rows do not move: `y` is kept.
    public func unsplit(_ point: CGPoint) -> CGPoint {
        guard let map = rowMaps.first(where: { point.y < $0.bottom }) ?? rowMaps.last else { return point }
        let half = map.totalUnits / 2
        let leftMiddle = map.leftOrigin + half * pitch
        let rightMiddle = map.rightEnd - half * pitch
        let unit: CGFloat
        if point.x <= leftMiddle {
            unit = (point.x - map.leftOrigin) / pitch
        } else if point.x >= rightMiddle {
            unit = map.totalUnits - (map.rightEnd - point.x) / pitch
        } else {
            unit = half
        }
        return CGPoint(x: map.joinedOrigin + unit * map.joinedUnit, y: point.y)
    }
}
