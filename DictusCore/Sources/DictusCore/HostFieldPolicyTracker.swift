// DictusCore/Sources/DictusCore/HostFieldPolicyTracker.swift
// Decides the host field policy (#200) across the readings of one field (#1004, #1127).
//
// WHY a tracker and not a fresh `HostFieldPolicy.evaluate` on every reading:
// WhatsApp switches its text view to `autocorrectionType = .no` while the text
// holds an @ mention, and back once the field is empty. Re-reading the traits on
// every text change turned autocorrect off for the rest of the message. Apple's
// keyboard keeps autocorrecting there (checked on device, 2026-11-20), so Dictus
// keeps the policy the field had before the mention.
//
// #1127 widened it from mentions to any mid-field switch: after an iOS paste
// (a tweet in Discord), autocorrect stopped until the keyboard reappeared, and the
// only path in the keyboard that does that is a `.no` reading taken as the field's
// new word (reproduced on a simulator by a host that turns `.no` after its paste).
// Whatever the host's reason, a field that was prose at focus and keeps its
// keyboard and content type is still prose.

import Foundation

public struct HostFieldPolicyTracker {

    /// The `documentIdentifier` the readings belong to.
    private var document: String?
    /// The last reading the tracker honoured in this document; the focus reading
    /// until the field changes its traits other than by a mid-field `.no`.
    private var baseline: HostFieldTraits?
    /// The host turned autocorrection off mid-field, and the tracker ignores it until
    /// the host turns it back on, the document changes or the keyboard reappears. What
    /// the text held when it started only names the hold in the log: a mention (#1004)
    /// or not (#1127). Held so the name survives the mention scrolling out of the
    /// proxy's context window.
    private var hold: Hold?

    /// How the last reading was decided, for the log (#1127). Never user text.
    public private(set) var lastDecision: Decision = .focus

    public enum Hold: String {
        case mention = "after a mention"
        case midField = "mid-field"
    }

    public enum Decision: String {
        /// The field's focus reading: taken as it is.
        case focus
        /// A later reading taken as the field's new policy.
        case adopted
        /// A later reading that turned autocorrection off mid-field, ignored.
        case kept
    }

    public init() {}

    /// The keyboard appeared: the next reading is the field's focus reading.
    public mutating func fieldFocused() {
        baseline = nil
        hold = nil
    }

    /// The policy for one reading of the field.
    ///
    /// - Parameters:
    ///   - document: the proxy's `documentIdentifier`, nil when the host gives none.
    ///   - text: what the proxy shows around the caret, before and after it. Read
    ///     only when a hold starts, to name it, not on every keystroke.
    public mutating func policy(
        for traits: HostFieldTraits,
        document: String?,
        text: @autoclosure () -> String
    ) -> HostFieldPolicy {
        if document != self.document {
            self.document = document
            fieldFocused()
        }
        guard let baseline else {
            self.baseline = traits
            lastDecision = .focus
            return HostFieldPolicy.evaluate(traits)
        }
        if Self.isMidFieldDowngrade(from: baseline, to: traits) {
            let hold = self.hold ?? (HostMention.isPresent(in: text()) ? .mention : .midField)
            self.hold = hold
            lastDecision = .kept
            let kept = HostFieldPolicy.evaluate(baseline)
            return HostFieldPolicy(
                autocorrectAllowed: kept.autocorrectAllowed,
                suggestionsAllowed: kept.suggestionsAllowed,
                textReplacementsAllowed: kept.textReplacementsAllowed,
                reason: "\(kept.reason) (autocorrectionType.no \(hold.rawValue), ignored)"
            )
        }
        hold = nil
        self.baseline = traits
        lastDecision = .adopted
        return HostFieldPolicy.evaluate(traits)
    }

    /// The field turned autocorrection off mid-field and changed nothing that
    /// marks it as a token or secure field. Spell checking may switch off with it:
    /// the device log only shows the first rule that matched.
    static func isMidFieldDowngrade(from baseline: HostFieldTraits, to reading: HostFieldTraits) -> Bool {
        guard !baseline.autocorrectionDisabled, reading.autocorrectionDisabled else { return false }
        guard !reading.isSecureEntry else { return false }
        return reading.keyboard == baseline.keyboard && reading.content == baseline.content
    }
}

/// An @ mention as messaging apps insert it: WhatsApp writes `@⁨Kevin LAGE⁩`, the
/// name wrapped in FIRST STRONG ISOLATE (U+2068) and POP DIRECTIONAL ISOLATE
/// (U+2069). The isolate is accepted on either side of the `@`.
enum HostMention {
    private static let isolateStart: Unicode.Scalar = "\u{2068}"
    private static let isolateEnd: Unicode.Scalar = "\u{2069}"
    private static let at: Unicode.Scalar = "@"

    static func isPresent(in text: String) -> Bool {
        let scalars = Array(text.unicodeScalars)
        for (index, scalar) in scalars.enumerated() where scalar == isolateStart {
            let atBefore = index > 0 && scalars[index - 1] == at
            let atAfter = index + 1 < scalars.count && scalars[index + 1] == at
            guard atBefore || atAfter else { continue }
            let nameStart = index + (atAfter ? 2 : 1)
            guard nameStart < scalars.count,
                  let end = scalars[nameStart...].firstIndex(of: isolateEnd),
                  end > nameStart
            else { continue }
            return true
        }
        return false
    }
}
