// DictusCore/ParakeetHandoff.swift
// Apple's model dictates from the onboarding on; the recommended model takes over if the
// user says yes (#1057, design v3).
import Foundation

/// The onboarding's offer of the recommended model behind Apple's model, the user's answer,
/// and the switch to that model once it is ready (#1057, Pierre's design v3, 2026-12-01
/// evening). The name stays from the first design, when the model could only be Parakeet;
/// the model is now whatever the language step recommended (`offeredModel`).
///
/// On Apple's route, the language step starts the recommended model's download behind
/// Apple's model, as before #1139, and records the offer (`markOffered`). The last step
/// asks « Vous utilisez le modèle d'Apple. Voulez-vous utiliser <model>, plus précis ? »:
/// - Oui records the promise (`choose(.recommendedModel)`, the marker
///   `parakeetHandoffPending`). The usual preparation screen waits for the model, then
///   Dictus switches to it, never during a dictation (`decideSwitch`).
/// - Non records the refusal (`choose(.apple)`). Nothing is cancelled or deleted: the
///   download goes on and the model lands installed and inactive. Home offers a card.
///
/// WHY KEYS OF THEIR OWN and not `speechEngineChoice`: the choice says what dictates NOW,
/// and that stays Apple until the switch. These say what was offered and promised, so they
/// must not survive the user taking the decision themselves: any engine picked on the
/// Models page clears them (`recordModelsPageChoice`).
public enum ParakeetHandoff {

    /// Where the onboarding's offer stands, apart from the promise itself (the marker).
    public enum Offer: String, Sendable {
        /// Offered at the language step; the last step has not been answered yet.
        case awaitingChoice
        /// The user answered Non.
        case declined
    }

    /// The user's answer on the last onboarding step.
    public enum Choice: Sendable {
        case recommendedModel
        case apple
    }

    // MARK: - The offer and the promise

    /// Whether the user said Oui and the switch has not happened yet.
    public static func isPending(in defaults: UserDefaults) -> Bool {
        defaults.bool(forKey: SharedKeys.parakeetHandoffPending)
    }

    public static func offer(in defaults: UserDefaults) -> Offer? {
        defaults.string(forKey: SharedKeys.parakeetOffer).flatMap(Offer.init(rawValue:))
    }

    /// The model the offer is about: the language step's recommendation. Nil without an offer.
    public static func offeredModel(in defaults: UserDefaults) -> String? {
        defaults.string(forKey: SharedKeys.handoffModel)
    }

    /// The language step started `model`'s download behind Apple's model. Nothing is
    /// promised yet: the last onboarding step asks.
    public static func markOffered(model: String, in defaults: UserDefaults) {
        defaults.removeObject(forKey: SharedKeys.parakeetHandoffPending)
        defaults.set(Offer.awaitingChoice.rawValue, forKey: SharedKeys.parakeetOffer)
        defaults.set(model, forKey: SharedKeys.handoffModel)
    }

    /// The user's answer to the offer. The offered model is kept: the switch and Home's
    /// card name it.
    public static func choose(_ choice: Choice, in defaults: UserDefaults) {
        switch choice {
        case .recommendedModel:
            defaults.removeObject(forKey: SharedKeys.parakeetOffer)
            defaults.set(true, forKey: SharedKeys.parakeetHandoffPending)
        case .apple:
            defaults.removeObject(forKey: SharedKeys.parakeetHandoffPending)
            defaults.set(Offer.declined.rawValue, forKey: SharedKeys.parakeetOffer)
        }
    }

    /// The onboarding's route no longer downloads a model behind Apple: confirmed again
    /// with another language, or Apple's install failed and the download is the route.
    public static func cancel(in defaults: UserDefaults) {
        defaults.removeObject(forKey: SharedKeys.parakeetHandoffPending)
        defaults.removeObject(forKey: SharedKeys.parakeetOffer)
        defaults.removeObject(forKey: SharedKeys.handoffModel)
    }

    /// Stores an engine the user picked on the Models page, and ends the offer and the
    /// handoff: their choice wins over both, whichever engine it is. The Models page's only
    /// way to write the choice, so neither card can forget them.
    public static func recordModelsPageChoice(_ choice: SpeechEngineChoice, in defaults: UserDefaults) {
        cancel(in: defaults)
        SpeechEngineChoice.write(choice, to: defaults)
    }

    // MARK: - The switch

    /// What to do about the promise, at one moment.
    public enum SwitchDecision: Equatable, Sendable {
        /// Make the offered model the engine now.
        case switched
        /// Not now: a dictation, a transcription or a voice note is running. Tried again
        /// when it ends, and at the next return to the foreground.
        case deferred(reason: String)
        /// Nothing to do.
        case skipped(reason: String)
    }

    /// The rule. Never during a dictation or a transcription: swapping the engine under
    /// one would cancel it or transcribe it with another model than the one it started with.
    public static func decideSwitch(isPending: Bool, choice: SpeechEngineChoice, modelReady: Bool,
                                    dictationActive: Bool, voiceNotesRunning: Bool) -> SwitchDecision {
        guard isPending else { return .skipped(reason: "noPromise") }
        // A downloaded model already dictates: nothing to take over from. The Models page
        // clears the marker, so this is a stale marker rather than a choice to override.
        guard choice == .apple else { return .skipped(reason: "notOnApple") }
        guard modelReady else { return .skipped(reason: "modelNotReady") }
        if dictationActive { return .deferred(reason: "dictationActive") }
        if voiceNotesRunning { return .deferred(reason: "voiceNoteQueueRunning") }
        return .switched
    }

    /// Whether a dictation status means a dictation or a transcription is under way.
    public static func isDictationActive(_ status: DictationStatus) -> Bool {
        switch status {
        case .requested, .recording, .transcribing, .processing:
            return true
        case .idle, .ready, .failed:
            return false
        }
    }

    /// The switch happened: the promise is kept.
    public static func recordSwitch(in defaults: UserDefaults) {
        defaults.removeObject(forKey: SharedKeys.parakeetHandoffPending)
    }

    // MARK: - Home's card

    /// Whether Home shows the « Essayer <model> » card: the user said Non at the end of the
    /// onboarding, Apple still dictates, and the card was not closed.
    public static func showsTryCard(in defaults: UserDefaults, appleDictates: Bool) -> Bool {
        offer(in: defaults) == .declined && appleDictates
            && !defaults.bool(forKey: SharedKeys.tryParakeetCardDismissed)
    }

    public static func dismissTryCard(in defaults: UserDefaults) {
        defaults.set(true, forKey: SharedKeys.tryParakeetCardDismissed)
    }

    /// The card's « Utiliser <model> » (Pierre, 2026-12-01 night): the same explicit choice
    /// as Oui at the end of the onboarding. The promise is recorded, and the card goes for
    /// good: the offer is answered and the card is marked closed.
    public static func useFromCard(in defaults: UserDefaults) {
        choose(.recommendedModel, in: defaults)
        dismissTryCard(in: defaults)
    }

    /// The user cancelled `identifier`'s download (#493's « Annuler le téléchargement »):
    /// the offer and the promise about it end, so nothing restarts it or switches to it.
    public static func forget(ifAbout identifier: String, in defaults: UserDefaults) {
        guard offeredModel(in: defaults) == identifier else { return }
        cancel(in: defaults)
    }

    // MARK: - The Models tab

    /// Whether `identifier` is being downloaded or prepared without the user having chosen
    /// it: the onboarding's offer, not answered yet or answered Non. The Models tab then
    /// shows only the row's progress, never its full-screen preparation screen, which would
    /// look like a choice and end on a model that is not the engine (Pierre's build 59 test).
    public static func isUnchosenOfferPreparation(_ identifier: String, in defaults: UserDefaults) -> Bool {
        offeredModel(in: defaults) == identifier && offer(in: defaults) != nil && !isPending(in: defaults)
    }

    /// A download of `identifier` the user starts themselves on the Models tab ends the
    /// onboarding's offer about it: from then on it is their choice, with today's
    /// full-screen preparation. Another model's download leaves the offer alone.
    public static func endOffer(ifAbout identifier: String, in defaults: UserDefaults) {
        guard offeredModel(in: defaults) == identifier, !isPending(in: defaults) else { return }
        cancel(in: defaults)
    }
}
