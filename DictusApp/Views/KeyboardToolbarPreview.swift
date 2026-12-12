// DictusApp/Views/KeyboardToolbarPreview.swift
// The top of the Dictus keyboard, read-only, for the accent preview in Settings › Appearance
// (#1235).
import SwiftUI
import DictusCore

/// The keyboard's 52 pt bar at rest, as the keyboard draws it on an iPhone: ☰ on the left in
/// its glass capsule, the mic pill on the right.
///
/// WHY a mirror and not the keyboard's toolbar view itself: that view belongs to the keyboard
/// target and reads the keyboard's state machine; moving it, or faking that state in the app,
/// would put the keyboard's state in the app. What the preview has to show is the colour, and
/// the colour lives in the pieces this view takes from DictusCore, unchanged:
///
/// - the pill is `AnimatedMicButton` with `isPill: true` and
///   `KeyboardToolbarMetrics.phone.pill`, as the keyboard draws it, at rest
///   (`DictationStatus.idle`) and without the idle glow;
/// - the sizes are `KeyboardToolbarMetrics.phone` and the bar is
///   `KeyboardToolbarMetrics.barHeight` (52 pt, #166);
/// - the accent comes from the same tokens the keyboard draws (`AccentTheme`, #1186).
///
/// No gesture, no haptic, no action: `allowsHitTesting(false)`, and hidden from VoiceOver.
struct KeyboardToolbarPreview: View {
    private let metrics = KeyboardToolbarMetrics.phone

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack {
            Image(systemName: "line.3.horizontal")
                .font(.system(size: metrics.menuGlyphSize, weight: .medium))
                .foregroundColor(.dictusPillIconSecondary)
                .frame(width: metrics.pill.width, height: metrics.controlHeight)
                .dictusGlass(in: Capsule())
            Spacer()
            AnimatedMicButton(status: DictationStatus.idle, isPill: true, animatesIdleGlow: false,
                              pillMetrics: metrics.pill, onTap: {})
        }
        .padding(.horizontal, metrics.sideMargin)
        .padding(.top, metrics.topPadding)
        .frame(height: KeyboardToolbarMetrics.barHeight)
        // The keyboard backdrops the accent is checked on (`AccentDerivation`).
        .background(colorScheme == .dark ? Color(hex: 0x171717) : Color(hex: 0xDDDFE3))
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
