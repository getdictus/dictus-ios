// DictusApp/Onboarding/ModelOfferPage.swift
// The last onboarding step on Apple's route: use the recommended model? (#1057, design v3)
import SwiftUI
import DictusCore

/// Comes before « You're all set » when the language step started the recommended model's
/// download behind Apple's model (Pierre's design v3, 2026-12-01 evening). One question:
/// « Vous utilisez le modèle d'Apple. Voulez-vous utiliser <model>, plus précis ? »
///
/// - Oui: model ready, Dictus switches to it at once. Otherwise the onboarding's usual
///   preparation screen (`ModelDownloadPage`, which shows `ModelLoadingOverlay`, the
///   screen Models shows too) follows the download and the compile, and the switch follows
///   the compile, never during a dictation (`ModelManager.evaluateParakeetHandoff`).
/// - Non: nothing is cancelled. Apple keeps dictating, the model lands installed and
///   inactive, and Home offers a card.
///
/// Either way it ends on the usual « You're all set » screen.
struct ModelOfferPage: View {
    @ObservedObject var modelManager: ModelManager
    let onFinish: () -> Void

    /// Whether the completion step shows this page rather than `OnboardingSuccessView`: the
    /// offer is open, or Oui was said and the model is still on its way (a run iOS killed
    /// after the answer comes back to the preparation).
    static var isShown: Bool {
        let defaults = AppGroup.defaults
        return ParakeetHandoff.offer(in: defaults) == .awaitingChoice || ParakeetHandoff.isPending(in: defaults)
    }

    private enum Phase {
        case question
        case preparing
        case done
    }

    @State private var phase: Phase = ParakeetHandoff.offer(in: AppGroup.defaults) == .awaitingChoice
        ? .question
        : (ParakeetHandoff.isPending(in: AppGroup.defaults) ? .preparing : .done)

    var body: some View {
        switch phase {
        case .question:
            question
        case .preparing:
            ModelDownloadPage(modelManager: modelManager, modelIdentifier: modelManager.offeredModel) {
                phase = .done
            }
        case .done:
            OnboardingSuccessView(onComplete: onFinish)
        }
    }

    private var modelName: String {
        ModelInfo.forIdentifier(modelManager.offeredModel)?.localizedDisplayName ?? modelManager.offeredModel
    }

    private var question: some View {
        OnboardingCenteredPage(
            title: Text("You're using Apple's model. Do you want to use \(modelName), more accurate?",
                        comment: "Last onboarding step on Apple's route (#1057): asks whether to switch to the recommended model once it is ready. The argument is that model's name, e.g. Parakeet v3.")
        ) {
            DictusIconTile(logoHeight: 64)
                .shadow(color: .black.opacity(0.18), radius: 18, y: 8)
                .accessibilityHidden(true)
        } bottom: {
            VStack(spacing: 12) {
                OnboardingPrimaryButton(Text("Yes", comment: "Answer to the last onboarding step's question (#1057): use the recommended model.")) {
                    modelManager.acceptModelOffer()
                    phase = modelManager.isOfferedModelReady ? .done : .preparing
                }
                .accessibilityIdentifier("onboarding.modelOffer.yes")
                OnboardingSecondaryButton(Text("No", comment: "Answer to the last onboarding step's question (#1057): stay on Apple's model.")) {
                    modelManager.declineModelOffer()
                    phase = .done
                }
                .accessibilityIdentifier("onboarding.modelOffer.no")
            }
        }
    }
}
