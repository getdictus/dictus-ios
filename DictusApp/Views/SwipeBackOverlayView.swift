// DictusApp/Views/SwipeBackOverlayView.swift
// Full-screen overlay teaching the swipe-back gesture during cold start dictation.
import SwiftUI
import DictusCore

/// Full-screen overlay shown when the app is opened from the keyboard during cold start.
///
/// WHY Wispr Flow-style redesign (Phase 26):
/// A real user tester did not know the iOS swipe-back gesture existed. The overlay must
/// TEACH the gesture visually with a drawing of the device, the live waveform, and a hand
/// showing the swipe direction — not just mention it in words.
///
/// WHY the device is derived from the window (#1185): the same screen runs on an iPhone, an
/// iPad and an iPhone Duo, open or closed. The drawing takes the window's real shape
/// (`DeviceOutline`, from what `WindowShapeReader` measures) as a 1.5 pt outline, and shows
/// the real recording stage inside it at the window's true size, scaled down. Nothing reads
/// the idiom or the model. Colours are tokens, so the page follows the phone's light or
/// dark mode.
///
/// WHY one parameter: recording happens in DictationCoordinator, and this view is purely
/// visual. The one thing it is told is whether the audio session is still being recovered
/// (#853), passed in by MainTabView; the stage inside the drawing reads the coordinator.
struct SwipeBackOverlayView: View {
    /// The cold start's audio session is recovering from an audio server reset, and the
    /// return to the host app is held for it (#853). That can take up to about eight seconds
    /// (#899), so the title says the microphone is being prepared rather than that dictation
    /// runs, and the swipe-back lesson gives way to "stay here" (#951): a user who swipes
    /// back during the wait loses the dictation, since iOS refuses the engine from the
    /// background.
    var isPreparingMicrophone = false

    @EnvironmentObject private var coordinator: DictationCoordinator
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    /// What the window reports; nil until the reader's first layout, when SwiftUI's own
    /// measure stands in.
    @State private var measuredWindow: WindowShape?
    @State private var swipeProgress: CGFloat = 0
    @State private var swipeTimer: Timer?

    var body: some View {
        // Read here, above `.ignoresSafeArea()`: a proxy inside it reports no insets, and
        // the first frame was then a square with no Dynamic Island (#1380).
        GeometryReader { safeProxy in
            page(safeArea: safeProxy.safeAreaInsets)
        }
    }

    private func page(safeArea: EdgeInsets) -> some View {
        GeometryReader { proxy in
            let window = measuredWindow ?? Self.estimatedWindow(size: proxy.size, safeArea: safeArea)
            let outline = DeviceOutline(window: window)

            VStack(spacing: 0) {
                Text(isPreparingMicrophone ? preparingMicrophoneTitle : dictationInProgressTitle)
                    .font(.title2.weight(.semibold))
                    .foregroundColor(.dictusSwipeBackForeground)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 60)

                VStack(spacing: 0) {
                    // Last to be sized: the text keeps every line it needs and the device
                    // shrinks into what is left on a short window (the closed Duo).
                    deviceSlot(outline: outline, window: window)
                        .layoutPriority(-1)

                    // Empathetic explanation — short key to avoid Xcode xcstrings duplicate bug
                    Text("swipeback_empathy_text")
                        .font(.subheadline)
                        .foregroundColor(.dictusSwipeBackForeground.opacity(0.7))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 16)
                }
                .padding(.vertical, 16)
                .frame(maxHeight: .infinity)

                // Bottom instruction
                Text(isPreparingMicrophone ? stayHereInstruction : swipeBackInstruction)
                    .font(.callout.weight(.medium))
                    .foregroundColor(.dictusAccent)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 40)
            }
            // The page is a decorative column with nothing to tap, so it is centred on the
            // screen's axis, with the same margin on both sides; on the Duo that margin
            // keeps the text 16 pt off the system column.
            .padding(.horizontal, SwipeBackPageLayout.sideMargin(safeArea: window.safeArea))
            .padding(.top, window.safeArea.top)
            .padding(.bottom, window.safeArea.bottom)
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .ignoresSafeArea()
        .background {
            LinearGradient(
                colors: [.dictusSwipeBackGradientStart, .dictusSwipeBackGradientEnd],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
        }
        .background {
            WindowShapeReader { measuredWindow = $0 }
                .ignoresSafeArea()
        }
        .onAppear(perform: startSwipeLoop)
        .onDisappear {
            swipeTimer?.invalidate()
            swipeTimer = nil
        }
    }

    private var dictationInProgressTitle: String {
        String(localized: "Dictation in progress")
    }

    private var preparingMicrophoneTitle: String {
        String(localized: "Preparing the microphone…",
               comment: "Swipe-back overlay title while a cold start waits for iOS to bring the audio system back, which can take about three seconds; replaces 'Dictation in progress' until recording starts (issue #853).")
    }

    private var swipeBackInstruction: String {
        String(localized: "Swipe right at the bottom of your screen\nto return to your app")
    }

    private var stayHereInstruction: String {
        String(localized: "Stay here a few seconds\nwhile dictation starts.",
               comment: "Swipe-back overlay instruction while the microphone is being prepared; replaces the swipe-back instruction, because leaving during the wait makes the dictation fail (issue #951).")
    }

    // MARK: - Device

    /// Regular in both size classes: iPad windows and the Duo's inner display, not a Pro
    /// Max in landscape (iPad design study, choice 10).
    private var isWide: Bool {
        horizontalSizeClass == .regular && verticalSizeClass == .regular
    }

    /// The largest the device may be drawn, at the outline.
    private func drawnSize(outline: DeviceOutline, window: WindowShape) -> CGSize {
        let box = SwipeBackPageLayout.deviceBox(windowHeight: window.size.height, isWide: isWide)
        let scale = outline.scale(fitting: box)
        let bezel = outline.bezel(at: scale)
        return CGSize(
            width: window.size.width * scale + 2 * bezel,
            height: window.size.height * scale + 2 * bezel
        )
    }

    /// Height of the row under the device that holds the hand.
    private static let handRowHeight: CGFloat = 50

    /// The device at its largest, shrinking only if the page has less room (a short window
    /// with the explanation on several lines), and the hand under it, in step with the dot.
    private func deviceSlot(outline: DeviceOutline, window: WindowShape) -> some View {
        let largest = drawnSize(outline: outline, window: window)
        return GeometryReader { slot in
            let box = CGSize(width: slot.size.width, height: max(0, slot.size.height - Self.handRowHeight))
            let scale = outline.scale(fitting: box)
            VStack(spacing: 0) {
                DeviceOutlineDrawing(
                    outline: outline,
                    window: window,
                    scale: scale,
                    swipeProgress: swipeProgress,
                    showsSwipeGuide: !isPreparingMicrophone,
                    status: coordinator.status,
                    energyLevels: coordinator.bufferEnergy,
                    elapsedSeconds: coordinator.bufferSeconds
                )

                // Swipe hand gesture below the device, in step with the dot on it.
                SwipeHandView(progress: swipeProgress, travel: handTravel(outline: outline, window: window, scale: scale))
                    .frame(height: Self.handRowHeight - 2)
                    .padding(.top, 2)
                    .opacity(isPreparingMicrophone ? 0 : 1)
            }
            .frame(width: slot.size.width, height: slot.size.height)
        }
        .frame(maxWidth: largest.width, maxHeight: largest.height + Self.handRowHeight)
    }

    /// How far the hand travels from the device's centre, matching the dot on the home
    /// indicator.
    private func handTravel(outline: DeviceOutline, window: WindowShape, scale: CGFloat) -> ClosedRange<CGFloat> {
        let centre = window.size.width / 2
        return ((outline.swipeTrackStart.x - centre) * scale)...((outline.swipeTrackEnd.x - centre) * scale)
    }

    /// SwiftUI's own measure of the window, for the frames before the reader reports. They
    /// can stay on screen while a slow start, such as a Bluetooth one, holds the main thread.
    private static func estimatedWindow(size: CGSize, safeArea insets: EdgeInsets) -> WindowShape {
        WindowShape(
            size: size,
            safeArea: .init(top: insets.top, left: insets.leading, bottom: insets.bottom, right: insets.trailing)
        )
    }

    // MARK: - Swipe loop

    /// Repeating hand swipe animation with pause between cycles.
    ///
    /// WHY Timer-based instead of .repeatForever:
    /// .repeatForever(autoreverses: false) causes an instant jump-back that looks jarring.
    /// A Timer lets us: animate forward (1.2s) → pause (0.8s) → reset → repeat.
    private func startSwipeLoop() {
        animateSwipeForward()
        swipeTimer?.invalidate()
        swipeTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { _ in
            DispatchQueue.main.async {
                animateSwipeForward()
            }
        }
    }

    /// WHY timingCurve(0.4, 0, 0.2, 1):
    /// Material Design "emphasized" easing — slow start, acceleration through the middle,
    /// gentle deceleration at the end. Feels like a natural human swipe gesture rather
    /// than mechanical linear motion.
    private func animateSwipeForward() {
        swipeProgress = 0
        withAnimation(.timingCurve(0.4, 0, 0.2, 1, duration: 1.2)) {
            swipeProgress = 1
        }
    }
}

// MARK: - Device outline drawing

/// The device: the real recording stage laid out at the window's true size and scaled
/// down, the window's hardware (camera, column, home indicator) drawn on it, a 1.5 pt
/// outline one bezel out, and the swipe guide on the home indicator.
private struct DeviceOutlineDrawing: View {
    let outline: DeviceOutline
    let window: WindowShape
    let scale: CGFloat
    let swipeProgress: CGFloat
    let showsSwipeGuide: Bool
    let status: DictationStatus
    let energyLevels: [Float]
    let elapsedSeconds: Double

    private var bezel: CGFloat { outline.bezel(at: scale) }

    var body: some View {
        let screen = CGSize(width: window.size.width * scale, height: window.size.height * scale)
        ZStack {
            miniatureScreen
                .scaleEffect(scale)
                .frame(width: screen.width, height: screen.height)

            DeviceCornerShape(radii: outline.outlineRadii(at: scale))
                .stroke(Color.dictusSwipeBackForeground.opacity(0.3), lineWidth: 1.5)
                .frame(width: screen.width + 2 * bezel, height: screen.height + 2 * bezel)

            if case .bezel(let edge) = outline.camera {
                bezelCamera(edge: edge, screen: screen)
            }

            swipeGuide
                .position(swipeGuidePosition(screen: screen))
                .frame(width: screen.width, height: screen.height)
                .opacity(showsSwipeGuide ? 1 : 0)
        }
        .frame(width: screen.width + 2 * bezel, height: screen.height + 2 * bezel)
        // A picture of hardware: physical left and right, whatever the language.
        .environment(\.layoutDirection, .leftToRight)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// The window at its true size: the recording stage where RecordingView puts it, and
    /// the hardware on top. Scaled by the caller.
    private var miniatureScreen: some View {
        ZStack(alignment: .topLeading) {
            Color.dictusBackground

            VStack(spacing: 0) {
                Spacer(minLength: 0)
                RecordingStage(
                    status: status,
                    energyLevels: energyLevels,
                    elapsedSeconds: elapsedSeconds
                )
                Spacer()
                    .frame(height: RecordingStage.defaultBottomSpacing)
            }
            .padding(.top, window.safeArea.top)
            .padding(.leading, window.safeArea.left)
            .padding(.bottom, window.safeArea.bottom)
            .padding(.trailing, window.safeArea.right)
            .frame(width: window.size.width, height: window.size.height)

            hardware
        }
        .frame(width: window.size.width, height: window.size.height)
        .clipShape(DeviceCornerShape(radii: outline.cornerRadii))
    }

    /// Camera, Duo column and home indicator, in window points.
    @ViewBuilder
    private var hardware: some View {
        switch outline.camera {
        case .island(let rect):
            Capsule()
                .fill(Color.dictusSwipeBackCamera)
                .frame(width: rect.width, height: rect.height)
                .position(x: rect.midX, y: rect.midY)
        case .hole(let rect):
            Circle()
                .fill(Color.dictusSwipeBackCamera)
                .frame(width: rect.width, height: rect.height)
                .position(x: rect.midX, y: rect.midY)
        case .bezel, .none:
            EmptyView()
        }

        if let column = outline.column {
            ColumnStatusItems()
                .frame(width: column.frame.width)
                .position(x: column.frame.midX, y: column.contentTop + ColumnStatusItems.height / 2)
        }

        if let indicator = outline.homeIndicator {
            Capsule()
                .fill(Color.dictusSwipeBackForeground.opacity(0.4))
                .frame(width: indicator.width, height: indicator.height)
                .position(x: indicator.midX, y: indicator.midY)
        }
    }

    /// A dot in the bezel, centred on its edge.
    private func bezelCamera(edge: DeviceOutline.BezelEdge, screen: CGSize) -> some View {
        let total = CGSize(width: screen.width + 2 * bezel, height: screen.height + 2 * bezel)
        let point = edge == .top
            ? CGPoint(x: total.width / 2, y: bezel / 2)
            : CGPoint(x: bezel / 2, y: total.height / 2)
        return Circle()
            .fill(Color.dictusSwipeBackCamera)
            .frame(width: bezel * 0.6, height: bezel * 0.6)
            .position(point)
            .frame(width: total.width, height: total.height)
    }

    // MARK: Swipe guide

    /// Glowing dot with a chevron trail, sliding along the home indicator to show WHERE
    /// to swipe.
    private var swipeGuide: some View {
        ZStack {
            ForEach(0..<3, id: \.self) { i in
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundColor(
                        Color.dictusAccent.opacity((0.5 - Double(i) * 0.15) * Double(swipeProgress))
                    )
                    .offset(x: -CGFloat(10 + i * 10))
            }

            Circle()
                .fill(Color.dictusAccent)
                .frame(width: 14, height: 14)
                .shadow(color: Color.dictusAccent.opacity(0.7), radius: 10)
                .shadow(color: Color.dictusAccent.opacity(0.4), radius: 20)
        }
    }

    /// The dot's centre on the drawn screen, `swipeProgress` of the way along the track.
    private func swipeGuidePosition(screen: CGSize) -> CGPoint {
        let start = outline.swipeTrackStart
        let end = outline.swipeTrackEnd
        return CGPoint(
            x: (start.x + (end.x - start.x) * swipeProgress) * scale,
            y: start.y * scale
        )
    }
}

// MARK: - Column status items

/// The time and status glyphs a system column shows under the camera (iPhone Duo).
private struct ColumnStatusItems: View {
    static let height: CGFloat = 70

    var body: some View {
        TimelineView(.everyMinute) { context in
            VStack(spacing: 8) {
                Text(context.date, format: .dateTime.hour().minute())
                    .font(.system(size: 15, weight: .semibold))
                Image(systemName: "wifi")
                    .font(.system(size: 13, weight: .semibold))
                Image(systemName: "battery.100percent")
                    .font(.system(size: 13, weight: .regular))
            }
            .foregroundColor(.dictusSwipeBackForeground)
            .frame(height: Self.height, alignment: .top)
        }
    }
}

// MARK: - Corner shape

/// A rectangle with its own radius at each corner, continuous like the glass.
private struct DeviceCornerShape: Shape {
    let radii: WindowShape.Corners

    func path(in rect: CGRect) -> Path {
        UnevenRoundedRectangle(
            cornerRadii: RectangleCornerRadii(
                topLeading: radii.topLeft,
                bottomLeading: radii.bottomLeft,
                bottomTrailing: radii.bottomRight,
                topTrailing: radii.topRight
            ),
            style: .continuous
        )
        .path(in: rect)
    }
}

// MARK: - Swipe Hand View

/// Animated hand icon sliding right to teach the swipe-back gesture.
///
/// WHY hand.point.up instead of a circle:
/// User testing showed that a blue circle didn't communicate "swipe gesture" clearly.
/// A pointing finger is universally understood as "touch here and drag".
private struct SwipeHandView: View {
    var progress: CGFloat
    /// Horizontal offsets from the device's centre at the start and end of the swipe.
    var travel: ClosedRange<CGFloat>

    var body: some View {
        Image(systemName: "hand.point.up")
            .font(.system(size: 28, weight: .light))
            .foregroundColor(.dictusSwipeBackForeground.opacity(0.85))
            .offset(x: travel.lowerBound + progress * (travel.upperBound - travel.lowerBound))
            .opacity(1.0 - progress * 0.3)
            .environment(\.layoutDirection, .leftToRight)
    }
}

// MARK: - Previews

#Preview {
    SwipeBackOverlayView()
        .environmentObject(DictationCoordinator.shared)
}

#Preview("Preparing the microphone") {
    SwipeBackOverlayView(isPreparingMicrophone: true)
        .environmentObject(DictationCoordinator.shared)
}

#Preview("Light") {
    SwipeBackOverlayView()
        .environmentObject(DictationCoordinator.shared)
        .preferredColorScheme(.light)
}
