// DictusCore/Sources/DictusCore/PadKeyboardGeometry.swift
// Apple's iPad keyboard as Dictus measured it: which iPad and pose the keyboard is in, the
// rows Apple draws there, and the grid height those rows take (#1178, K1 of the plan in
// docs/research/ipad-keyboard/README.md).
//
// Nothing reads this yet: the keyboard extension starts using it behind the « Clavier
// iPad » Debug switch (`KeyboardFeatureSettings.isIPadLayoutEffective`) in K2 and K3.
//
// The rules that tell the iPad and the pose apart (the screen's shorter side, floating
// under 500 pt, the orientation from the keyboard's width) are the ones Hex uses
// (https://github.com/anomalyco/hex, `dev` at 0866310,
// `ios/HEXShared/FullKeyboard/KeyboardLayout.swift:99-143`, MIT, Copyright (c) 2026
// Christopher Langton). No Hex code is copied, and the numbers are Dictus's own, measured
// on iPadOS 27.2 (study, "## Measurements").
import CoreGraphics

/// The three iPad sizes Apple's keyboard differs on, from the screen's shorter side.
///
/// WHY the screen and not the model: DeviceKit reads an iPad it does not know as a
/// 13-inch one, which is what the iPad mini (A20 Pro) gets today (study, line 14 and
/// gap 4, line 168). The screen is what the keyboard can always read, and the shorter side
/// does not change when the iPad turns.
public enum PadKeyboardSize: String, CaseIterable, Sendable {
    /// Under 800 pt: the iPad mini (744 and 756 pt).
    case mini
    /// 800 to 999 pt: the 11-inch iPads, Air, Pro and the iPad (820 and 834 pt).
    case elevenInch
    /// 1,000 pt and wider: the 13-inch iPads (1,024 and 1,032 pt).
    case thirteenInch

    /// Study, line 181 (Hex's thresholds): under 800 pt the mini, under 1,000 pt the 11".
    public static func forScreen(_ size: CGSize) -> PadKeyboardSize {
        let short = min(size.width, size.height)
        if short < 800 { return .mini }
        return short < 1000 ? .elevenInch : .thirteenInch
    }
}

/// How iPadOS shows the keyboard: docked along the bottom of the screen, in one of the
/// three sizes and one orientation, or floating.
public enum PadKeyboardPose: Equatable, Sendable {
    case docked(PadKeyboardSize, KeyPlaneOrientation)
    /// iPadOS's floating keyboard, 320 pt wide on every iPad (study, line 115). Apple draws
    /// the iPhone's keyboard there, so it has no row in `PadKeyboardGeometry`.
    case floating

    /// Under this width the keyboard is floating: a docked keyboard always spans the screen
    /// (study, line 52), and the narrowest iPad screen is 744 pt.
    public static let floatingWidthLimit: CGFloat = 500

    /// The pose for a keyboard `keyboardWidth` wide on `screen`, or nil while the keyboard
    /// has no width yet (a view not laid out) or the screen is unknown, so the caller keeps
    /// what it does today.
    ///
    /// - Floating: under `floatingWidthLimit` (study, line 182).
    /// - Orientation: from the keyboard's width against the screen's shorter side, because
    ///   the size classes are regular in both orientations in a native host (study, line 55):
    ///   a docked keyboard as wide as the shorter side is upright, a wider one is turned. The
    ///   point of slack absorbs a width rounded to the pixel.
    public static func resolve(screen: CGSize, keyboardWidth: CGFloat) -> PadKeyboardPose? {
        let short = min(screen.width, screen.height)
        guard keyboardWidth > 0, short > 0 else { return nil }
        if keyboardWidth < floatingWidthLimit { return .floating }
        let orientation: KeyPlaneOrientation = keyboardWidth > short + 1 ? .landscape : .portrait
        return .docked(.forScreen(screen), orientation)
    }
}

/// Apple's letter rows on a docked iPad keyboard, measured from the keyboard's own edges,
/// and the grid height they take in Dictus.
///
/// Measured on the iOS 27.2 simulators (24B8117), French AZERTY, Apple's keyboard in
/// KbProbe's `UITextView`, fresh appearance, by `keyscan` at ±0.5 pt: iPad mini (A20 Pro),
/// iPad Air 11" (M4), iPad Pro 13" (M5). Study, "## Measurements" (lines 61-91); the raw
/// scans are `docs/agents/evidence/1167/keyscan.txt` on the `proofs/1167` branch.
public struct PadKeyboardGeometry: Equatable, Sendable {
    /// Height of a letter keycap.
    public let keyHeight: CGFloat
    /// From the top of one row's keycaps to the top of the next row's.
    public let rowPitch: CGFloat
    /// Between two keycaps of a row.
    public let keyGap: CGFloat
    /// From the screen's side edge to the outer edge of the first (and last) keycap.
    public let sideInset: CGFloat
    /// From the last row's keycaps down to the bottom of the keyboard.
    public let bottomInset: CGFloat
    /// How many rows Apple draws: four, five on the 13" (its number row).
    public let rowCount: Int
    /// The keyboard frame the host receives with Apple's keyboard up, its shortcut bar
    /// included. Dictus's own frame is its declared height plus the 75 pt iPadOS adds
    /// above any other keyboard (study, line 53).
    public let appleFrameHeight: CGFloat

    public init(
        keyHeight: CGFloat, rowPitch: CGFloat, keyGap: CGFloat, sideInset: CGFloat,
        bottomInset: CGFloat, rowCount: Int, appleFrameHeight: CGFloat
    ) {
        self.keyHeight = keyHeight
        self.rowPitch = rowPitch
        self.keyGap = keyGap
        self.sideInset = sideInset
        self.bottomInset = bottomInset
        self.rowCount = rowCount
        self.appleFrameHeight = appleFrameHeight
    }

    /// Apple's rows for a docked iPad keyboard.
    ///
    /// Keys, pitch, gap and side inset are the study's tables. The bottom inset is the scan's
    /// last row of keycaps against the bottom of the screen (keyscan.txt, `apple/native-1`
    /// and `native-3`): the mini's last row is cut at 1,125 pt by the home-indicator band,
    /// so its keycap bottom is its top plus the key height (1,074.5 + 55.5 upright, 651.5 + 75
    /// turned).
    public static func apple(_ size: PadKeyboardSize, _ orientation: KeyPlaneOrientation) -> PadKeyboardGeometry {
        switch (size, orientation) {
        case (.mini, .portrait):
            // Study, line 65 (340 pt) and line 66: 55.5 × 54.5 pt keys, pitch 64.5, gap 12,
            // inset 6. Last keycap ends at 1,130 of 1,158 pt.
            return PadKeyboardGeometry(keyHeight: 55.5, rowPitch: 64.5, keyGap: 12, sideInset: 6,
                                       bottomInset: 28, rowCount: 4, appleFrameHeight: 340)
        case (.mini, .landscape):
            // Study, line 67 (428 pt) and line 68: 75 × 87.5 pt keys, pitch 86, gap 14, inset 7.
            // Last keycap ends at 726.5 of 756 pt.
            return PadKeyboardGeometry(keyHeight: 75, rowPitch: 86, keyGap: 14, sideInset: 7,
                                       bottomInset: 29.5, rowCount: 4, appleFrameHeight: 428)
        case (.elevenInch, .portrait):
            // Study, line 75 (337 pt) and line 76: 55 × 55 pt keys, pitch 64, gap 10, inset 9.
            // Last keycap ends at 1,152 of 1,180 pt.
            return PadKeyboardGeometry(keyHeight: 55, rowPitch: 64, keyGap: 10, sideInset: 9,
                                       bottomInset: 28, rowCount: 4, appleFrameHeight: 337)
        case (.elevenInch, .landscape):
            // Study, line 77 (422 pt) and line 78: 72.5 × 79 pt keys, pitch 84.3, gap 14,
            // inset 15. Last keycap ends at 789 of 820 pt.
            return PadKeyboardGeometry(keyHeight: 72.5, rowPitch: 84.3, keyGap: 14, sideInset: 15,
                                       bottomInset: 31, rowCount: 4, appleFrameHeight: 422)
        case (.thirteenInch, .portrait):
            // Study, line 85 (403 pt) and line 86: 58 × 64 pt keys, pitch 65, gap 7, inset 3.5,
            // 5 rows. Last keycap ends at 1,352 of 1,376 pt.
            return PadKeyboardGeometry(keyHeight: 58, rowPitch: 65, keyGap: 7, sideInset: 3.5,
                                       bottomInset: 24, rowCount: 5, appleFrameHeight: 403)
        case (.thirteenInch, .landscape):
            // Study, line 87 (498 pt) and line 88: 75 × 84.5 pt keys, pitch 84, gap 10, inset 5,
            // 5 rows. Last keycap ends at 1,008 of 1,032 pt.
            return PadKeyboardGeometry(keyHeight: 75, rowPitch: 84, keyGap: 10, sideInset: 5,
                                       bottomInset: 24, rowCount: 5, appleFrameHeight: 498)
        }
    }

    /// The grid height `rows` rows of Apple's keys take: one pitch per row, which leaves a
    /// row gap above the first keycaps, and Apple's inset under the last (study, K3, line 213:
    /// "4 × pitch + insets"). The grid is the view under Dictus's 52 pt toolbar; the toolbar
    /// and the 75 pt iPadOS adds come on top of it.
    ///
    /// WHY it takes the row count: Dictus's pages have four rows until K4b brings the 13"
    /// number row, so the 13" needs both its four-row and its five-row height.
    public func gridHeight(rows: Int) -> CGFloat {
        CGFloat(rows) * rowPitch + bottomInset
    }

    /// The target grid height for Apple's own rows: `gridHeight(rows: rowCount)`.
    ///
    /// Dictus's frame with this grid is still 72.5 to 74 pt taller than Apple's in every
    /// pose, because Dictus shows its toolbar under iPadOS's shortcut bar where Apple shows
    /// one bar (study, gap 8, line 172): a design question for Pierre, not a measurement.
    public var targetGridHeight: CGFloat { gridHeight(rows: rowCount) }
}
