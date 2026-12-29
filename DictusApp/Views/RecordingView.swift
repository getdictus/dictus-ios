// DictusApp/Views/RecordingView.swift
// Stable-layout recording screen: waveform + mic button always in place, text appears below.
import SwiftUI
import DictusCore

/// Determines the context in which RecordingView is shown.
///
/// WHY a mode enum instead of separate views:
/// The recording experience should feel identical whether the user reaches it
/// from onboarding or from HomeView's "New dictation" button.
/// The only difference is what happens when the user finishes:
/// - onboarding: calls onComplete to advance onboarding
/// - standalone: user taps mic again for new recording, or X to dismiss
enum RecordingMode {
    case onboarding
    case standalone
}

/// Stable-layout recording screen with always-visible waveform and fixed mic button.
///
/// WHY stable layout instead of state-driven visibility:
/// Elements appearing/disappearing causes jarring layout shifts. The waveform and mic
/// button stay in place across all states — only their visual appearance changes:
/// - Idle: flat waveform, blue mic
/// - Recording: animated waveform, red stop button
/// - Transcribing: sinusoidal waveform, disabled shimmer mic
/// - Result: flat waveform, blue mic (ready for new recording), text below
///
/// Transcription text appears BELOW the fixed elements, so nothing moves.
struct RecordingView: View {
    let mode: RecordingMode
    var onComplete: (() -> Void)?

    @EnvironmentObject var coordinator: DictationCoordinator

    /// Raises the model preparation screen when a tap arrives during a load (#484).
    /// A no-op outside `MainTabView`, which is the only view that owns that screen.
    @Environment(\.presentModelPreparation) private var presentModelPreparation

    @State private var transcriptionResult: String?
    @State private var showResult = false
    @State private var showError = false
    /// "Try again" did not start: another dictation is on its way to the keyboard (#933).
    @State private var isRetryBlocked = false
    @State private var errorMessage: String?
    /// Brief "Copié !" feedback when user taps the transcription result.
    @State private var showCopiedFeedback = false
    /// Two-step dismissal: animate out first, then reset coordinator status.
    @State private var isDismissing = false

    /// The stage this screen draws, which trails `coordinator.status` by up to
    /// `TranscribingStageHold.minimumDisplayDuration` (#309).
    ///
    /// WHY this screen and not only the keyboard overlay: the two share one visual
    /// vocabulary, and someone dictating inside DictusApp waits on this screen. Fixing
    /// the flash on one surface and not the other would make them disagree about what
    /// the phone is doing within the same second.
    @State private var displayedStatus: DictationStatus = .idle

    /// The rule. Pure and tested in DictusCore; the timer below is this surface's.
    @State private var hold = TranscribingStageHold()

    /// Fires when a held stage becomes drawable. At most one is ever in flight.
    @State private var holdTask: Task<Void, Never>?

    /// Where Home's mic is on screen, which the button below lines up on (#788).
    @ObservedObject private var micAnchor = PrimaryMicAnchor.shared

    init(mode: RecordingMode, onComplete: (() -> Void)? = nil) {
        self.mode = mode
        self.onComplete = onComplete
    }

    var body: some View {
        ZStack {
            Color.dictusBackground.ignoresSafeArea()

            // The reader is only there for the bottom edge of the safe area, in the window
            // coordinates Home's mic was reported in.
            GeometryReader { geo in
                VStack(spacing: 0) {
                    // Close button (`GlassCloseLabel.corner`) — standalone only
                    HStack {
                        if GlassCloseLabel.corner == .topTrailing { Spacer() }
                        if mode == .standalone {
                            Button {
                                HapticFeedback.recordingStopped()
                                // Step 1: animate RecordingView out
                                withAnimation(.easeOut(duration: 0.25)) {
                                    isDismissing = true
                                }
                                // Step 2: after animation, reset status (no animation leak to HomeView).
                                // Generation guard (issue #60): if a new dictation started while the
                                // dismiss animation ran, this stale reset must not tear it down.
                                let generation = coordinator.dictationGeneration
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                                    guard coordinator.dictationGeneration == generation else { return }
                                    coordinator.resetStatus()
                                }
                            } label: {
                                GlassCloseLabel(
                                    font: .system(size: 17, weight: .medium),
                                    color: .secondary,
                                    diameter: 40
                                )
                            }
                            .buttonStyle(GlassPressStyle(pressedScale: 1.35))
                            .padding(GlassCloseLabel.corner == .topLeading ? .leading : .trailing, 20)
                            .padding(.top, 8)
                        }
                        if GlassCloseLabel.corner == .topLeading { Spacer() }
                    }

                    // MARK: - Upper zone: result text (centered between top and waveform)
                    // WHY above waveform: The waveform+mic are anchored in the bottom
                    // third. Placing the result in the large empty upper zone avoids
                    // pushing anything down when text appears.
                    ZStack {
                        if showResult, let result = transcriptionResult {
                            // WHY GeometryReader + ScrollView combo:
                            // GeometryReader gives us the available height so we can
                            // vertically center short text. ScrollView handles long text
                            // that exceeds the zone. Short text sits centered; long text scrolls.
                            GeometryReader { geo in
                                ScrollView {
                                    Button {
                                        UIPasteboard.general.string = result
                                        showCopiedFeedback = true
                                        HapticFeedback.recordingStopped()
                                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                                            showCopiedFeedback = false
                                        }
                                    } label: {
                                        Text(result)
                                            .font(.dictusBody)
                                            .foregroundStyle(.primary)
                                            .multilineTextAlignment(.center)
                                            .padding()
                                            .frame(maxWidth: .infinity)
                                            .dictusGlass(in: RoundedRectangle(cornerRadius: 14))
                                    }
                                    .buttonStyle(GlassPressStyle(pressedScale: 0.96))
                                    .padding(.horizontal, 32)
                                    .frame(minHeight: geo.size.height)
                                }
                            }
                            .transition(.opacity)
                        } else if showError, let error = errorMessage {
                            VStack(spacing: 12) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .font(.system(size: 32))
                                    .foregroundColor(.orange)
                                Text(error)
                                    .font(.dictusCaption)
                                    .foregroundColor(.dictusRecording)
                                    .multilineTextAlignment(.center)
                                    .padding(.horizontal, 32)

                                if let recording = coordinator.retryableRecording {
                                    // The audio is kept (#933): the same dictation again,
                                    // without having to say it again.
                                    Button("Try again") {
                                        isRetryBlocked = !coordinator.retryFailedRecording(recording)
                                        // Still `.failed` when the file could not be read: no
                                        // status change will bring the new sentence.
                                        if coordinator.status == .failed {
                                            handleStatusChange(.failed)
                                        } else {
                                            showError = false
                                        }
                                    }
                                    .font(.dictusBody)
                                    .foregroundColor(.dictusAccent)
                                    .padding(.top, 8)
                                    .accessibilityIdentifier("recording.retry")
                                    if isRetryBlocked {
                                        RetryBlockedNotice { isRetryBlocked = false }
                                            .multilineTextAlignment(.center)
                                            .padding(.horizontal, 32)
                                    }
                                } else if mode == .onboarding {
                                    Button("Retry") {
                                        errorMessage = nil
                                        showError = false
                                        showResult = false
                                    }
                                    .font(.dictusBody)
                                    .foregroundColor(.dictusAccent)
                                    .padding(.top, 8)
                                }
                            }
                        }

                        // Onboarding: auto-advance handled in handleStatusChange
                    }
                    .frame(maxHeight: .infinity)

                    // MARK: - Stage: waveform, timer, mic / stop button (#1185)
                    RecordingStage(
                        status: displayedStatus,
                        energyLevels: coordinator.bufferEnergy,
                        elapsedSeconds: coordinator.bufferSeconds,
                        microphoneName: coordinator.microphoneInUse,
                        showsCopiedFeedback: showCopiedFeedback,
                        showsResult: showResult,
                        onStart: startRecording,
                        onStop: stopRecording
                    )

                    // Whatever lifts the button's centre to the height of Home's mic, so the
                    // one the user just tapped does not jump down when this screen covers it
                    // (#788). Every state of the button shares the slot, so all of them line up.
                    Spacer()
                        .frame(height: bottomSpacing(in: geo))
                }
                .frame(width: geo.size.width, height: geo.size.height)
            }
        }
        .opacity(isDismissing ? 0 : 1)
        .animation(.easeOut(duration: 0.3), value: showResult)
        .animation(.easeOut(duration: 0.3), value: showCopiedFeedback)
        .onChange(of: coordinator.status) { newStatus in
            // `handleStatusChange` is deliberately still driven by the real status: it
            // does not draw a stage, it reveals the result text and the error, and a
            // terminal status preempts the hold anyway (#309).
            handleStatusChange(newStatus)
            advanceDisplayedStatus(to: newStatus)
        }
        // The result can change after the status that revealed it (#467). On the
        // keyboard hand-off path `.ready` is published while `lastResult` still holds
        // the raw, on purpose — it is what the card should show if the keyboard never
        // reports back — and the polished text replaces it seconds later, with no
        // status change to carry it. A card snapshotted once at `.ready` therefore
        // kept the raw for as long as it was on screen.
        //
        // #467's actual fix is that a completed hand-off now returns the app to
        // `.idle`, which takes this screen down before the polished text arrives. This
        // is the belt: the card cannot go stale if the screen is up for any other
        // reason, and it costs one observer.
        //
        // A nil is deliberately not adopted. `startDictation` nils `lastResult` on
        // every entry path, and blanking a card the user is reading is not what that
        // write means — `startRecording` below clears the card itself when the reset
        // is this screen's own.
        .onChange(of: coordinator.lastResult) { _, newResult in
            guard showResult, let newResult, !newResult.isEmpty else { return }
            transcriptionResult = newResult
        }
        // A screen that appears mid-dictation adopts the stage in flight at once,
        // rather than starting from `.idle` and pretending to enter it.
        .onAppear {
            // A failure this screen was never mounted for gets read here (#320). A cold
            // start that dies puts `.failed` in place while `SwipeBackOverlayView` owns
            // the window; MainTabView inserts this view only once the overlay is gone, by
            // which time the status has stopped changing and `onChange` will never fire.
            // Only `.failed` is adopted on appear: `.ready` would replay the result card
            // and, in onboarding, its auto-advance.
            if coordinator.status == .failed {
                handleStatusChange(.failed)
            }
            advanceDisplayedStatus(to: coordinator.status)
        }
        .onDisappear {
            holdTask?.cancel()
            holdTask = nil
            // Reset, not merely cancel: `.onAppear` re-adopts the stage in flight, and
            // a decision left pending here would be re-affirmed as "already decided"
            // with no timer left to draw it. A fresh hold draws whatever it is handed.
            //
            // The drawn stage is reset with it, and the two must move together. A fresh
            // hold believes `.idle` is on screen; if the coordinator has also returned
            // to `.idle` by the time the screen comes back, `apply` answers `.unchanged`
            // and nothing reassigns `displayedStatus` -- leaving the travelling peak and
            // "Traitement..." drawn over an idle screen. Resetting only one of the two
            // is what makes them disagree.
            hold = TranscribingStageHold()
            displayedStatus = .idle
        }
        .navigationBarHidden(true)
    }

    // MARK: - Button Height

    /// Space under the button slot. Home's mic is only an anchor for the standalone screen,
    /// the one Home opens; onboarding keeps its own layout.
    private func bottomSpacing(in geo: GeometryProxy) -> CGFloat {
        PrimaryMicAnchor.bottomSpacing(
            anchorY: mode == .standalone ? micAnchor.centerY : nil,
            containerMaxY: geo.frame(in: .global).maxY,
            slotHeight: RecordingStage.micSlotHeight,
            fallback: RecordingStage.defaultBottomSpacing
        )
    }

    // MARK: - Actions

    private func startRecording() {
        // Asked BEFORE the result state is cleared (#484): a tap that ends on the preparation
        // screen has not started a dictation, and wiping the transcription the user is looking
        // at on the way there would throw away a result for a recording that never happened.
        guard case .startDictation = coordinator.recordTapDecision else {
            presentModelPreparation()
            return
        }

        // Reset previous result state
        transcriptionResult = nil
        showResult = false
        showError = false
        errorMessage = nil
        showCopiedFeedback = false

        HapticFeedback.recordingStarted()
        coordinator.startDictation(origin: .app)
    }

    private func stopRecording() {
        HapticFeedback.recordingStopped()
        coordinator.stopDictation()
    }

    // MARK: - Stage display (#309)

    /// Move `displayedStatus` toward `status`, honouring the transcription floor.
    ///
    /// The decision is `TranscribingStageHold`'s, in DictusCore, where it is tested.
    /// What lives here is only this screen's timer — a `Task` rather than a `Timer`,
    /// because it has to be cancelled from the view and cancellation is what keeps a
    /// terminal status from ever waiting behind a stage that no longer matters.
    private func advanceDisplayedStatus(to status: DictationStatus) {
        switch hold.apply(status, now: Date()) {
        case .unchanged:
            break
        case .draw(let drawn):
            holdTask?.cancel()
            holdTask = nil
            displayedStatus = drawn
        case .hold(_, let interval):
            holdTask?.cancel()
            holdTask = Task { @MainActor in
                try? await Task.sleep(for: .seconds(interval))
                guard !Task.isCancelled else { return }
                if case .draw(let drawn) = hold.release(now: Date()) {
                    displayedStatus = drawn
                }
            }
        }
    }

    // MARK: - Status Handling

    private func handleStatusChange(_ newStatus: DictationStatus) {
        switch newStatus {
        case .ready:
            if let result = coordinator.lastResult, !result.isEmpty {
                transcriptionResult = result
                withAnimation(.easeOut(duration: 0.4)) {
                    showResult = true
                }
                // Auto-advance to success screen in onboarding mode
                // Shows transcription result for 1.5s then triggers onComplete
                if mode == .onboarding {
                    // Generation guard (issue #60): if the user started a new dictation
                    // during the 1.5s delay, this stale auto-advance must not fire.
                    let generation = coordinator.dictationGeneration
                    Task {
                        try? await Task.sleep(for: .milliseconds(1500))
                        await MainActor.run {
                            guard coordinator.dictationGeneration == generation else { return }
                            coordinator.resetStatus()
                            onComplete?()
                        }
                    }
                }
            }
        case .failed:
            showError = true
            // The reason the app itself recorded, not the transcription property (#320).
            // `lastResult` only ever holds transcribed text and `startDictation` nils it
            // on every entry path, so reading it here was reading nil one hundred percent
            // of the time and printing the fallback -- which named the model download,
            // whatever had actually failed.
            //
            // The fallback now names nothing. A failure with no recorded reason is a
            // failure we cannot explain, and the honest sentence for that is the one that
            // explains nothing. Every cause we *can* name already writes its own message
            // at its own call site.
            errorMessage = DictationErrorChannel.current ?? String(localized: "The dictation failed.")
        default:
            break
        }
    }

}

#Preview("Recording - Idle") {
    RecordingView(mode: .standalone)
        .environmentObject(DictationCoordinator.shared)
}
