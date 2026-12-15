// DictusCore/Sources/DictusCore/Polish/SmartModeAccessibilityActions.swift
// The keyboard fan's rows, offered to VoiceOver as actions on the mic pill (issue #397).
import Foundation

/// Which of the long-press fan's rows the keyboard's mic pill offers as accessibility
/// actions.
///
/// ### Why actions on the mic, and not the fan itself
///
/// VoiceOver takes the long-press-and-drag for itself, and the fan takes no touches by
/// design: `SmartModeFanView` is `allowsHitTesting(false)` so that one gesture tracks
/// the finger from the long press to the release. Its rows are therefore not
/// accessibility elements either, and making them ones would fight the design that makes
/// the drag work for everyone else. A custom action on the pill reaches the same rows
/// from the rotor without touching the gesture.
///
/// ### Same rows as the fan, minus the two that are not choices here
///
/// Built from `SmartModeFanLayout.entries`, the function the fan itself is built from,
/// over the same pinned list and the same gate as `KeyboardSmartModeState.open()`. So the
/// actions are the fan's mode rows in the fan's order — the user's pinned order, or the
/// default pins in a non-subscriber's fan — and nothing is offered where the long press
/// opens nothing. Two rows are treated differently:
///
/// - **Normal becomes "Disarm", and only when something is armed.** With nothing armed
///   Normal is already what runs, and an action that changes nothing is noise in a rotor
///   the user scrolls through one item at a time.
/// - **The Dictus Pro row is left out.** It leads out of the keyboard to the paywall,
///   which is not arming. A non-subscriber still gets the mode actions: invoking one
///   is refused with the fan's own sentence, the way a release on a greyed row is.
///
/// "Disarm" comes last because the arming actions are what the rotor is there for, and
/// VoiceOver reads custom actions in the order they are declared.
///
/// Lives in DictusCore for `SmartModeFanLayout`'s reason: the keyboard target has no
/// test bundle.
public enum SmartModeAccessibilityActions {

    /// The rows to offer, as fan entries, so invoking one goes through the code a
    /// release on that row runs.
    ///
    /// - Parameter pinned: `SmartModeCatalogue.pinnedModes`, in the user's order.
    /// - Parameter armed: `SmartModeStore.armedMode`, the non-mutating read.
    /// - Parameter reason: why no mode may be armed, or nil — `SmartModeArmability.reason`.
    /// - Parameter paywallVisible: `PremiumFlags.paywallVisible`.
    public static func entries(pinned: [SmartMode],
                               armed: SmartMode?,
                               reason: SmartModeUnavailableReason?,
                               paywallVisible: Bool) -> [SmartModeFanEntry] {
        // The gate and the rows are `KeyboardSmartModeState.open()`'s, expression for
        // expression, so the rotor cannot offer what the long press would not.
        guard SmartModeSurface.fanEntryPoint(reason: reason, paywallVisible: paywallVisible) != .hidden else {
            return []
        }
        let fan = SmartModeFanLayout.entries(
            pinned: pinned,
            armed: armed,
            offersProUpgrade: SmartModeSurface.sellsPro(reason: reason, paywallVisible: paywallVisible)
        )
        let modes = fan.filter { $0.smartMode != nil }
        let disarm: [SmartModeFanEntry] = armed != nil && fan.contains(.normal) ? [.normal] : []
        return modes + disarm
    }
}
