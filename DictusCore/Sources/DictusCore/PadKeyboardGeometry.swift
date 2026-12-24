// DictusCore/Sources/DictusCore/PadKeyboardGeometry.swift
// Apple's iPad keyboard as Dictus measured it: which iPad and pose the keyboard is in, the
// rows Apple draws there, and the grid height those rows take (#1178, K1 of the plan in
// docs/research/ipad-keyboard/README.md).
//
// The extension uses the toolbar metrics for every docked iPad keyboard (#1181, #125).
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

    /// The 20 pt empty band iPadOS puts below every third-party keyboard's input view
    /// (study, "## The toolbar against Apple's bar (#1181)"). Apple's `bottomInset` is
    /// measured from the last row's keycaps to the bottom of the screen, whereas Dictus's
    /// key grid already stops `systemBottomBand` pt above the screen bottom.
    public static let systemBottomBand: CGFloat = 20

    /// Distance from the last row's keycaps to the bottom edge of Dictus's key grid:
    /// `bottomInset` minus iPadOS's 20 pt bottom band (`systemBottomBand`).
    public var gridBottomInset: CGFloat {
        max(0, bottomInset - Self.systemBottomBand)
    }

    /// This iPad geometry as a `KeyPlaneGeometry` inside Dictus's key grid, ready for
    /// `KeyPlaneGeometry.layout(rows:width:height:)` (#1309, K2).
    ///
    /// Width parity with Apple's letter keycaps (e.g. 55 pt on Air 11" portrait) is
    /// deliberately deferred to K4: Dictus still draws the ten-key iPhone AZERTY row in K2
    /// (without Delete on row 1, Return on row 2, or Tab/Caps Lock), so a row cannot satisfy
    /// Apple's outer side insets, horizontal gaps, and letter width simultaneously. K2 keeps
    /// Apple's measured side insets and gaps and divides the remaining width across the
    /// current row's units: `(width - 2 * sideInset - 9 * keyGap) / 10`.
    public var keyPlane: KeyPlaneGeometry {
        KeyPlaneGeometry(
            keyHeight: keyHeight,
            rowPitch: rowPitch,
            bottomInset: gridBottomInset,
            sideInset: sideInset,
            keyGap: keyGap
        )
    }
}

// MARK: - The toolbar (#1181, K6a)

/// The mic pill of the keyboard bar, and the ☰ capsule that mirrors it (#641): its size, its
/// glyph, and where its halo goes.
///
/// `AnimatedMicButton` draws it in pill mode; its circle mode (DictusApp's Home mic) does not
/// read this. Platform-neutral so `swift test` can pin the numbers on the Mac.
public struct MicPillMetrics: Equatable, Sendable {
    public let width: CGFloat
    public let height: CGFloat
    /// The mic glyph's point size.
    public let glyphSize: CGFloat
    /// Whether the halo is a ring just inside the pill's edge (iPad) rather than a glass ring
    /// 5 pt outside it (iPhone). Outside, a 46 pt pill would need a 56 pt halo in a 52 pt bar
    /// (study, "Proposed sizes").
    public let ringsInside: Bool

    public init(width: CGFloat, height: CGFloat, glyphSize: CGFloat, ringsInside: Bool) {
        self.width = width
        self.height = height
        self.glyphSize = glyphSize
        self.ringsInside = ringsInside
    }

    /// Where the Smart Mode badge's centre sits from the pill's centre: on the lower-right
    /// corner, 4 pt in from the side and 5 pt from the bottom. (24, 13) on the iPhone's pill,
    /// the values the badge had before this existed.
    public var badgeOffset: CGSize { CGSize(width: width / 2 - 4, height: height / 2 - 5) }

    /// Today's pill, unchanged: 56 × 36, glyph 14, halo outside.
    public static let phone = MicPillMetrics(width: 56, height: 36, glyphSize: 14, ringsInside: false)
    /// The iPad pill (study, "Proposed sizes"): 72 × 46, glyph 18, halo inside.
    public static let pad = MicPillMetrics(width: 72, height: 46, glyphSize: 18, ringsInside: true)
}

/// Everything the keyboard's 52 pt bar draws at a size: its controls, its margins, its
/// suggestion slots.
///
/// Floating keyboards and iPhones use `.phone`. Docked iPads use `.pad`
/// (study, "The toolbar against Apple's bar
/// (#1181)", "Proposed sizes"): against Apple's iPad keys, the controls keep the proportion
/// they have on the iPhone (36 pt against 43 pt keys, 0.84), one size on every iPad and in
/// both orientations, as Apple's own bar is. **The bar keeps its 52 pt in both**: the
/// declared height (#166) does not move.
public struct KeyboardToolbarMetrics: Equatable, Sendable {
    /// The bar's height: 52 pt everywhere (#166).
    public static let barHeight: CGFloat = 52

    /// Above the controls, inside the bar. 4 on the iPhone (the mic's outside halo clears the
    /// keyboard's top border); 0 on the iPad, where the 46 pt controls sit centred with 3 pt
    /// above and 3 under.
    public let topPadding: CGFloat
    /// Between the screen's side edges and the first and last controls.
    public let sideMargin: CGFloat
    /// The mic pill, and the ☰ and ✕ capsules that take its footprint.
    public let pill: MicPillMetrics
    /// The height of every control in the bar: the gear's diameter, the Paste control, the
    /// centre-slot pills (undo, recovered text, paste the transcription), the suggestions.
    public let controlHeight: CGFloat
    /// The ☰ and ✕ glyphs.
    public let menuGlyphSize: CGFloat
    /// The gear glyph.
    public let gearGlyphSize: CGFloat
    /// The « Dictus Pro » pill: height, text, side padding.
    public let proPillHeight: CGFloat
    public let proTextSize: CGFloat
    public let proPillPadding: CGFloat
    /// Each suggestion slot's width when the three slots are centred on the screen, as
    /// Apple's are; nil for the iPhone's slots across the bar.
    public let suggestionSlotWidth: CGFloat?

    public init(
        topPadding: CGFloat, sideMargin: CGFloat, pill: MicPillMetrics, controlHeight: CGFloat,
        menuGlyphSize: CGFloat, gearGlyphSize: CGFloat, proPillHeight: CGFloat,
        proTextSize: CGFloat, proPillPadding: CGFloat, suggestionSlotWidth: CGFloat?
    ) {
        self.topPadding = topPadding
        self.sideMargin = sideMargin
        self.pill = pill
        self.controlHeight = controlHeight
        self.menuGlyphSize = menuGlyphSize
        self.gearGlyphSize = gearGlyphSize
        self.proPillHeight = proPillHeight
        self.proTextSize = proTextSize
        self.proPillPadding = proPillPadding
        self.suggestionSlotWidth = suggestionSlotWidth
    }

    /// The bar as it has always been: 12 pt margins, 4 pt above, the 56 × 36 pill, 36 pt
    /// controls, glyphs 17 and 19, a 28 pt Pro pill in 14 pt text, slots across the bar.
    public static let phone = KeyboardToolbarMetrics(
        topPadding: 4, sideMargin: 12, pill: .phone, controlHeight: 36,
        menuGlyphSize: 17, gearGlyphSize: 19, proPillHeight: 28,
        proTextSize: 14, proPillPadding: 12, suggestionSlotWidth: nil
    )

    /// The bar on a docked iPad keyboard. Every size is the same on every iPad and in both
    /// orientations; only the margin and the slot width follow the pose, because they follow
    /// Apple's key plane and Apple's bar.
    ///
    /// - Controls 46 pt, the pill 72 × 46 (glyph 18), the ☰ glyph 22, the gear 46 (glyph 24).
    /// - « Dictus Pro » 36 pt, text 17; its side padding grows with it (12 × 36 / 28 ≈ 15) so
    ///   the text keeps clear of the round ends.
    /// - Side margin: Apple's side inset, so the ☰ starts over the first key and the mic ends
    ///   over the last one once K2 draws Apple's keys.
    /// - Suggestion slots: Apple's slot width (`appleSuggestionSlotWidth`).
    public static func pad(_ size: PadKeyboardSize, _ orientation: KeyPlaneOrientation) -> KeyboardToolbarMetrics {
        KeyboardToolbarMetrics(
            topPadding: 0, sideMargin: PadKeyboardGeometry.apple(size, orientation).sideInset,
            pill: .pad, controlHeight: 46, menuGlyphSize: 22, gearGlyphSize: 24,
            proPillHeight: 36, proTextSize: 17, proPillPadding: 15,
            suggestionSlotWidth: appleSuggestionSlotWidth(size, orientation)
        )
    }

    /// The host can report a phone idiom on iPad. Check the hardware before interpreting
    /// the width, since even a landscape iPhone can exceed the floating keyboard threshold.
    public static func resolve(
        device: DeviceCapabilities, screen: CGSize, keyboardWidth: CGFloat
    ) -> KeyboardToolbarMetrics {
        guard device.isIPad else { return .phone }
        return forPose(PadKeyboardPose.resolve(screen: screen, keyboardWidth: keyboardWidth))
    }

    /// The bar for `pose`: `.pad` when docked, `.phone` when floating (iPadOS draws the
    /// iPhone's keyboard there, K5) or while the pose is unknown.
    public static func forPose(_ pose: PadKeyboardPose?) -> KeyboardToolbarMetrics {
        guard case .docked(let size, let orientation)? = pose else { return .phone }
        return .pad(size, orientation)
    }

    /// The width of one of the three suggestion slots Apple centres in its bar, between its
    /// 1 × 29 pt dividers, measured with `barscan` (study, "What Apple's bar is", table).
    public static func appleSuggestionSlotWidth(_ size: PadKeyboardSize, _ orientation: KeyPlaneOrientation) -> CGFloat {
        switch (size, orientation) {
        case (.mini, .portrait): return 151
        case (.mini, .landscape): return 267
        case (.elevenInch, .portrait): return 172
        case (.elevenInch, .landscape): return 275
        case (.thirteenInch, .portrait): return 155
        case (.thirteenInch, .landscape): return 224
        }
    }

    /// Space left above and under a control, inside the bar.
    public var controlClearance: CGFloat {
        (Self.barHeight - topPadding - controlHeight) / 2
    }
}

// MARK: - The recording overlay (#1320, K6b)

/// Layout metrics for the keyboard recording overlay (`RecordingOverlay`).
///
/// iPhones and floating iPad keyboards (< 500 pt) use `.phone`, today's layout unchanged.
/// Docked iPad keyboards use `.pad`: K6a's pills, and the toolbar's own side margin, so ✕
/// takes the ☰'s place and ✓ the mic's, with the waveform across the whole width.
/// **The top bar keeps its 52 pt in both**: the declared height (#166) does not move.
///
/// A first version put the docked panel in a centred 520 pt column. On Pierre's 11" turned
/// (1,194 pt) that is 44 % of the keyboard, and it read as « tout petit » (2026-12-23).
public struct RecordingOverlayMetrics: Equatable, Sendable {
    /// Whether this is the docked iPad layout.
    public let isDockedPad: Bool
    /// Cancel / validate pill dimensions (shared with `KeyboardToolbarMetrics.pill`).
    public let pill: MicPillMetrics
    /// Point size of the ✕ / ✓ SF Symbol inside each pill.
    public let pillGlyphSize: CGFloat
    /// Top bar padding above the pills.
    public let topBarTopPadding: CGFloat
    /// Top bar padding below the pills.
    public let topBarBottomPadding: CGFloat
    /// From the keyboard's left edge to ✕.
    public let topBarLeadingPadding: CGFloat
    /// From ✓ to the keyboard's right edge.
    public let topBarTrailingPadding: CGFloat
    /// From the keyboard's side edges to the waveform.
    public let waveformHorizontalPadding: CGFloat
    /// Maximum bar height of the waveform.
    public let waveformMaxHeight: CGFloat
    /// Armed Smart Mode badge icon point size.
    public let badgeIconSize: CGFloat
    /// Armed Smart Mode badge label point size.
    public let badgeTextSize: CGFloat
    /// Armed Smart Mode badge horizontal padding.
    public let badgeHorizontalPadding: CGFloat
    /// Armed Smart Mode badge capsule height.
    public let badgeHeight: CGFloat
    /// Base font size for the elapsed timer (scaled with Dynamic Type in the view).
    public let timerFontSize: CGFloat

    /// The recording overlay as it has always been on iPhone and floating iPad keyboards:
    /// full width, 56 × 36 pills (glyph 18), 10/6 vertical and 12/17 horizontal bar padding,
    /// 2 pt waveform inset, 120 pt waveform max height, 28 pt badge, 20 pt timer.
    public static let phone = RecordingOverlayMetrics(
        isDockedPad: false, pill: .phone, pillGlyphSize: 18,
        topBarTopPadding: 10, topBarBottomPadding: 6,
        topBarLeadingPadding: 12, topBarTrailingPadding: 17,
        waveformHorizontalPadding: 2, waveformMaxHeight: 120,
        badgeIconSize: 12, badgeTextSize: 14,
        badgeHorizontalPadding: 12, badgeHeight: 28,
        timerFontSize: 20
    )

    /// The recording overlay on a docked iPad keyboard, across the whole keyboard: K6a's
    /// 72 × 46 pills (glyph 22, 3 pt clearance in the 52 pt bar), a 36 pt badge (17 pt text),
    /// and the toolbar's side margin (Apple's key inset) for the pills and the waveform.
    public static func pad(_ size: PadKeyboardSize, _ orientation: KeyPlaneOrientation) -> RecordingOverlayMetrics {
        let margin = KeyboardToolbarMetrics.pad(size, orientation).sideMargin
        return RecordingOverlayMetrics(
            isDockedPad: true, pill: .pad, pillGlyphSize: 22,
            topBarTopPadding: 3, topBarBottomPadding: 3,
            topBarLeadingPadding: margin, topBarTrailingPadding: margin,
            waveformHorizontalPadding: margin, waveformMaxHeight: 144,
            badgeIconSize: 15, badgeTextSize: 17,
            badgeHorizontalPadding: 15, badgeHeight: 36,
            timerFontSize: 24
        )
    }

    /// Resolve recording overlay metrics from hardware, screen size and keyboard width.
    /// Mirrors `KeyboardToolbarMetrics.resolve`: hardware is checked first so a wide
    /// landscape iPhone stays on `.phone`.
    public static func resolve(
        device: DeviceCapabilities, screen: CGSize, keyboardWidth: CGFloat
    ) -> RecordingOverlayMetrics {
        guard device.isIPad else { return .phone }
        return forPose(PadKeyboardPose.resolve(screen: screen, keyboardWidth: keyboardWidth))
    }

    /// Resolve both metrics and concrete layout consumed by `RecordingOverlay` and
    /// `KeyboardWaveformView` at `keyboardWidth`.
    public static func resolveLayout(
        device: DeviceCapabilities, screen: CGSize, keyboardWidth: CGFloat
    ) -> (metrics: RecordingOverlayMetrics, layout: RecordingOverlayLayout) {
        let metrics = resolve(device: device, screen: screen, keyboardWidth: keyboardWidth)
        return (metrics, metrics.layout(for: keyboardWidth))
    }

    /// `.pad` when docked on iPad; `.phone` when floating or while the pose is unknown.
    public static func forPose(_ pose: PadKeyboardPose?) -> RecordingOverlayMetrics {
        guard case .docked(let size, let orientation)? = pose else { return .phone }
        return .pad(size, orientation)
    }

    /// Total height of the top bar: always 52 pt (`KeyboardToolbarMetrics.barHeight`).
    public var topBarHeight: CGFloat {
        topBarTopPadding + pill.height + topBarBottomPadding
    }

    /// Vertical offset that aligns the centred Smart Mode badge with the pills' centre
    /// (+2 pt on iPhone for the asymmetric 10/6 bar padding; 0 pt on iPad for symmetric 3/3).
    public var badgeVerticalOffset: CGFloat {
        (topBarTopPadding - topBarBottomPadding) / 2
    }

    /// Whether inactive recording footers render a hidden styled timer text so SwiftUI
    /// reserves the actual rendered line height (preventing vertical waveform shifts on
    /// docked iPad where the 24 pt timer line height exceeds its font size). Compact
    /// layouts (iPhone and floating iPad) keep the existing placeholder unchanged.
    public var reservesRenderedTimerLineHeight: Bool { isDockedPad }

    /// The waveform `RecordingOverlay` draws in a keyboard `keyboardWidth` pt wide.
    ///
    /// Compact layouts draw one bar per level, sharing the width. A docked iPad is two to
    /// three times as wide, where 30 bars would be slabs up to 43 pt wide: it keeps bars of
    /// about `dockedBarWidth` and draws as many as the width takes.
    public func layout(for keyboardWidth: CGFloat) -> RecordingOverlayLayout {
        let width = max(0, keyboardWidth - 2 * waveformHorizontalPadding)
        let spacing = RecordingOverlayLayout.waveformBarSpacing
        let levels = RecordingOverlayLayout.waveformLevelCount
        let pitch = RecordingOverlayLayout.dockedBarWidth + spacing
        let count = isDockedPad ? max(levels, Int(((width + spacing) / pitch).rounded())) : levels
        return RecordingOverlayLayout(
            waveformWidth: width,
            waveformBarCount: count,
            waveformBarWidth: max(0, (width - CGFloat(count - 1) * spacing) / CGFloat(count)),
            waveformBarSpacing: spacing
        )
    }

    /// Height the overlay gives the waveform in a `panelHeight` pt tall panel, from the
    /// rendered line heights of the two footer rows.
    ///
    /// On a docked iPad it is `waveformMaxHeight`, capped by what the top bar and the footer
    /// leave: K3's docked panels (336 pt and up) only run short at large text sizes. Every
    /// state passes the same rows, so the waveform keeps its size and place between them.
    ///
    /// Compact layouts always get `waveformMaxHeight`. So does a panel no taller than the
    /// top bar: that is the first frame, before the hosting view grows from the toolbar's
    /// height, and capping there would draw the waveform squashed for one frame.
    public func waveformHeight(
        panelHeight: CGFloat, timerLineHeight: CGFloat, captionLineHeight: CGFloat
    ) -> CGFloat {
        guard isDockedPad, panelHeight > topBarHeight else { return waveformMaxHeight }
        let footer = timerLineHeight + Self.timerBottomPadding + captionLineHeight + Self.captionBottomPadding
        return min(waveformMaxHeight, max(0, panelHeight - topBarHeight - footer - 2 * Self.waveformVerticalSpacing))
    }

    /// Smallest gap above and below the waveform.
    public static let waveformVerticalSpacing: CGFloat = 8
    /// Padding under the timer row of the footer.
    public static let timerBottomPadding: CGFloat = 4
    /// Padding under the caption row of the footer.
    public static let captionBottomPadding: CGFloat = 8
}

/// The waveform resolved for a keyboard width, shared between the renderer
/// (`RecordingOverlay` / `KeyboardWaveformView`) and unit tests (#1320), so the tests assert
/// on the bar count, width and spacing that are drawn.
public struct RecordingOverlayLayout: Equatable, Sendable {
    /// Number of energy levels `KeyboardWaveformDriver` animates.
    public static let waveformLevelCount = ProcessingWaveform.barCount
    /// Horizontal gap between consecutive bars in `KeyboardWaveformView`.
    public static let waveformBarSpacing: CGFloat = 2
    /// The bar width a docked iPad aims for: the iPhone's (about 12 pt) at K6a's 72 / 56.
    public static let dockedBarWidth: CGFloat = 15

    public let waveformWidth: CGFloat
    /// Bars drawn: one per level on compact layouts, more on a docked iPad.
    public let waveformBarCount: Int
    /// Width of each bar. The docked renderer applies it; compact layouts let the stack share
    /// the width, as they always have.
    public let waveformBarWidth: CGFloat
    public let waveformBarSpacing: CGFloat

    /// The height level of bar `index` out of `barCount`, read from a waveform of
    /// `waveformLevelCount` levels: the level itself when there is one bar per level, else
    /// the blend of the two levels the bar falls between. The ends always match.
    public static func level(ofBar index: Int, barCount: Int, levels: (Int) -> Float) -> Float {
        let last = waveformLevelCount - 1
        guard barCount != waveformLevelCount, barCount > 1 else { return levels(index) }
        let position = Double(index) * Double(last) / Double(barCount - 1)
        let lower = min(max(Int(position), 0), last)
        let fraction = Float(position - Double(lower))
        guard fraction > 0, lower < last else { return levels(lower) }
        return levels(lower) * (1 - fraction) + levels(lower + 1) * fraction
    }
}
