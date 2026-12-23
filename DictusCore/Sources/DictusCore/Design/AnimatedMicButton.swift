#if os(iOS)
// DictusCore/Sources/DictusCore/Design/AnimatedMicButton.swift
// Animated microphone button with visual states for idle, recording, transcribing, and success.
import SwiftUI

/// Animated mic button with 4 visual states matching dictation lifecycle.
///
/// WHY separate from keyboard ToolbarView mic button:
/// ToolbarView's mic is a compact icon in the keyboard toolbar. This AnimatedMicButton
/// is a larger, more prominent button for the main app's HomeView -- different visual
/// treatment, same functional purpose.
///
/// State machine:
/// - idle/ready: soft blue glow pulsing at 2s interval
/// - recording: red pulse ring scaling 1.0-1.3 at 0.8s interval
/// - transcribing/processing: blue shimmer sweep moving left-to-right at 1.5s
///   (this button is the main app's; the two stages are told apart in the keyboard
///   overlay and the Dynamic Island, which is where the user waits -- see #267)
/// - failed: same as idle (reset to inviting state)
/// - Transition from either post-recording stage to ready: brief green flash (0.3s fade)
public struct AnimatedMicButton: View {
    public let status: DictationStatus
    public let isPill: Bool

    /// The armed Smart Mode's mark, drawn on the button's corner, or nil when there
    /// is nothing armed. A glyph for Notes, the target's code for Translate — see
    /// `SmartModeBadge` for why the two are not the same thing.
    ///
    /// A parameter since #79, and a badge rather than a colour. The obvious signal
    /// was to recolour the pill, and it was built twice and refused on sight both
    /// times: the resting pill is *already* the accent blue, so any second colour on
    /// it reads as a foreign element pasted onto the product rather than as a state
    /// of it. The badge changes the button's silhouette instead, which is the axis
    /// the design had left free — it costs zero width in the most contested 32 pt of
    /// the UI, it survives every status the button can be in, and it names *which*
    /// mode instead of merely saying that one exists.
    ///
    /// It never replaces anything the status owns. Recording stays red and the two
    /// post-recording stages stay in their washed accent, because those describe what
    /// the phone is doing right now and outrank a setting — a red mic must mean
    /// recording on every screen of this product.
    public let badge: SmartModeBadge?

    /// Whether the resting glow breathes, or simply sits at a fixed opacity.
    ///
    /// `true` — the default, and the app's behaviour — is the 2 s `repeatForever`
    /// this button was written for: the recording screen is large, it is the thing
    /// the user is looking at, and the breathing is what says the mic is live.
    ///
    /// `false` exists for the keyboard extension (#510). The glow's `repeatForever`
    /// is the *only* reason the keyboard never stops compositing: measured on an
    /// iPhone 17 Pro simulator, idle with nothing being touched, Dictus redrew at
    /// 66 fps with no gap longer than 35 ms, against 18.8 fps and half-second gaps
    /// for Apple's keyboard in the same field. Disabling this one line dropped it to
    /// 10.5 fps, twice in a row, with nothing else changed. The maintainer's call is
    /// that a 56×36 pill is too small for the effect to be perceptible anyway, so a
    /// keyboard extension under a memory ceiling (~177 MB measured on iPhone 15 Pro Max (#992), varies by device) should not hold a compositing loop
    /// open for its whole lifetime to draw it.
    ///
    /// It gates the idle glow only. `startRecordingAnimation` and
    /// `startTranscribingAnimation` are untouched in both modes: those run during a
    /// dictation, where the motion carries state the user needs.
    public let animatesIdleGlow: Bool

    /// What the resting button shows instead of the plain mic, or nil for the mic.
    ///
    /// The app's Home mic only (#489): there the button is 72 pt across and the mode
    /// dial sits around it, so it can carry the mode's own glyph and the brand's deep
    /// blue. The keyboard pill never passes one — its 36 pt and the rule #79 set for
    /// it (a badge, never a second colour) stand. Ignored outside the resting states:
    /// recording and transcribing keep their own fills.
    public let face: MicFace?

    /// Whether the button shrinks and fades under the finger. True everywhere but on the
    /// Home mic while its Smart Mode dial is open (#489): the finger is still down, so the
    /// press would keep the mic shrunk while the dial grows it.
    public let showsPressFeedback: Bool

    /// The pill's size, glyph and halo placement (#1181): `.phone` everywhere but in the
    /// docked keyboard bar on an iPad, which passes `.pad`.
    /// Ignored in circle mode: the Home mic keeps its 72 pt circle and its outside halo.
    public let pillMetrics: MicPillMetrics

    /// What VoiceOver calls the button, or nil to leave it as SwiftUI derives it (#397).
    ///
    /// A parameter rather than a string written here because DictusCore ships no string
    /// catalog: each target owns its words, the way `SmartMode.localizedDisplayName` has
    /// a twin per target. Nil by default so a caller that sets its own label, as the
    /// app's Home mic does, keeps it unchanged.
    public let spokenLabel: String?

    /// What VoiceOver reads after the label — the dictation's state and the armed
    /// Smart Mode — or nil for no value (#397). Applied only with a `spokenLabel`: a
    /// value without a label would be the unnamed button this exists to fix.
    public let spokenValue: String?

    public let onTap: () -> Void

    public init(status: DictationStatus,
                isPill: Bool = false,
                badge: SmartModeBadge? = nil,
                animatesIdleGlow: Bool = true,
                face: MicFace? = nil,
                showsPressFeedback: Bool = true,
                pillMetrics: MicPillMetrics = .phone,
                spokenLabel: String? = nil,
                spokenValue: String? = nil,
                onTap: @escaping () -> Void) {
        self.status = status
        self.isPill = isPill
        self.badge = badge
        self.animatesIdleGlow = animatesIdleGlow
        self.face = face
        self.showsPressFeedback = showsPressFeedback
        self.pillMetrics = pillMetrics
        self.spokenLabel = spokenLabel
        self.spokenValue = spokenValue
        self.onTap = onTap
    }

    /// A resting face for the round mic: a glyph, an optional caption under it (a
    /// translation's target code), and the fill.
    public struct MicFace: Equatable {
        public let symbol: String
        public let caption: String?
        public let fill: Color

        public init(symbol: String, caption: String? = nil, fill: Color) {
            self.symbol = symbol
            self.caption = caption
            self.fill = fill
        }
    }

    /// The face in force: only at rest, where `isTappable` is true.
    private var restingFace: MicFace? { isTappable ? face : nil }

    // MARK: - Animation State

    @State private var pulseScale: CGFloat = 1.0
    @State private var glowOpacity: Double = 0.3
    @State private var shimmerOffset: CGFloat = -1.0
    @State private var showSuccessFlash: Bool = false
    @State private var previousStatus: DictationStatus = .idle

    /// Reduce Motion stills the idle glow, as `animatesIdleGlow == false` does (#489).
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Circle mode: 72pt diameter. Pill mode: `pillMetrics`, 56x36 in the keyboard toolbar
    /// (72x46 on an iPad with the switch on, #1181).
    private var buttonWidth: CGFloat { isPill ? pillMetrics.width : 72 }
    private var buttonHeight: CGFloat { isPill ? pillMetrics.height : 72 }

    /// Whether the halo is drawn as a ring inside the pill's edge, over the fill (#1181).
    /// Never in circle mode.
    private var ringsInside: Bool { isPill && pillMetrics.ringsInside }

    /// Returns Capsule or Circle based on isPill.
    /// WHY AnyShape: @ViewBuilder wraps conditionals in _ConditionalContent which
    /// doesn't conform to Shape. AnyShape (available since iOS 16) erases the
    /// concrete type so both branches return the same Shape-conforming type.
    private func mainShape() -> AnyShape {
        if isPill {
            return AnyShape(Capsule())
        } else {
            return AnyShape(Circle())
        }
    }

    /// Whether the button is tappable in the current status.
    /// Only idle, ready, and failed allow new dictation starts.
    private var isTappable: Bool {
        status == .idle || status == .ready || status == .failed
    }

    public var body: some View {
        Button {
            // Belt-and-suspenders guard: .disabled should prevent this,
            // but log if somehow reached during a non-tappable state.
            guard isTappable else {
                PersistentLog.log(.rapidTapRejected)
                return
            }
            onTap()
        } label: {
            ZStack {
                // Background ring effects. An inside ring (#1181) is drawn over the fill
                // instead, below: behind it, the fill would hide it.
                if !ringsInside {
                    ringEffect
                }

                // Main button shape (circle or pill)
                mainShape()
                    .fill(buttonFillColor)
                    .frame(width: buttonWidth, height: buttonHeight)

                // Shimmer overlay for the two post-recording stages
                if status == .transcribing || status == .processing {
                    shimmerOverlay
                }

                // Success flash overlay
                if showSuccessFlash {
                    mainShape()
                        .fill(Color.dictusSuccess.opacity(0.6))
                        .frame(width: buttonWidth, height: buttonHeight)
                }

                if ringsInside {
                    ringEffect
                }

                // Mic icon, or the armed mode's face on the Home mic
                if let restingFace {
                    VStack(spacing: 1) {
                        Image(systemName: restingFace.symbol)
                            .font(.system(size: 22, weight: .medium))
                        if let caption = restingFace.caption {
                            Text(verbatim: caption)
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .lineLimit(1)
                        }
                    }
                    .foregroundColor(glyphColor)
                } else {
                    Image(systemName: "mic.fill")
                        .font(.system(size: isPill ? pillMetrics.glyphSize : 16, weight: .medium))
                        .foregroundColor(glyphColor)
                        .scaleEffect(status == .recording ? pulseScale * 0.9 + 0.1 : 1.0)
                }

                // Armed Smart Mode, last so nothing draws over it
                armedBadge
            }
        }
        .buttonStyle(GlassPressStyle(pressedScale: showsPressFeedback ? 0.88 : 1,
                                     pressedOpacity: showsPressFeedback ? 0.85 : 1))
        .disabled(!isTappable)
        .modifier(SpokenText(label: spokenLabel, value: spokenValue))
        .onChange(of: status) { newStatus in
            handleStatusChange(from: previousStatus, to: newStatus)
            previousStatus = newStatus
        }
        .onChange(of: reduceMotion) { _ in
            guard isTappable else { return }
            startIdleAnimation()
        }
        .onAppear {
            startIdleAnimation()
        }
    }

    // MARK: - VoiceOver

    /// Applies `spokenLabel` and `spokenValue` only when given, so a caller passing
    /// neither gets exactly the button it had before #397.
    ///
    /// The branch cannot flip the button's identity mid-life: a call site passes a label
    /// or it does not, and the value takes the same branch as the label.
    private struct SpokenText: ViewModifier {
        let label: String?
        let value: String?

        func body(content: Content) -> some View {
            if let label {
                content
                    .accessibilityLabel(Text(verbatim: label))
                    .accessibilityValue(Text(verbatim: value ?? ""))
            } else {
                content
            }
        }
    }

    // MARK: - Armed Smart Mode Badge

    /// The mode's glyph on a white disc, straddling the button's lower-right edge.
    ///
    /// White and not a tint of the button: the disc has to survive every fill the
    /// status can put behind it — accent blue at rest, red while recording, a washed
    /// highlight while transcribing — and white is the only value that reads on all
    /// three without becoming a fourth colour in the product.
    ///
    /// It straddles the edge rather than sitting inside it so the silhouette itself
    /// changes. That is the whole point of the badge: the signal has to survive being
    /// seen out of the corner of the eye, at which distance a glyph *inside* a 56×36
    /// pill is just texture.
    @ViewBuilder
    private var armedBadge: some View {
        if let badge {
            badgeContent(badge)
                .foregroundColor(badgeGlyphColor)
                .frame(width: badgeDiameter, height: badgeDiameter)
                .background(Circle().fill(.white))
                .shadow(color: .black.opacity(0.18), radius: 1.5, y: 0.5)
                .offset(x: badgeOffset.width, y: badgeOffset.height)
        }
    }

    /// The badge glyph on its white disc. Blue draws the accent, as it always has. A Pro
    /// colour draws its light-mode text tone in both appearances (#1235): in dark mode the
    /// accent is the pastel, too pale on white, while the text tone reads at 4.5:1 or more
    /// on #FFFFFF.
    private var badgeGlyphColor: Color {
        let choice = AccentTheme.shared.choice
        guard choice.palette != .blue else { return .dictusAccent }
        return Color(hex: choice.swatch(.light).accent)
    }

    /// Text rides smaller than a glyph, and rounded.
    ///
    /// A two-letter code set at the symbol's size overflows the disc — SF Symbols are
    /// drawn to fit their point size, two characters are not. Rounded because the disc
    /// is one, and `.monospaced`-style digits are not wanted: these are letters.
    @ViewBuilder
    private func badgeContent(_ badge: SmartModeBadge) -> some View {
        switch badge {
        case .symbol(let name):
            Image(systemName: name)
                .font(.system(size: badgeDiameter * 0.52, weight: .semibold))
        case .text(let value):
            Text(value)
                .font(.system(size: badgeDiameter * 0.44, weight: .bold, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }

    private var badgeDiameter: CGFloat { isPill ? 18 : 24 }

    /// Placed against the corner of the *button*, not of the ring: the ring is a glow
    /// and has no edge the eye reads as the button's own.
    private var badgeOffset: CGSize {
        isPill ? pillMetrics.badgeOffset : CGSize(width: 25, height: 25)
    }

    // MARK: - Ring Effects

    @ViewBuilder
    private var ringEffect: some View {
        if ringsInside {
            insideRingEffect
        } else {
            outsideRingEffect
        }
    }

    @ViewBuilder
    private var outsideRingEffect: some View {
        switch status {
        case .idle, .ready, .failed:
            // Glass ring with soft glow pulsing 0.3-0.6 opacity over 2s. The colour's fill, not
            // its text tone: a glow is not text, and stays the colour in light mode (#1248).
            DictusHalo(isPill: isPill, color: .dictusAccentSurface, opacity: glowOpacity, lineWidth: 2)

        case .recording:
            // Red pulse ring scaling 1.0-1.3 over 0.8s
            DictusHalo(isPill: isPill, color: .dictusRecording, opacity: 0.5, lineWidth: 3)
                .scaleEffect(pulseScale)

        case .transcribing, .processing, .requested:
            // Static glass ring during transcription and the LLM stage
            DictusHalo(isPill: isPill, color: .dictusAccentSurface, opacity: 0.4, lineWidth: 2)
        }
    }

    /// The iPad pill's halo (#1181): the same three states as a ring just inside the pill's
    /// edge, so nothing overhangs the 72 × 46 pill in the 52 pt bar.
    ///
    /// - White, not the status colour: the ring now lies on the pill's own fill, which already
    ///   carries the status (accent at rest, red recording), and an accent ring on an accent
    ///   fill would not show.
    /// - The recording pulse breathes the ring's opacity (0.5 to 0.95) instead of scaling it:
    ///   scaled 1.3 times it would leave the pill, which is what this placement removes.
    @ViewBuilder
    private var insideRingEffect: some View {
        let size = CGSize(width: buttonWidth, height: buttonHeight)
        switch status {
        case .idle, .ready, .failed:
            DictusHalo(isPill: true, color: .white, opacity: glowOpacity, lineWidth: 2, insideOf: size)
        case .recording:
            DictusHalo(isPill: true, color: .white, opacity: 0.5 + Double(pulseScale - 1) * 1.5,
                       lineWidth: 3, insideOf: size)
        case .transcribing, .processing, .requested:
            DictusHalo(isPill: true, color: .white, opacity: 0.4, lineWidth: 2, insideOf: size)
        }
    }

    // MARK: - Shimmer Overlay

    /// Left-to-right shimmer sweep for transcribing state.
    ///
    /// WHY a gradient mask approach:
    /// A moving gradient overlay creates the "shimmer" effect without custom drawing.
    /// The offset animation moves the bright spot across the button surface.
    private var shimmerOverlay: some View {
        mainShape()
            .fill(
                LinearGradient(
                    colors: [
                        Color.white.opacity(0),
                        Color.white.opacity(0.3),
                        Color.white.opacity(0)
                    ],
                    startPoint: UnitPoint(x: shimmerOffset - 0.3, y: 0.5),
                    endPoint: UnitPoint(x: shimmerOffset + 0.3, y: 0.5)
                )
            )
            .frame(width: buttonWidth, height: buttonHeight)
    }

    // MARK: - Helpers

    private var buttonFillColor: Color {
        switch status {
        case .recording:
            return .dictusRecording
        case .transcribing, .processing:
            return .dictusAccentHighlight.opacity(0.5)
        default:
            return restingFace?.fill ?? .dictusAccentSurface
        }
    }

    /// The glyph: white on red and on the post-recording stages, as always; at rest the ink
    /// of the accent's fill (#1235), white on blue and navy on a pastel.
    private var glyphColor: Color {
        switch status {
        case .recording, .transcribing, .processing:
            return .white
        default:
            return .dictusOnAccent
        }
    }

    // MARK: - Animation Control

    /// WHY there is no log line here any more (#255): this view is instantiated
    /// once per live keyboard root view, and iOS keeps ~9 of those alive at a time,
    /// so `statusChanged source=micButton` reported a single transition ~9 times —
    /// 44 lines for 5 dictations in the measured session. The transition itself is
    /// already logged exactly once by whoever owns the status: `KeyboardState`
    /// (`source=keyboardState`) in the extension, `DictationCoordinator`
    /// (`source=coordinator`) in the app. Nothing is lost.
    ///
    /// The animation reset below is deliberately NOT gated: it must keep running on
    /// every instance, including the app's own visible recording UI.
    private func handleStatusChange(from oldStatus: DictationStatus, to newStatus: DictationStatus) {
        // Reset ALL animation state to concrete values WITHOUT animation first.
        // WHY: This cancels any existing repeating animations that could stack
        // with the new ones, causing jitter or incorrect visual state.
        pulseScale = 1.0
        glowOpacity = 0.3
        shimmerOffset = -1.0

        // Success flash when transitioning from transcribing to ready.
        // WHY withAnimation instead of asyncAfter: SwiftUI animates the transition
        // from true to false over 0.3s, eliminating the timer race condition.
        if (oldStatus == .transcribing || oldStatus == .processing) && newStatus == .ready {
            showSuccessFlash = true
            withAnimation(.easeOut(duration: 0.3)) {
                showSuccessFlash = false
            }
        }

        switch newStatus {
        case .idle, .ready, .failed:
            startIdleAnimation()
        case .recording:
            startRecordingAnimation()
        case .transcribing, .processing:
            startTranscribingAnimation()
        case .requested:
            // Static state -- no animations. Button is disabled via isTappable.
            // Visual: standard accent color, no pulse, no glow animation.
            break
        }
    }

    private func startIdleAnimation() {
        pulseScale = 1.0

        guard animatesIdleGlow, !reduceMotion else {
            // 0.45 is the midpoint of the 0.3-0.6 range the animation sweeps, so the
            // static ring reads as the average of what was breathing there rather than
            // as either extreme -- neither a glow that looks extinguished nor one stuck
            // at its peak. Assigned outside `withAnimation` on purpose: the whole point
            // is that Core Animation is left with nothing live to composite (#510). The
            // transaction also stops a glow already breathing when Reduce Motion turns on.
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still) { glowOpacity = 0.45 }
            return
        }

        withAnimation(.easeInOut(duration: 2).repeatForever(autoreverses: true)) {
            glowOpacity = 0.6
        }
    }

    private func startRecordingAnimation() {
        glowOpacity = 0.5
        withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) {
            pulseScale = 1.3
        }
    }

    private func startTranscribingAnimation() {
        pulseScale = 1.0
        glowOpacity = 0.4
        shimmerOffset = -1.0
        withAnimation(.linear(duration: 1.5).repeatForever(autoreverses: false)) {
            shimmerOffset = 2.0
        }
    }
}

/// The glass ring drawn around the mic pill, as its own view so another control can
/// wear exactly the same aura (#639: the ☰ wears it while a voice note waits).
///
/// A capsule (or circle) of glass 10 pt wider and taller than the button it sits
/// behind — 66 × 46 around the 56 × 36 pill — with a coloured stroke on its edge.
/// It is a *background*: the caller draws its button on top, centred, and the ring
/// shows as a 5 pt rim around it.
///
/// With `insideOf` (#1181, the iPad bar), it is instead a bare stroke just inside the edge of
/// a control of that size, with no glass: an *overlay*, drawn over the control.
public struct DictusHalo: View {
    public let isPill: Bool
    public let color: Color
    public let opacity: Double
    public let lineWidth: CGFloat
    /// The control the ring lies inside, or nil for the glass ring outside it.
    public let insideSize: CGSize?

    /// The ring's size for each shape: 66 × 46 for the pill, 92 for the circle.
    public static func size(isPill: Bool) -> CGSize {
        isPill ? CGSize(width: 66, height: 46) : CGSize(width: 92, height: 92)
    }

    public init(isPill: Bool, color: Color, opacity: Double, lineWidth: CGFloat,
                insideOf insideSize: CGSize? = nil) {
        self.isPill = isPill
        self.color = color
        self.opacity = opacity
        self.lineWidth = lineWidth
        self.insideSize = insideSize
    }

    public var body: some View {
        if let insideSize {
            // `strokeBorder` keeps the whole line inside the shape's frame.
            Group {
                if isPill {
                    Capsule().strokeBorder(color.opacity(opacity), lineWidth: lineWidth)
                } else {
                    Circle().strokeBorder(color.opacity(opacity), lineWidth: lineWidth)
                }
            }
            .frame(width: insideSize.width, height: insideSize.height)
        } else {
            outsideRing
        }
    }

    private var outsideRing: some View {
        let size = Self.size(isPill: isPill)
        let shape = isPill ? AnyShape(Capsule()) : AnyShape(Circle())
        let base = shape
            .fill(Color.clear)
            .frame(width: size.width, height: size.height)
        // The pill lives in the keyboard's 52 pt toolbar, which would cut its glass's shadow into
        // a rectangle (#1336). The circle is the app's Home mic: it has room and keeps its shadow.
        return Group {
            if isPill {
                base.dictusFlatGlass(in: shape)
            } else {
                base.dictusGlass(in: shape)
            }
        }
            .overlay(
                shape
                    .stroke(color.opacity(opacity), lineWidth: lineWidth)
                    .frame(width: size.width, height: size.height)
            )
    }
}

#Preview("Circle") {
    VStack(spacing: 40) {
        AnimatedMicButton(status: .idle) {}
        AnimatedMicButton(status: .recording) {}
        AnimatedMicButton(status: .transcribing) {}
    }
    .padding()
    .background(Color(hex: 0x0A1628))
}

#Preview("Pill") {
    VStack(spacing: 40) {
        AnimatedMicButton(status: .idle, isPill: true) {}
        AnimatedMicButton(status: .idle, isPill: true, badge: .symbol("list.bullet")) {}
        AnimatedMicButton(status: .idle, isPill: true, badge: .text("EN")) {}
        AnimatedMicButton(status: .recording, isPill: true, badge: .text("ES")) {}
        AnimatedMicButton(status: .transcribing, isPill: true) {}
    }
    .padding()
    .background(Color(hex: 0x0A1628))
}
#endif
