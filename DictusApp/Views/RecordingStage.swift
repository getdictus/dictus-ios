// DictusApp/Views/RecordingStage.swift
// The recording screen's stage: waveform, timer or stage label, mic / stop button.
import SwiftUI
import DictusCore

/// The part of `RecordingView` under its result zone: the waveform, the lines under it and
/// the mic / stop button, each in a slot of the same height in every state so nothing moves.
///
/// WHY its own view (#1185): the swipe-back screen shows this exact stage, scaled down
/// inside the drawn device, so its type, spacing and colours are the app's own at every
/// size and any later change to the recording screen shows there too. Everything it
/// draws comes in as parameters; it reads no coordinator, so the swipe-back screen can
/// feed it the live dictation and RecordingView its held stage (#309).
struct RecordingStage: View {
    /// Height of the slot the mic / stop button is centred in.
    static let micSlotHeight: CGFloat = 100

    /// Space under that slot when there is no Home mic to line up on: onboarding, a launch
    /// that never drew Home, and the swipe-back screen's miniature.
    static let defaultBottomSpacing: CGFloat = 40

    /// The stage drawn, which may trail the coordinator's status (#309).
    let status: DictationStatus
    /// `DictationCoordinator.bufferEnergy`, drawn only while recording.
    let energyLevels: [Float]
    /// `DictationCoordinator.bufferSeconds`, shown as the timer while recording.
    let elapsedSeconds: Double
    /// The microphone in use, drawn under the timer while recording (#1327).
    var microphoneName: String?
    var showsCopiedFeedback = false
    var showsResult = false
    /// One caption line. It grows with the text size, never below the default layout (#1327).
    @ScaledMetric(relativeTo: .caption) private var captionLine: CGFloat = 16
    var onStart: () -> Void = {}
    var onStop: () -> Void = {}

    var body: some View {
        VStack(spacing: 0) {
            // MARK: - Waveform (always visible, anchored in bottom third)
            waveformSection
                .padding(.horizontal)
                .frame(height: 120)

            // MARK: - Status text (duration or processing indicator)
            statusText
                .frame(height: max(30, captionLine))
                .padding(.top, 8)

            // MARK: - Microphone in use (its slot is the gap above the button)
            microphoneCaption
                .frame(height: max(16, captionLine))

            // MARK: - Mic / Stop button (always in same position)
            micOrStopButton
                .frame(height: Self.micSlotHeight)
        }
    }

    // MARK: - Waveform Section

    /// Always-visible waveform that changes behavior based on state.
    /// Single BrandWaveform instance — properties change dynamically instead of
    /// swapping 3 separate instances. Prevents ghost CADisplayLinks when the app
    /// continues its run loop in background (UIBackgroundModes:audio).
    private var waveformSection: some View {
        BrandWaveform(
            energyLevels: status == .recording
                ? energyLevels
                : Array(repeating: Float(0), count: 30),
            maxHeight: 120,
            animation: waveformAnimation,
            isActive: status == .recording || isPostRecordingStage
        )
        .opacity(status == .recording ? 0.5 :
                 isPostRecordingStage ? 0.3 : 0.15)
    }

    /// The animation for the current stage.
    ///
    /// This screen draws the same three animations as the keyboard overlay, from
    /// the same `ProcessingWaveform` maths (#267). An earlier round shared one
    /// animation across both post-recording stages, on the argument that the
    /// distinction belongs where the user waits during a keyboard dictation. Device
    /// testing settled it the other way: someone dictating inside DictusApp is
    /// waiting on this screen, and it owes them the same answer.
    ///
    /// Driven by the drawn stage rather than the coordinator's, so the animation and
    /// the label below change together (#309).
    private var waveformAnimation: WaveformAnimation {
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

    /// Whether the pipeline is past the microphone and working on the audio or the
    /// transcript. Drives opacity and the disabled mic button, both of which are
    /// the same for either stage.
    private var isPostRecordingStage: Bool {
        status == .transcribing || status == .processing
    }

    // MARK: - Status Text

    @ViewBuilder
    private var statusText: some View {
        if status == .recording {
            Text(formattedTime)
                .font(.system(size: 20, weight: .light, design: .monospaced))
                .foregroundStyle(.secondary)
        } else if status == .transcribing {
            Text("Transcribing...")
                .font(.dictusCaption)
                .foregroundStyle(.secondary)
        } else if status == .processing {
            // The waveform is shared between the two stages here, but the label is
            // not: naming the wrong stage is the complaint #267 exists to fix, and
            // it costs a user dictating inside DictusApp the same six seconds of
            // wondering whether the app has hung.
            Text("Processing...")
                .font(.dictusCaption)
                .foregroundStyle(.secondary)
        } else if showsCopiedFeedback {
            Text("Copied!")
                .font(.dictusCaption)
                .foregroundStyle(Color.dictusSuccess)
        } else if showsResult {
            Text("Tap text to copy")
                .font(.dictusCaption)
                .foregroundStyle(.secondary.opacity(0.6))
        } else {
            // Empty placeholder to maintain layout
            Text(" ")
                .font(.dictusCaption)
        }
    }

    /// One line, as wide as the screen at most: a long headset name is cut (#1327).
    private var microphoneCaption: some View {
        ZStack {
            Color.clear
            if status == .recording, let microphoneName {
                Text("Microphone: \(microphoneName)")
                    .font(.dictusCaption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .padding(.horizontal, 24)
            }
        }
    }

    // MARK: - Mic / Stop Button

    /// Always-present button that changes appearance based on state.
    /// WHY always present: Prevents layout jumps. The button is the visual anchor
    /// of the screen — it transforms in place (mic → stop → shimmer → mic).
    @ViewBuilder
    private var micOrStopButton: some View {
        if status == .recording {
            // Red stop button with glass ring
            Button(action: onStop) {
                ZStack {
                    // Glass ring behind the stop button
                    Circle()
                        .fill(Color.clear)
                        .frame(width: 96, height: 96)
                        .dictusGlass(in: Circle())
                    Circle()
                        .fill(Color.dictusRecording)
                        .frame(width: 72, height: 72)
                    RoundedRectangle(cornerRadius: 6)
                        .fill(Color.white)
                        .frame(width: 26, height: 26)
                }
            }
            .buttonStyle(GlassPressStyle(pressedScale: 0.88))
            .accessibilityLabel("Stop recording")
        } else if isPostRecordingStage {
            // Shimmer mic during processing (disabled). The status is passed
            // through rather than pinned to `.transcribing` so the button reflects
            // the stage it is actually in (#267); the shimmer is the same for both.
            AnimatedMicButton(status: status) {}
                .disabled(true)
        } else {
            // Idle / result state: mic button ready for (new) recording
            AnimatedMicButton(status: .idle, onTap: onStart)
        }
    }

    // MARK: - Helpers

    private var formattedTime: String {
        let totalSeconds = Int(elapsedSeconds)
        let minutes = totalSeconds / 60
        let seconds = totalSeconds % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
}
