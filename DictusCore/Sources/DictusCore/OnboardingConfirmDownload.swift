// DictusCore/OnboardingConfirmDownload.swift
// What confirming the onboarding's language downloads, or offers, once the route is decided (#1057).
import Foundation

/// What the language step does about a model, for the route `OnboardingEngineRoute` decided.
///
/// - Today's route: the recommended model downloads, and the user waits for it (unchanged).
/// - Apple's route with Parakeet recommended: Apple dictates at once, and nothing downloads.
///   The onboarding records an offer (`ParakeetHandoff.markOffered`), and its last screen
///   asks whether to install Parakeet (Pierre, 2026-12-01). Until 2026-12-01 Parakeet's
///   download started here, before the user had said anything.
/// - Apple's route with another recommendation (a 4 GB iPhone 12 gets Whisper Small):
///   nothing downloads and nothing is offered: the user stays on Apple (Pierre,
///   2026-11-26). The offer is Parakeet only; no Whisper model takes over from Apple.
public enum OnboardingConfirmDownload: Equatable, Sendable {
    /// Nothing downloads: Apple's route and a recommendation that is not Parakeet.
    case none
    /// Today's route: the recommended model downloads and is what the user dictates with.
    case recommended(String)
    /// Apple's route: Parakeet is offered at the end of the onboarding. Nothing downloads now.
    case parakeetBehindApple(String)

    public static func decide(route: OnboardingEngineRoute, recommendedModel: String) -> OnboardingConfirmDownload {
        guard route.isApple else { return .recommended(recommendedModel) }
        return offersParakeet(recommendedModel: recommendedModel) ? .parakeetBehindApple(recommendedModel) : .none
    }

    /// Whether Apple's route offers `recommendedModel` at the end of the onboarding: only
    /// Parakeet. Also what the language step reads to say so before Confirm.
    public static func offersParakeet(recommendedModel: String) -> Bool {
        ModelInfo.forIdentifier(recommendedModel)?.engine == .parakeet
    }

    /// The model whose download the language step starts: today's route only.
    public var modelDownloadedAtConfirm: String? {
        switch self {
        case .none, .parakeetBehindApple: return nil
        case .recommended(let model): return model
        }
    }

    /// Whether the onboarding records Parakeet's offer for its last screen.
    public var marksParakeetHandoff: Bool {
        if case .parakeetBehindApple = self { return true }
        return false
    }
}
