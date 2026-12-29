import SwiftUI
import QuartzCore
import DictusCore

@MainActor
final class KeyboardWaveformDriver: ObservableObject {
    static let shared = KeyboardWaveformDriver()
    private let instanceID = String(UUID().uuidString.prefix(8))

    @Published private(set) var displayLevels: [Float] = Array(repeating: 0, count: RecordingOverlayLayout.waveformLevelCount)
    @Published private(set) var animation: WaveformAnimation = .still
    @Published private(set) var processingPhase: Double = 0
    @Published private(set) var renderTick: Int = 0

    private let barCount = RecordingOverlayLayout.waveformLevelCount
    private let smoothingFactor: Float = 0.3
    private let decayFactor: Float = 0.85

    private var status: DictationStatus = .idle
    private var energyLevels: [Float] = []
    private var isVisible = false
    private var activePresenterID: String?
    private var displayLink: CADisplayLink?
    private var lastTickTime: CFTimeInterval?
    /// Worst interval between two display-link callbacks since the last heartbeat, which
    /// is where it is reported (#314). A stutter well under the 500 ms `waveformStall`
    /// threshold is already enough to be felt, and this is how it becomes visible in a
    /// log without a per-frame line.
    private var maxGapSinceHeartbeat: CFTimeInterval = 0
    private var lastHeartbeatTime: Date = .distantPast
    /// How many `KeyboardWaveformView`s are on screen to draw what the link computes
    /// (#416). The SwiftUI counterpart of `willMove(toWindow:)`, which #415 used for
    /// the backspace repeat timer: `sync` says whether the overlay *should* show, this
    /// says whether a waveform is actually drawn, and the link runs only when both hold.
    private var attachedViewCount = 0

    private init() {
        logProbe("init")
    }

    // No `deinit` (#416). There used to be one invalidating the link, and it was never
    // a guard: this is `static let shared`, so it lives as long as the process, and
    // while a link was live the run loop retained it through `target: self` on top of
    // that. Teardown is `viewDidDetach()` and `sync(isVisible: false)`, which both run.

    func sync(
        presenterID: String,
        status: DictationStatus,
        energyLevels: [Float],
        isVisible: Bool
    ) {
        let ownsPresentation = activePresenterID == presenterID
        if !isVisible && !ownsPresentation && activePresenterID != nil {
            return
        }

        if isVisible {
            activePresenterID = presenterID
        } else if ownsPresentation {
            activePresenterID = nil
        }

        let previousStatus = self.status
        self.status = status
        self.energyLevels = energyLevels
        self.isVisible = isVisible
        animation = resolvedAnimation(for: status)

        // One phase drives both the transcription sine and the travelling peak, so
        // it restarts on every status change rather than only on the way out of an
        // animated state: `.transcribing -> .processing` (#267) hands the phase from
        // one curve to the other, and inheriting the sine's phase would drop the peak
        // at an arbitrary point of its travel. `ProcessingWaveform.centredPhase` is
        // zero, which starts the peak at the centre of the row and lets it sweep
        // out from there.
        if status != previousStatus {
            processingPhase = ProcessingWaveform.centredPhase
        }

        if status == .requested || status == .idle || status == .ready {
            displayLevels = Array(repeating: 0, count: barCount)
        }

        if !isVisible {
            lastTickTime = nil
            maxGapSinceHeartbeat = 0
            lastHeartbeatTime = .distantPast
        }

        updateDisplayLinkState()
    }

    /// Which animation `status` calls for.
    private func resolvedAnimation(for status: DictationStatus) -> WaveformAnimation {
        switch status {
        case .recording:
            return .micLevels
        case .transcribing:
            return .sweep
        case .processing:
            return .travellingPeak
        case .idle, .requested, .ready, .failed:
            return .still
        }
    }

    /// Whether the current animation has to be redrawn every frame.
    ///
    /// **There is deliberately no reduced-motion branch here.** An earlier round of
    /// #267 froze the travelling peak at the centre of the row when Reduce Motion
    /// was on. The maintainer tested it on device and removed it: the peak moves
    /// identically whether or not the setting is on.
    ///
    /// That is a decision, not an oversight, and it was taken with the argument
    /// against it stated -- the setting exists for people for whom a localized
    /// object crossing the screen is costly, and dropping the fallback gives up
    /// acceptance criterion 7 of the issue. To be revisited only if a user reports
    /// it. Do not reinstate the freeze as a tidy-up.
    private var needsDisplayLink: Bool {
        switch animation {
        case .micLevels, .sweep, .travellingPeak:
            return true
        case .still:
            return false
        }
    }

    /// A waveform view joined the hierarchy. If the driver was already told to run,
    /// the link starts (again) here, so an overlay that comes back keeps animating.
    func viewDidAttach() {
        attachedViewCount += 1
        updateDisplayLinkState()
    }

    /// A waveform view left the hierarchy. With none left the link stops even if no
    /// `sync(isVisible: false)` ever arrives: a view torn down mid-animation used to
    /// leave a 60 Hz link ticking with nothing to draw (#416).
    func viewDidDetach() {
        attachedViewCount = max(attachedViewCount - 1, 0)
        updateDisplayLinkState()
    }

    private func updateDisplayLinkState() {
        let shouldRun = isVisible && needsDisplayLink && attachedViewCount > 0

        if shouldRun {
            startDisplayLinkIfNeeded()
        } else {
            stopDisplayLink()
        }
    }

    private func startDisplayLinkIfNeeded() {
        guard displayLink == nil else { return }

        let link = CADisplayLink(
            target: DisplayLinkProxy(driver: self),
            selector: #selector(DisplayLinkProxy.tick(_:))
        )
        link.add(to: .main, forMode: .common)
        displayLink = link

        // `isProcessing` keeps its pre-#267 meaning here -- "the bars are drawing
        // themselves rather than following the mic" -- so log lines from older
        // builds stay comparable. Which of the two self-driven animations it is
        // reads off `status=` on the probe line below.
        PersistentLog.log(.waveformAppeared(
            refreshID: renderTick,
            isProcessing: animation.isSelfDriven,
            energyCount: energyLevels.count,
            killedState: false
        ))
        logProbe("displayLinkStarted", details: "status=\(status.rawValue) energyCount=\(energyLevels.count) renderTick=\(renderTick) attachedViews=\(attachedViewCount)")
    }

    private func stopDisplayLink() {
        guard displayLink != nil else { return }

        displayLink?.invalidate()
        displayLink = nil
        lastTickTime = nil
        maxGapSinceHeartbeat = 0

        PersistentLog.log(.waveformDisappeared(
            refreshID: renderTick,
            renderTick: renderTick
        ))
        // `attachedViews=0` with `visible=true` is a stop that came from the view
        // leaving the hierarchy rather than from `sync` (#416).
        logProbe("displayLinkStopped", details: "status=\(status.rawValue) renderTick=\(renderTick) visible=\(isVisible) attachedViews=\(attachedViewCount)")
    }

    fileprivate func handleDisplayLink(_ link: CADisplayLink) {
        let timestamp = link.timestamp
        let previousTimestamp = lastTickTime
        lastTickTime = timestamp

        // The nominal frame duration stands in on the first callback only, which is the
        // one tick with no previous timestamp to measure from. Everywhere else it is
        // the wrong number: it never reports the frames that were missed (#314).
        let elapsed = previousTimestamp.map { timestamp - $0 } ?? link.duration

        if let previousTimestamp {
            let gap = timestamp - previousTimestamp
            maxGapSinceHeartbeat = max(maxGapSinceHeartbeat, gap)

            let gapMs = Int(gap * 1000)
            if gapMs > 500 {
                PersistentLog.log(.waveformStall(
                    gapMs: gapMs,
                    renderTick: renderTick,
                    energyCount: energyLevels.count
                ))
            }
        }

        switch animation {
        case .micLevels:
            tickRecording()
        case .sweep, .travellingPeak:
            processingPhase += ProcessingWaveform.phaseAdvance(for: animation, elapsedSeconds: elapsed)
        case .still:
            break
        }

        renderTick += 1
        logHeartbeatIfNeeded()
    }

    private func tickRecording() {
        let targets = targetLevels()
        var updated = displayLevels

        for index in 0..<barCount {
            let target = targets[index]
            let current = updated[index]

            if target > current {
                updated[index] = current + (target - current) * smoothingFactor
            } else {
                updated[index] = target + (current - target) * decayFactor
            }

            if updated[index] < 0.005 {
                updated[index] = 0
            }
        }

        displayLevels = updated
    }

    private func logHeartbeatIfNeeded() {
        let now = Date()
        guard now.timeIntervalSince(lastHeartbeatTime) >= 2.0 else { return }

        let targets = targetLevels()

        let sourceLevels: [Float]
        switch animation {
        case .sweep:
            sourceLevels = (0..<barCount).map { processingEnergy(at: $0, phase: processingPhase) }
        case .travellingPeak:
            sourceLevels = ProcessingWaveform.levels(phase: processingPhase)
        case .micLevels, .still:
            sourceLevels = displayLevels
        }

        let average = sourceLevels.isEmpty ? Float(0) : sourceLevels.reduce(0, +) / Float(sourceLevels.count)
        PersistentLog.log(.waveformHeartbeat(
            renderTick: renderTick,
            avgLevel: average,
            energyCount: energyLevels.count,
            maxGapMs: Int(maxGapSinceHeartbeat * 1000)
        ))
        maxGapSinceHeartbeat = 0
        if animation == .micLevels {
            logProbe(
                "waveformShape",
                details: "target{\(waveformStatsDetails(targets))} display{\(waveformStatsDetails(displayLevels))}"
            )
        }
        lastHeartbeatTime = now
    }

    private func targetLevels() -> [Float] {
        guard !energyLevels.isEmpty else {
            return Array(repeating: 0, count: barCount)
        }

        var result = [Float]()
        result.reserveCapacity(barCount)

        for index in 0..<barCount {
            let position = Float(index) / Float(max(barCount - 1, 1))
            let arrayIndex = position * Float(energyLevels.count - 1)
            let lower = Int(arrayIndex)
            let upper = min(lower + 1, energyLevels.count - 1)
            let fraction = arrayIndex - Float(lower)
            let value = energyLevels[lower] * (1 - fraction) + energyLevels[upper] * fraction
            let thresholded = value < 0.05 ? Float(0) : value
            result.append(min(max(thresholded, 0), 1))
        }

        return result
    }

    func processingEnergy(at index: Int, phase: Double) -> Float {
        let normalizedIndex = Double(index) / Double(max(barCount - 1, 1))
        let sineValue = sin(2 * .pi * (normalizedIndex + phase))
        return Float(0.2 + 0.25 * (sineValue + 1.0))
    }

    private func logProbe(_ action: String, details: String = "") {
        PersistentLog.log(.diagnosticProbe(
            component: "KeyboardWaveformDriver",
            instanceID: instanceID,
            action: action,
            details: details
        ))
    }

    private func waveformStatsDetails(_ values: [Float]) -> String {
        guard !values.isEmpty else { return "count=0" }
        let minValue = values.min() ?? 0
        let maxValue = values.max() ?? 0
        let spread = maxValue - minValue
        let first = values.first ?? 0
        let middle = values[values.count / 2]
        let last = values.last ?? 0
        return String(
            format: "count=%d min=%.3f max=%.3f spread=%.3f first=%.3f mid=%.3f last=%.3f",
            values.count,
            minValue,
            maxValue,
            spread,
            first,
            middle,
            last
        )
    }
}

/// The display link's target, holding the driver weakly (#416).
///
/// A `CADisplayLink` on a run loop is retained by it and retains its target, so
/// `target: self` let the run loop own the driver. `CADisplayLink` has no block form,
/// so this is its `[weak self]`: the same shape #415 gave the backspace repeat timer.
/// `@MainActor` like the driver, and the link is added to the main run loop, so the
/// callback is already on the main thread.
@MainActor
private final class DisplayLinkProxy: NSObject {
    private weak var driver: KeyboardWaveformDriver?

    init(driver: KeyboardWaveformDriver) {
        self.driver = driver
    }

    @objc
    func tick(_ link: CADisplayLink) {
        guard let driver else {
            link.invalidate()
            return
        }
        driver.handleDisplayLink(link)
    }
}

struct KeyboardWaveformView: View {
    let maxHeight: CGFloat
    @ObservedObject var driver: KeyboardWaveformDriver
    /// Bars drawn. More than the driver's levels on a docked iPad, which blends them
    /// (`RecordingOverlayLayout.level(ofBar:barCount:levels:)`).
    var barCount: Int = RecordingOverlayLayout.waveformLevelCount
    var barSpacing: CGFloat = RecordingOverlayLayout.waveformBarSpacing
    /// Width of each bar, or nil to share the available width equally.
    var barWidth: CGFloat?

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: barSpacing) {
            ForEach(0..<barCount, id: \.self) { index in
                let height = barHeight(at: index)

                Capsule()
                    .fill(resolvedBarColor(at: index))
                    .frame(width: barWidth, height: height)
            }
        }
        .frame(height: maxHeight)
        // The view, not only the overlay's owner, decides when there is something to
        // draw (#416): leaving the hierarchy stops the link on every teardown path.
        .onAppear { driver.viewDidAttach() }
        .onDisappear { driver.viewDidDetach() }
    }

    /// Height of one bar under whichever animation is running.
    ///
    /// The two self-driven animations share the 4 pt floor: it is what keeps the
    /// row reading as a waveform at rest rather than as a blank strip. The
    /// travelling peak needs it more than the sine does -- its baseline is 0.05,
    /// so most of its bars sit on that floor at any instant (#267).
    private func barHeight(at index: Int) -> CGFloat {
        let minHeight: CGFloat
        switch driver.animation {
        case .sweep, .travellingPeak: minHeight = 4
        case .micLevels, .still: minHeight = 2
        }
        let energy = RecordingOverlayLayout.level(ofBar: index, barCount: barCount, levels: level)

        return max(minHeight + CGFloat(energy) * (maxHeight - minHeight), minHeight)
    }

    /// One of the driver's levels under whichever animation is running.
    private func level(at index: Int) -> Float {
        switch driver.animation {
        case .sweep:
            return driver.processingEnergy(at: index, phase: driver.processingPhase)
        case .travellingPeak:
            return ProcessingWaveform.level(
                at: index,
                peakPosition: ProcessingWaveform.peakPosition(phase: driver.processingPhase)
            )
        case .micLevels, .still:
            return index < driver.displayLevels.count ? driver.displayLevels[index] : 0
        }
    }

    private func resolvedBarColor(at index: Int) -> Color {
        let center = Float(barCount - 1) / 2.0
        let distanceFromCenter = abs(Float(index) - center) / center

        if distanceFromCenter < 0.4 {
            // A bar is a fill, not text: the chosen colour, the same in light and dark (#1271).
            return .dictusAccentSurfaceGradientStart
        }

        let opacity = Double(1.0 - distanceFromCenter) * 0.9 + 0.15
        let barColor: Color = colorScheme == .dark ? .white : .gray
        return barColor.opacity(opacity)
    }
}
