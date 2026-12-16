// DictusCore/Sources/DictusCore/Polish/SmartModePillModes.swift
// The two Smart Mode facts the keyboard's mic pill states, from one expression (#397).
import Foundation

/// What the keyboard may say about the armed Smart Mode: the setting it may name, and the
/// mode the next dictation actually runs (#423).
///
/// ### Why a type
///
/// The keyboard needs this answer twice, from two different moments. Its surfaces — the
/// bar's name, the pill's badge and VoiceOver value — read a cache that
/// `KeyboardSmartModeState.refresh(status:)` fills. The VoiceOver announcement made when a
/// dictation starts (#397) cannot read that cache: an unpaid trial ends on a clock, which
/// publishes nothing, and a mic tap does not refresh the cache before `markRequested()`,
/// so the cache can still name a mode the dictation is about to skip — and a spoken
/// sentence, unlike a badge, cannot be redrawn by the next refresh. So the announcement
/// resolves the answer from fresh reads at the tap, and both moments go through this
/// function, so they cannot disagree on the rule.
///
/// Lives in DictusCore for `SmartModeFanLayout`'s reason: the keyboard target has no
/// test bundle.
public struct SmartModePillModes: Equatable, Sendable {

    /// The armed mode a surface may name, or nil. Nil while the Smart Mode surface is
    /// hidden (#460): a name in the bar is a surface like any other.
    public let armed: SmartMode?

    /// The armed mode when a dictation starting now would run it, or nil for Normal.
    public let effective: SmartMode?

    public init(armed: SmartMode?, effective: SmartMode?) {
        self.armed = armed
        self.effective = effective
    }

    /// Resolve both facts.
    ///
    /// - Parameter armed: `SmartModeStore.armedMode`, the non-mutating read. Drawing or
    ///   saying something must never disarm, which is the store's stated contract.
    /// - Parameter dictation: `SmartModeAvailability.forDictation`, the expression
    ///   `SmartModeStore.resolveArmedMode()` consults — what a dictation starting now
    ///   resolves against.
    /// - Parameter paywallVisible: `PremiumFlags.paywallVisible`.
    public static func resolve(armed: SmartMode?,
                               dictation: SmartModeArmability,
                               paywallVisible: Bool) -> SmartModePillModes {
        let surfaceIsShown = SmartModeSurface.fanEntryPoint(
            reason: dictation.reason, paywallVisible: paywallVisible
        ) != .hidden
        return SmartModePillModes(
            armed: surfaceIsShown ? armed : nil,
            effective: dictation.isArmable ? armed : nil
        )
    }

    /// Both facts as the App Group and the device say they are right now.
    ///
    /// One `SystemLanguageModel` availability read: fine once per dictation start, not
    /// per layout pass — which is why the surfaces keep their cache.
    public static var current: SmartModePillModes {
        resolve(
            armed: SmartModeStore.armedMode,
            dictation: SmartModeAvailability.forDictation,
            paywallVisible: PremiumFlags.paywallVisible
        )
    }
}
