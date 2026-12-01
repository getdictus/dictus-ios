// DictusApp/Onboarding/ParakeetOfferPage.swift
// The last onboarding screen on Apple's route with Parakeet recommended (#1057).
import SwiftUI
import DictusCore

/// Replaces « You're all set » when the language step offered Parakeet behind Apple's model
/// (Pierre's decision, 2026-12-01). Nothing has downloaded yet. It asks whether to install
/// Parakeet:
///
/// - « Install Parakeet »: the download starts, and it and the compile run here, with their
///   progress.
///   The user can leave at any time with « Get started » and keeps dictating with Apple;
///   Dictus switches to Parakeet by itself once it is ready, never during a dictation
///   (`ModelManager.evaluateParakeetHandoff`). Still on screen then, the page says so.
/// - « Stay on Apple »: nothing downloads, the onboarding ends, and Home offers a « Try
///   Parakeet » card.
///
/// WHY "ABOUT 2 MINUTES": Pierre's iPhone 15 Pro Max, foreground download of the 483 MB in
/// 22 s to 2 min, first compile 16 to 22 s.
struct ParakeetOfferPage: View {
    @ObservedObject var modelManager: ModelManager
    let onFinish: () -> Void

    /// Whether the completion step shows this page rather than `OnboardingSuccessView`: the
    /// offer is open, Parakeet was chosen and is on its way, or it has just been switched to
    /// and the page still has to say so.
    static var isShown: Bool {
        let defaults = AppGroup.defaults
        return ParakeetHandoff.offer(in: defaults) == .awaitingChoice
            || ParakeetHandoff.isPending(in: defaults)
            || defaults.bool(forKey: SharedKeys.parakeetSwitchNoticePending)
    }

    private let identifier = ModelInfo.parakeetV3Identifier

    /// Set by « Install Parakeet », so the page moves to the progress at once: the answer
    /// is stored in the App Group, which SwiftUI does not observe.
    @State private var choseParakeet = false

    var body: some View {
        OnboardingCenteredPage(title: Text("You're all set"), message: message) {
            DictusIconTile(logoHeight: 64)
                .shadow(color: .black.opacity(0.18), radius: 18, y: 8)
                .accessibilityHidden(true)
        } bottom: {
            VStack(spacing: 12) {
                if isAwaitingChoice {
                    OnboardingPrimaryButton(Text("Install Parakeet", comment: "Last onboarding screen on Apple's route (#1057): installs Parakeet, which Dictus switches to once ready.")) {
                        choseParakeet = true
                        modelManager.installParakeetFromOffer()
                    }
                    .accessibilityIdentifier("onboarding.parakeet.install")
                    OnboardingSecondaryButton(Text("Stay on Apple", comment: "Last onboarding screen on Apple's route (#1057): keeps Apple's model, nothing downloads.")) {
                        // Recorded and cancelled in the task, which outlives this screen.
                        Task { await modelManager.declineParakeetOffer() }
                        onFinish()
                    }
                    .accessibilityIdentifier("onboarding.parakeet.stayOnApple")
                } else {
                    progress
                    OnboardingPrimaryButton(Text("Get started"), action: finish)
                        .accessibilityIdentifier("onboarding.primary")
                }
            }
        }
    }

    private var isAwaitingChoice: Bool {
        !choseParakeet && ParakeetHandoff.offer(in: AppGroup.defaults) == .awaitingChoice
    }

    /// Dictus has switched to Parakeet while the page is open: the choice names the
    /// downloaded model, and that model is Parakeet.
    private var hasSwitched: Bool {
        modelManager.speechEngineChoice == .downloadedModel && modelManager.activeModel == identifier
    }

    private var message: Text {
        if isAwaitingChoice {
            return Text("You're dictating with Apple's model. Parakeet is more accurate: install it now? (about 2 minutes, keep the app open)",
                        comment: "Last onboarding screen on Apple's route (#1057), above « Install Parakeet » and « Stay on Apple ».")
        }
        if hasSwitched {
            return Text("Parakeet is ready: Dictus now uses it for dictation.",
                        comment: "Shown once, when Dictus has switched from Apple's model to Parakeet by itself (#1057).")
        }
        return Text("You can already dictate with Apple's model while Parakeet installs.",
                    comment: "Last onboarding screen (#1057), while Parakeet downloads and compiles after the user chose to install it.")
    }

    /// The download's percentage, then « Preparing… » for the compile, or Retry.
    @ViewBuilder private var progress: some View {
        switch modelManager.modelStates[identifier] {
        case .downloading:
            let fraction = Double(modelManager.downloadProgress[identifier] ?? 0)
            VStack(spacing: 6) {
                ProgressView(value: fraction)
                    .tint(.dictusAccent)
                Text("Downloading Parakeet… \(Int(fraction * 100))%",
                     comment: "Last onboarding screen (#1057): Parakeet's download progress, in percent.")
                    .font(.dictusCaption)
                    .foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("onboarding.parakeet.progress")
        case .prewarming:
            VStack(spacing: 6) {
                ProgressView()
                Text("Preparing…")
                    .font(.dictusCaption)
                    .foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("onboarding.parakeet.progress")
        case .error:
            OnboardingSecondaryButton(Text("Retry")) {
                modelManager.installParakeetFromOffer()
            }
        case .ready, .notDownloaded, .none:
            EmptyView()
        }
    }

    private func finish() {
        // Said here, so Home does not say it a second time.
        if hasSwitched {
            _ = ParakeetHandoff.takeSwitchNotice(in: AppGroup.defaults)
        }
        onFinish()
    }
}
