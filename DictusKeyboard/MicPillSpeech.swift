// DictusKeyboard/MicPillSpeech.swift
// What VoiceOver says about the keyboard's mic pill (issue #397).
import Foundation
import DictusCore

/// The words VoiceOver reads for the mic pill: its label, its value, its Smart Mode
/// actions and the announcements those actions make.
///
/// One place for all of them because they are one vocabulary. The value names the
/// armed mode with the phrase the dictation-start announcement uses, and the action
/// names use the spoken mode name the value uses, so a user hears the same words for
/// the same thing wherever the rotor or the focus takes them.
///
/// The strings live in the keyboard's catalog for `SmartMode.localizedDisplayName`'s
/// reason: DictusCore ships none, so `AnimatedMicButton` takes them as parameters.
enum MicPillSpeech {

    /// The pill's label.
    static var label: String {
        String(
            localized: "Dictation",
            comment: "VoiceOver label of the keyboard's mic pill (#397)."
        )
    }

    /// The pill's value: where the dictation is, then the armed mode if there is one.
    ///
    /// - Parameter armed: `KeyboardSmartModeState.armedMode`, the setting.
    /// - Parameter effective: `KeyboardSmartModeState.effectiveMode`, what will run.
    static func value(status: DictationStatus, armed: SmartMode?, effective: SmartMode?) -> String {
        [statusPhrase(status), modePhrase(armed: armed, effective: effective)]
            .compactMap { $0 }
            .joined(separator: ", ")
    }

    /// The armed mode as VoiceOver says it, or nil for Normal.
    ///
    /// Two facts, as the bar draws them (#423): the mode that will run is named plainly,
    /// and a mode that is armed but will not run is named with the word the fan's tag
    /// uses for it. Saying only the first would hide the user's choice; saying the
    /// second plainly would claim a mode the dictation is about to skip.
    static func modePhrase(armed: SmartMode?, effective: SmartMode?) -> String? {
        if let effective {
            return String(
                localized: "Smart Mode: \(spokenName(of: effective))",
                comment: "VoiceOver: the Smart Mode the next dictation runs, read as the mic pill's value and announced when a dictation starts (#397). The placeholder is the mode's name."
            )
        }
        guard let armed else { return nil }
        return String(
            localized: "Smart Mode: \(spokenName(of: armed)), inactive",
            comment: "VoiceOver: the armed Smart Mode when it will not run and the dictation goes in as Normal (#397, #423). The placeholder is the mode's name."
        )
    }

    /// The rotor's name for a fan row offered as an action on the pill.
    ///
    /// Normal is "Disarm" rather than "Normal": in the rotor it is only offered while a
    /// mode is armed (`SmartModeAccessibilityActions`), and what it does is take that
    /// mode off.
    static func actionName(for entry: SmartModeFanEntry) -> String {
        guard let mode = entry.smartMode else {
            return String(
                localized: "Disarm",
                comment: "VoiceOver action on the keyboard's mic pill that clears the armed Smart Mode and returns to Normal dictation (#397)."
            )
        }
        return String(
            localized: "Arm: \(spokenName(of: mode))",
            comment: "VoiceOver action on the keyboard's mic pill that arms a Smart Mode without the long-press gesture (#397). The placeholder is the mode's name."
        )
    }

    /// What VoiceOver says once an action has armed `mode`, or disarmed for nil.
    static func armedAnnouncement(for mode: SmartMode?) -> String {
        guard let mode else {
            return String(
                localized: "Smart Mode disarmed",
                comment: "VoiceOver announcement after the mic pill's Disarm action returned dictation to Normal (#397)."
            )
        }
        return String(
            localized: "\(spokenName(of: mode)) armed",
            comment: "VoiceOver announcement after a mic pill action armed a Smart Mode (#397). The placeholder is the mode's name."
        )
    }

    // MARK: - Pieces

    /// Where the dictation is, in the words the pill's state deserves.
    ///
    /// The resting states share one word because the pill looks and behaves the same
    /// in all three — `.failed` resets to the inviting state, `.ready` is a result
    /// already handed over.
    private static func statusPhrase(_ status: DictationStatus) -> String {
        switch status {
        case .idle, .ready, .failed:
            return String(localized: "Ready", comment: "VoiceOver value of the keyboard's mic pill at rest: a tap starts a dictation (#397).")
        case .requested:
            return String(localized: "Starting", comment: "VoiceOver value of the keyboard's mic pill while a dictation is being started (#397).")
        case .recording:
            return String(localized: "Recording", comment: "VoiceOver value of the keyboard's mic pill while recording (#397).")
        case .transcribing:
            return String(localized: "Transcribing", comment: "VoiceOver value of the keyboard's mic pill while the speech is being transcribed (#397).")
        case .processing:
            return String(localized: "Processing", comment: "VoiceOver value of the keyboard's mic pill while the Smart Mode or polish runs on the transcript (#397).")
        }
    }

    /// The name VoiceOver reads for a mode: the fan's, except a translation, which is
    /// "Translate → EN" rather than an arrow and two letters.
    ///
    /// The keyboard's twin of the app's `HomeSmartModeCopy.spokenName`, with the same
    /// key and the same translations, so the Home mic and the pill say the same name.
    private static func spokenName(of mode: SmartMode) -> String {
        guard mode.id.hasPrefix("translate.") else { return mode.localizedDisplayName }
        return String(
            localized: "Translate \(mode.displayName)",
            comment: "List name of a translation Smart Mode; the placeholder is the arrow and target, e.g. \"→ EN\"."
        )
    }
}
