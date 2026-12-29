// DictusKeyboard/Views/RecordingOverlay.swift
import SwiftUI
import DictusCore

/// Full-screen recording overlay that replaces the keyboard during active recording.
/// Shows different visual states based on DictationStatus:
/// - .requested: flat waveform bars, "Démarrage..." text, cancel-only button
/// - .recording: live waveform, elapsed timer, cancel + stop buttons
/// - .transcribing: sine-sweep waveform, "Transcription..." text
/// - .processing: travelling-peak waveform, "Traitement..." text (#267)
///
/// WHY this replaces the keyboard:
/// Wispr Flow-inspired design -- when recording, the keyboard area transforms into
/// an immersive recording UI. This prevents accidental key presses during dictation
/// and provides clear visual feedback that the mic is active.
///
/// WHY dedicated keyboard waveform driver:
/// The shared BrandWaveform uses TimelineView, which proved fragile inside the keyboard
/// extension after suspension/resume. The keyboard now owns a single explicit animation
/// driver that starts and stops with the overlay lifecycle, while this view stays a thin
/// container around rendering and controls.
struct RecordingOverlay: View {
    /// The stage to draw — `KeyboardState.displayedDictationStatus`, not the raw
    /// dictation status (#309). The two differ for at most half a second, while a
    /// transcription that returned faster than the eye can read it is held on screen.
    ///
    /// The probes below therefore report what was *drawn*, which is what they are for.
    /// The pipeline's own transitions are logged unchanged by `KeyboardState`, and the
    /// hold itself by its `transcribingHoldArmed` / `transcribingHoldReleased` probes,
    /// so a log still says both what happened and what the user saw.
    let dictationStatus: DictationStatus
    let waveformEnergy: [Float]
    let elapsedSeconds: Double
    @ObservedObject var waveformDriver: KeyboardWaveformDriver
    let onCancel: () -> Void
    let onStop: () -> Void

    /// Display name of the armed Smart Mode, or nil for Normal (#79).
    ///
    /// The armed Smart Mode, or nil for Normal (#79).
    ///
    /// **This is the indicator that makes a sticky mode safe.** The mode survives
    /// restarts and can have been armed a week ago; the mic pill's badge names it,
    /// but by the time the overlay is up the mic is gone and the badge with it.
    /// Naming it here means the user reads "List" while speaking, with the cancel
    /// button one tap away — which is the difference between a setting they forgot
    /// and a setting that cost them a dictation.
    var armedSmartMode: SmartMode?

    /// The controller whose view drew this overlay, for the ghost-overlay probe (build 77).
    var controllerID: String = "unknown"

    /// Layout metrics for the overlay: `.phone` (full width) on iPhone and floating iPad
    /// keyboards, `.pad` (K6a pill sizes and the toolbar's margins) on docked iPad keyboards (#1320).
    let metrics: RecordingOverlayMetrics

    /// Waveform layout resolved for the current keyboard width (#1320).
    let layout: RecordingOverlayLayout

    /// Height of the area the overlay fills, which caps the waveform (#1320, #1337).
    let panelHeight: CGFloat

    @State private var instanceID = String(UUID().uuidString.prefix(8))

    /// Adaptive foreground color -- dark on light keyboard, light on dark keyboard.
    @Environment(\.colorScheme) private var colorScheme

    /// Timer font size scales with Dynamic Type.
    ///
    /// WHY @ScaledMetric:
    /// Keyboard extensions should respect Dynamic Type. Using @ScaledMetric makes
    /// the timer font size scale proportionally with the user's text size setting,
    /// while keeping monospaced design for proper digit alignment.
    @ScaledMetric private var timerFontSize: CGFloat

    init(
        dictationStatus: DictationStatus,
        waveformEnergy: [Float],
        elapsedSeconds: Double,
        waveformDriver: KeyboardWaveformDriver,
        onCancel: @escaping () -> Void,
        onStop: @escaping () -> Void,
        armedSmartMode: SmartMode? = nil,
        controllerID: String = "unknown",
        metrics: RecordingOverlayMetrics = .phone,
        layout: RecordingOverlayLayout? = nil,
        panelHeight: CGFloat = 0
    ) {
        self.dictationStatus = dictationStatus
        self.waveformEnergy = waveformEnergy
        self.elapsedSeconds = elapsedSeconds
        self.waveformDriver = waveformDriver
        self.onCancel = onCancel
        self.onStop = onStop
        self.armedSmartMode = armedSmartMode
        self.controllerID = controllerID
        self.metrics = metrics
        self.layout = layout ?? metrics.layout(for: 0)
        self.panelHeight = panelHeight
        self._timerFontSize = ScaledMetric(wrappedValue: metrics.timerFontSize)
    }

    /// The waveform's height, from the real line heights of the footer's two rows at the
    /// user's text size (the timer's font and `.dictusCaption`, which is `.caption`).
    ///
    /// Compact layouts need the line heights too: on a turned iPhone the panel is too short
    /// for the full waveform, and overflowing it pushes ✕ and ✓ up (#1337).
    private var waveformHeight: CGFloat {
        metrics.waveformHeight(
            panelHeight: panelHeight,
            timerLineHeight: UIFont.monospacedSystemFont(ofSize: timerFontSize, weight: .medium).lineHeight.rounded(.up),
            captionLineHeight: UIFont.preferredFont(forTextStyle: .caption1).lineHeight.rounded(.up)
        )
    }

    private var foregroundColor: Color {
        colorScheme == .dark ? .white : Color(white: 0.15)
    }

    /// Shared with `ToolbarView`'s pill icons so the two bars stay one system
    /// (#241). Same values as the local definition it replaces.
    private var secondaryForeground: Color { .dictusPillIconSecondary }

    var body: some View {
        VStack(spacing: 0) {
            // Top bar: varies by state but has consistent height. The armed-mode
            // badge is stacked over it rather than placed inside its branches
            // because all three reserve the same 52 pt and the badge belongs in the
            // centre of all three — including `.transcribing` / `.processing`, whose
            // bar is deliberately empty and whose wait is the longest.
            ZStack {
                topBar
                armedModeBadge
            }

            // Waveform area fills remaining space between topBar and footer.
            // WHY no height GeometryReader: On the first frame, the hosting view may still be
            // at toolbar height (52pt) before expanding to full keyboard height.
            // Reading height would render the waveform compressed at the top for ~1 frame.
            // Using a fixed maxHeight + Spacers ensures the waveform is centered from the first frame.
            // The panel's height only caps it, and that first short frame is ignored
            // (`RecordingOverlayMetrics.waveformHeight`).
            VStack(spacing: RecordingOverlayMetrics.waveformVerticalSpacing) {
                Spacer(minLength: 0)

                KeyboardWaveformView(
                    maxHeight: waveformHeight,
                    driver: waveformDriver,
                    barCount: layout.waveformBarCount,
                    barSpacing: layout.waveformBarSpacing,
                    barWidth: metrics.isDockedPad ? layout.waveformBarWidth : nil
                )
                .padding(.horizontal, metrics.waveformHorizontalPadding)

                Spacer(minLength: 0)
            }
            .frame(maxHeight: .infinity)

            // Footer: varies by state
            footer
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.clear)
        .onAppear {
            PersistentLog.log(.diagnosticProbe(
                component: "RecordingOverlay",
                instanceID: instanceID,
                action: "onAppear",
                details: "status=\(dictationStatus.rawValue) energyCount=\(waveformEnergy.count) controllerID=\(controllerID)"
            ))
            PersistentLog.log(.overlayBodyEvaluated(
                status: dictationStatus.rawValue,
                showsOverlay: true,
                energyCount: waveformEnergy.count
            ))
        }
        .onDisappear {
            PersistentLog.log(.diagnosticProbe(
                component: "RecordingOverlay",
                instanceID: instanceID,
                action: "onDisappear",
                details: "status=\(dictationStatus.rawValue)"
            ))
        }
        .onChange(of: dictationStatus) { _, newStatus in
            PersistentLog.log(.diagnosticProbe(
                component: "RecordingOverlay",
                instanceID: instanceID,
                action: "statusChanged",
                details: "newStatus=\(newStatus.rawValue) energyCount=\(waveformEnergy.count)"
            ))
        }
    }

    // MARK: - Top bar (varies by state)

    /// Top bar with recording control buttons.
    ///
    /// WHY @ViewBuilder: Each state shows different buttons but reserves the same
    /// vertical space (10pt + 36pt pill + 6pt = 52pt total), so the BrandWaveform
    /// below never shifts vertically during state transitions.
    ///
    /// WHY 10pt on top and not 6 (#241 device feedback): this bar replaces
    /// `ToolbarView`, which is 52pt tall with 4pt of top padding and centres its
    /// pills — putting their top edge at y=10. At 6pt these pills sat 4pt higher,
    /// so starting a recording made both of them visibly jump up a notch. The
    /// asymmetric padding is what makes the two bars interchangeable.
    ///
    /// Horizontal alignment was already correct: the 17pt trailing inset offsets
    /// the mic's 66pt ring around its 56pt pill, so the right-hand pill keeps the
    /// same edge in both bars.
    @ViewBuilder
    private var topBar: some View {
        switch dictationStatus {
        case .requested:
            // Cancel only (no stop button -- nothing to stop yet)
            HStack {
                PillButton(icon: "xmark", color: secondaryForeground, metrics: metrics) {
                    HapticFeedback.recordingStopped()
                    onCancel()
                }
                Spacer()
            }
            .padding(.leading, metrics.topBarLeadingPadding)
            .padding(.trailing, metrics.topBarTrailingPadding)
            .padding(.top, metrics.topBarTopPadding)
            .padding(.bottom, metrics.topBarBottomPadding)

        case .transcribing, .processing:
            // Reserve same height as button row so waveform doesn't shift.
            // The LLM stage is not cancellable (#267), so it shows the same empty
            // bar as transcription rather than a button that would do nothing.
            Color.clear
                .frame(height: metrics.pill.height)
                .padding(.horizontal, metrics.topBarLeadingPadding)
                .padding(.top, metrics.topBarTopPadding)
                .padding(.bottom, metrics.topBarBottomPadding)

        default:
            // Cancel (left) and validate (right) -- pill-shaped Liquid Glass buttons
            HStack {
                PillButton(icon: "xmark", color: secondaryForeground, metrics: metrics) {
                    HapticFeedback.recordingStopped()
                    onCancel()
                }

                Spacer()

                PillButton(icon: "checkmark", color: .dictusSuccess, metrics: metrics, replacesMic: true) {
                    HapticFeedback.recordingStopped()
                    onStop()
                }
            }
            .padding(.leading, metrics.topBarLeadingPadding)
            .padding(.trailing, metrics.topBarTrailingPadding)
            .padding(.top, metrics.topBarTopPadding)
            .padding(.bottom, metrics.topBarBottomPadding)
        }
    }

    /// The armed mode's name, centred between the top bar's two pills (#79).
    ///
    /// WHY `metrics.badgeVerticalOffset`: on iPhone the bar's padding is asymmetric — 10 pt
    /// above, 6 pt below, matching `ToolbarView` (see `topBar`) — so the pills' centre sits
    /// 2 pt below the region's. On docked iPad the padding is symmetric (3 / 3) and the
    /// offset is 0.
    ///
    /// Renders nothing at all for Normal. An "off" state announced on every dictation
    /// is noise, and the absence is already unambiguous — the mic that opened this
    /// was blue.
    @ViewBuilder
    private var armedModeBadge: some View {
        if let armedSmartMode {
            HStack(spacing: 5) {
                Image(systemName: armedSmartMode.icon)
                    .font(.system(size: metrics.badgeIconSize, weight: .semibold))

                Text(armedSmartMode.localizedDisplayName)
                    .font(.system(size: metrics.badgeTextSize, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundColor(.dictusAccent)
            .padding(.horizontal, metrics.badgeHorizontalPadding)
            .frame(height: metrics.badgeHeight)
            .background(Capsule().fill(Color.dictusAccent.opacity(0.14)))
            .offset(y: metrics.badgeVerticalOffset)
        }
    }

    // MARK: - Footer (varies by state)

    /// Styled timer line shared between active recording and docked iPad inactive
    /// placeholders so both reserve the exact same rendered line height.
    private func timerText(
        _ value: String, bottomPadding: CGFloat = RecordingOverlayMetrics.timerBottomPadding
    ) -> some View {
        Text(value)
            .font(.system(size: timerFontSize, weight: .medium, design: .monospaced))
            .foregroundColor(foregroundColor)
            .padding(.bottom, bottomPadding)
    }

    /// Placeholder reserving the timer row's height in inactive states so the centred
    /// waveform never shifts vertically when the timer appears or disappears.
    ///
    /// On docked iPad (`metrics.reservesRenderedTimerLineHeight`), render the same styled
    /// timer text hidden so SwiftUI reserves its actual rendered line height instead of
    /// only the smaller raw font size. Compact layouts (iPhone and floating iPad) keep the
    /// existing `Color.clear` placeholder unchanged to preserve #1320's scope.
    @ViewBuilder
    private var inactiveTimerPlaceholder: some View {
        if metrics.reservesRenderedTimerLineHeight {
            timerText(formattedTime)
                .hidden()
                .accessibilityHidden(true)
        } else {
            Color.clear
                .frame(height: timerFontSize)
                .padding(.bottom, RecordingOverlayMetrics.timerBottomPadding)
        }
    }

    /// Footer with status text and optional timer.
    /// WHY matching heights: Each state reserves the same total footer height
    /// (timer line + caption line + padding) so the BrandWaveform above never
    /// shifts vertically during state transitions.
    @ViewBuilder
    private var footer: some View {
        switch dictationStatus {
        case .requested:
            inactiveTimerPlaceholder

            Text("Starting...")
                .font(.dictusCaption)
                .foregroundColor(secondaryForeground)
                .padding(.bottom, RecordingOverlayMetrics.captionBottomPadding)

        case .transcribing:
            inactiveTimerPlaceholder

            Text("Transcribing...")
                .font(.dictusCaption)
                .foregroundColor(secondaryForeground)
                .padding(.bottom, RecordingOverlayMetrics.captionBottomPadding)

        case .processing:
            // Same two lines, same heights, same paddings as every other state --
            // only the caption differs. Naming the stage is half of #267: the
            // animation says "something else is happening", the label says what.
            inactiveTimerPlaceholder

            // #79 will want the armed Smart Mode's name here instead of the generic
            // stage name. There is no armed mode to read today -- `ProFeature`
            // .smartMode is a paywall flag, not a selection -- so this stays one
            // string until that state exists.
            Text("Processing...")
                .font(.dictusCaption)
                .foregroundColor(secondaryForeground)
                .padding(.bottom, RecordingOverlayMetrics.captionBottomPadding)

        default:
            timerText(
                formattedTime, bottomPadding: microphoneName == nil ? RecordingOverlayMetrics.timerBottomPadding : 0
            )

            Text("Listening...")
                .font(.dictusCaption)
                .foregroundColor(secondaryForeground)
                .padding(.bottom, microphoneName == nil ? RecordingOverlayMetrics.captionBottomPadding : 0)

            // The microphone in use (#1327), in the height of the two paddings above, which are
            // given up: the footer keeps the height it has in every other state, on iPad too.
            if let microphoneName {
                Text("Microphone: \(microphoneName)")
                    .font(.system(size: 10))
                    .foregroundColor(secondaryForeground)
                    .lineLimit(1)
                    .padding(.horizontal, 12)
                    .frame(height: RecordingOverlayMetrics.timerBottomPadding
                        + RecordingOverlayMetrics.captionBottomPadding)
            }
        }
    }

    /// Read at each frame while recording, with or without a `waveformUpdate` from DictusApp:
    /// this view observes `waveformDriver`, whose display link publishes at every tick.
    private var microphoneName: String? { MicrophoneInUse.current(in: AppGroup.defaults) }

    // MARK: - Helpers

    private var formattedTime: String {
        let minutes = Int(elapsedSeconds) / 60
        let seconds = Int(elapsedSeconds) % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }

    // MARK: - Pill Button

    /// Pill-shaped recording control button with Liquid Glass styling.
    ///
    /// WHY pill shape instead of SF Symbol circles:
    /// The old xmark.circle.fill / checkmark.circle.fill were small and hard to tap.
    /// Pill buttons (56x36) match the toolbar mic button shape, create visual consistency
    /// across the recording UI, and provide a larger hit target.
    ///
    /// Each pill keeps the outline of the control it takes the place of, so the bar does not
    /// jump when a recording starts (#1337). ✕ replaces ☰: the same bare capsule. ✓ replaces
    /// the mic, whose outline on the iPhone is its halo, 68 × 48 around the 56 × 36 pill:
    /// without a ring of its own, ✓ read smaller than the mic although both pills measured
    /// the same. On a docked iPad the mic's halo lies inside its pill
    /// (`MicPillMetrics.ringsInside`), so the 72 × 46 capsule is already the whole outline.
    private struct PillButton: View {
        let icon: String
        let color: Color
        let metrics: RecordingOverlayMetrics
        /// Whether this pill stands where the mic was, and so wears the mic's halo.
        var replacesMic = false
        let action: () -> Void

        var body: some View {
            Button(action: action) {
                Image(systemName: icon)
                    .font(.system(size: metrics.pillGlyphSize, weight: .semibold))
                    .foregroundColor(color)
                    .frame(width: metrics.pill.width, height: metrics.pill.height)
                    .contentShape(Rectangle())
                    // Flat: iOS 26's glass shadow was cut in a straight line just above the
                    // pill, where the keyboard's own view ends (#1336).
                    .dictusFlatGlass(in: Capsule())
                    // A background, so the ring adds nothing to the layout: the pill stays
                    // on the mic's place. Values of the mic's halo at rest, in the ✓'s colour.
                    .background {
                        if replacesMic, !metrics.pill.ringsInside {
                            DictusHalo(isPill: true, color: color, opacity: 0.45, lineWidth: 2)
                        }
                    }
            }
            .buttonStyle(GlassPressStyle())
        }
    }
}
