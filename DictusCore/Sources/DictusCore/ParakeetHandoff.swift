// DictusCore/ParakeetHandoff.swift
// Apple's model dictates from the onboarding on; Parakeet takes over if the user asks (#1057).
import Foundation

/// The onboarding's offer of Parakeet behind Apple's model, the user's answer, and the switch
/// to Parakeet once it is ready (#1057, Pierre's decision 2026-12-01).
///
/// On Apple's route with Parakeet recommended, the language step records the offer
/// (`markOffered`) and downloads nothing. The last onboarding screen asks: « Installer
/// Parakeet » records the choice (`choose(.parakeet)`, the marker `parakeetHandoffPending`)
/// and starts the download; Dictus switches to Parakeet by itself once it is compiled,
/// never during a dictation (`decideSwitch`). « Rester sur Apple » records the refusal
/// (`choose(.apple)`): nothing downloads (a transfer an older build started stops and its
/// files go), and Home offers a card to try Parakeet later.
///
/// WHY KEYS OF THEIR OWN and not `speechEngineChoice`: the choice says what dictates NOW,
/// and that stays Apple until the switch. These say what was offered and promised, so they
/// must not survive the user taking the decision themselves: any engine picked on the
/// Models page clears them (`recordModelsPageChoice`).
public enum ParakeetHandoff {

    /// Where the onboarding's offer stands, apart from the promise itself (the marker).
    public enum Offer: String, Sendable {
        /// Offered at the language step; the user has not answered yet. Nothing downloads.
        /// (Builds before 2026-12-01 had started the download by then.)
        case awaitingChoice
        /// The user answered « Rester sur Apple ».
        case declined
    }

    /// The user's answer on the last onboarding screen.
    public enum Choice: Sendable {
        case parakeet
        case apple
    }

    // MARK: - The promise

    /// Whether the user chose Parakeet and the switch has not happened yet.
    public static func isPending(in defaults: UserDefaults) -> Bool {
        defaults.bool(forKey: SharedKeys.parakeetHandoffPending)
    }

    public static func offer(in defaults: UserDefaults) -> Offer? {
        defaults.string(forKey: SharedKeys.parakeetOffer).flatMap(Offer.init(rawValue:))
    }

    /// The language step offers Parakeet behind Apple's model. Nothing downloads and nothing
    /// is promised yet: the last onboarding screen asks.
    public static func markOffered(in defaults: UserDefaults) {
        defaults.removeObject(forKey: SharedKeys.parakeetHandoffPending)
        defaults.set(Offer.awaitingChoice.rawValue, forKey: SharedKeys.parakeetOffer)
    }

    /// The user's answer to the offer.
    public static func choose(_ choice: Choice, in defaults: UserDefaults) {
        switch choice {
        case .parakeet:
            defaults.removeObject(forKey: SharedKeys.parakeetOffer)
            defaults.set(true, forKey: SharedKeys.parakeetHandoffPending)
        case .apple:
            defaults.removeObject(forKey: SharedKeys.parakeetHandoffPending)
            defaults.set(Offer.declined.rawValue, forKey: SharedKeys.parakeetOffer)
        }
    }

    /// The onboarding's route no longer downloads Parakeet behind Apple: confirmed again
    /// with another language, or Apple's install failed and the download is the route.
    public static func cancel(in defaults: UserDefaults) {
        defaults.removeObject(forKey: SharedKeys.parakeetHandoffPending)
        defaults.removeObject(forKey: SharedKeys.parakeetOffer)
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
        /// Make Parakeet the engine now.
        case switched
        /// Not now: a dictation, a transcription or a voice note is running. Tried again
        /// when it ends, and at the next return to the foreground.
        case deferred(reason: String)
        /// Nothing to do.
        case skipped(reason: String)
    }

    /// The rule. Never during a dictation or a transcription: swapping the engine under
    /// one would cancel it or transcribe it with another model than the one it started with.
    public static func decideSwitch(isPending: Bool, choice: SpeechEngineChoice, parakeetReady: Bool,
                                    dictationActive: Bool, voiceNotesRunning: Bool) -> SwitchDecision {
        guard isPending else { return .skipped(reason: "noPromise") }
        // A downloaded model already dictates: nothing to take over from. The Models page
        // clears the marker, so this is a stale marker rather than a choice to override.
        guard choice == .apple else { return .skipped(reason: "notOnApple") }
        guard parakeetReady else { return .skipped(reason: "parakeetNotReady") }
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

    /// The switch happened: the promise is kept, and Home (or the onboarding screen still
    /// open) says so once.
    public static func recordSwitch(in defaults: UserDefaults) {
        defaults.removeObject(forKey: SharedKeys.parakeetHandoffPending)
        defaults.set(true, forKey: SharedKeys.parakeetSwitchNoticePending)
    }

    // MARK: - What the user is told

    /// Takes the one-time notice « Parakeet is ready: Dictus now uses it for dictation. »:
    /// true once after the switch, false afterwards.
    public static func takeSwitchNotice(in defaults: UserDefaults) -> Bool {
        guard defaults.bool(forKey: SharedKeys.parakeetSwitchNoticePending) else { return false }
        defaults.removeObject(forKey: SharedKeys.parakeetSwitchNoticePending)
        return true
    }

    /// Whether Home shows the « Try Parakeet » card: the user stayed on Apple at the end of
    /// the onboarding, Apple still dictates, and the card was not closed.
    public static func showsTryParakeetCard(in defaults: UserDefaults, appleDictates: Bool) -> Bool {
        offer(in: defaults) == .declined && appleDictates
            && !defaults.bool(forKey: SharedKeys.tryParakeetCardDismissed)
    }

    public static func dismissTryParakeetCard(in defaults: UserDefaults) {
        defaults.set(true, forKey: SharedKeys.tryParakeetCardDismissed)
    }
}
