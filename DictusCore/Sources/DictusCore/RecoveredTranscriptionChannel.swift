// DictusCore/Sources/DictusCore/RecoveredTranscriptionChannel.swift
// A dictation whose text was produced but never typed, waiting for the user (#860).

import Foundation

/// The text of the last keyboard dictation the document refused, kept until the user
/// opens it in DictusApp, pastes it from the keyboard's pill (#881), or starts another
/// dictation.
///
/// WHY THIS EXISTS: an interrupted dictation (a call, another app taking the mic) is
/// transcribed when DictusApp comes back to the foreground, and by then the keyboard
/// is no longer in front of the field — `polishInsertionRefused reason=off-screen`.
/// The refusal is correct, and since #495 the text reaches the app's "Last
/// transcription" card. But nothing told the user it was there, and the keyboard had
/// already dropped its own short message (`reconciled-timeout`). This is the state the
/// keyboard's persistent banner is drawn from.
///
/// WHY ITS OWN KEY AND NOT `PolishedTextChannel`: that pair is the answer to one
/// hand-off, and the app clears it as it hands the next one over and in its launch
/// sweep. The banner has to outlive both — it stays until the user acts — and the
/// card behind it is `DictationCoordinator.lastResult`, which lives only in memory, so
/// an app relaunched since the dictation has nothing else to show.
///
/// The text is stored rather than a flag pointing at another key for the same reason:
/// the only other copies are in memory or in the Pro-only history.
public enum RecoveredTranscriptionChannel {

    /// Record how a dictation ended. Only a refusal creates the pending state: an
    /// insertion put the text where the user wanted it, and `.nothing` carries no text
    /// (the raw DictusApp holds is that dictation's whole story, told by its own error).
    ///
    /// The time is stored beside the text: the paste pill (#881) offers it for
    /// `pasteWindow` from that moment.
    ///
    /// - Parameter handedOffAt: when DictusApp handed the dictation over, seconds since 1970.
    ///   One from before "Clear history" is not stored (#933).
    public static func note(_ ending: PolishedTextChannel.Ending,
                            handedOffAt: TimeInterval? = nil,
                            clearNumber: Int? = nil,
                            in defaults: UserDefaults = AppGroup.defaults,
                            now: Date = Date()) {
        guard case .refused(let text) = ending,
              !ClearHistory.wasCleared(handedOffAt: handedOffAt, in: defaults) else { return }
        store(text, unappliedMode: nil, in: defaults, now: now)
    }

    /// Record a claimed dictation that ended with nothing typed: expired, or withdrawn (#933).
    ///
    /// `PendingDictation.recovery` decides here as it does for an insertion: the raw of an
    /// armed Smart Mode is kept, with the mode's name, and is never offered for pasting as
    /// if the mode had run.
    public static func note(unfinished pending: PendingDictation,
                            in defaults: UserDefaults = AppGroup.defaults,
                            now: Date = Date()) {
        guard !ClearHistory.wasCleared(handedOffAt: pending.handedOffAt ?? pending.claimedAt, in: defaults) else { return }
        switch pending.recovery {
        case .insert(let text):
            store(text, unappliedMode: nil, claimedAt: pending.claimedAt, in: defaults, now: now)
        case .refuse(let mode):
            store(pending.raw, unappliedMode: mode, claimedAt: pending.claimedAt, in: defaults, now: now)
        }
    }

    /// Everything about the waiting text, from one read of the App Group.
    public struct Waiting {
        public let text: String
        /// Nil for a text stored before the paste pill existed.
        let storedAt: TimeInterval?
        /// The Smart Mode the text was dictated for and did not go through.
        public let unappliedMode: (identifier: String, displayName: String)?
    }

    private enum Field {
        static let text = "text"
        static let storedAt = "storedAt"
        static let modeIdentifier = "modeIdentifier"
        static let modeName = "modeName"
        /// `PendingDictation.claimedAt` of the unfinished dictation the text comes from.
        static let claimedAt = "claimedAt"
    }

    /// One key, so the other process reads all of it or none: with a key per value, a raw text
    /// was readable, and pasteable, before the mode it had not gone through (#933).
    private static func store(_ text: String, unappliedMode mode: SmartMode?, claimedAt: TimeInterval? = nil,
                              in defaults: UserDefaults, now: Date) {
        guard !text.isEmpty else { return }
        var record: [String: Any] = [Field.text: text, Field.storedAt: now.timeIntervalSince1970]
        if let mode {
            record[Field.modeIdentifier] = mode.id
            record[Field.modeName] = mode.displayName
        }
        record[Field.claimedAt] = claimedAt
        defaults.set(record, forKey: SharedKeys.recoveredTranscriptionRecord)
        removeOldKeys(in: defaults)
        defaults.synchronize()
    }

    /// The record, or what a version before it left in the two old keys.
    public static func waiting(in defaults: UserDefaults = AppGroup.defaults) -> Waiting? {
        guard let record = defaults.dictionary(forKey: SharedKeys.recoveredTranscriptionRecord),
              let text = record[Field.text] as? String else {
            return defaults.string(forKey: SharedKeys.recoveredTranscription).map {
                Waiting(text: $0, storedAt: defaults.object(forKey: SharedKeys.recoveredTranscriptionStoredAt) as? Double,
                        unappliedMode: nil)
            }
        }
        var mode: (String, String)?
        if let identifier = record[Field.modeIdentifier] as? String {
            mode = (identifier, record[Field.modeName] as? String ?? identifier)
        }
        return Waiting(text: text, storedAt: record[Field.storedAt] as? Double, unappliedMode: mode)
    }

    private static func removeOldKeys(in defaults: UserDefaults) {
        defaults.removeObject(forKey: SharedKeys.recoveredTranscription)
        defaults.removeObject(forKey: SharedKeys.recoveredTranscriptionStoredAt)
    }

    /// The Smart Mode the waiting text was dictated for and did not go through, or nil.
    public static func unappliedMode(
        in defaults: UserDefaults = AppGroup.defaults
    ) -> (identifier: String, displayName: String)? {
        waiting(in: defaults)?.unappliedMode
    }

    /// The text waiting for the user, or nil when there is none.
    public static func current(in defaults: UserDefaults = AppGroup.defaults) -> String? {
        waiting(in: defaults)?.text
    }

    /// Drop the pending text. Called when a dictation starts: the banner describes the
    /// previous one, and a new dictation is the user moving on.
    public static func clear(in defaults: UserDefaults = AppGroup.defaults) {
        // DictusApp died between offering this text and dropping the dictation's record: its
        // next launch would offer again a text the user has had.
        if let claimedAt = defaults.dictionary(forKey: SharedKeys.recoveredTranscriptionRecord)?[Field.claimedAt] as? Double,
           PendingDictationChannel.current(in: defaults)?.claimedAt == claimedAt {
            PendingDictationChannel.clear(in: defaults)
        }
        // The record last: while it is there it wins, so no older text shows in between.
        removeOldKeys(in: defaults)
        defaults.removeObject(forKey: SharedKeys.recoveredTranscriptionRecord)
        defaults.synchronize()
    }

    /// Read the pending text and drop it. Called by DictusApp when the banner opens it:
    /// from then on the card holds it, and the banner has done its job.
    public static func take(in defaults: UserDefaults = AppGroup.defaults) -> String? {
        let text = current(in: defaults)
        if text != nil { clear(in: defaults) }
        return text
    }

    // MARK: - The paste pill (#881)

    /// How long the keyboard offers to paste the text. Hex's figure, and a choice rather
    /// than a measurement: long enough for a short call, short enough that the text does
    /// not follow the user into an unrelated app for the rest of the day. Past it the text
    /// stays in the channel, and DictusApp's "Last transcription" card still shows it.
    public static let pasteWindow: TimeInterval = 600

    /// The text the pill may paste, or nil when there is none or it is older than
    /// `pasteWindow`. A text with no stored time predates the pill and is never offered, nor
    /// is one whose Smart Mode did not run.
    public static func pasteable(in defaults: UserDefaults = AppGroup.defaults, now: Date = Date()) -> String? {
        waiting(in: defaults).flatMap { pasteable($0, now: now) }
    }

    private static func pasteable(_ waiting: Waiting, now: Date) -> String? {
        guard waiting.unappliedMode == nil, let remaining = remainingPasteTime(waiting, now: now),
              remaining > 0 else { return nil }
        return waiting.text
    }

    /// Seconds until the pill expires, nil when no text with a stored time is waiting.
    /// Negative once it has expired.
    public static func remainingPasteTime(in defaults: UserDefaults = AppGroup.defaults,
                                          now: Date = Date()) -> TimeInterval? {
        waiting(in: defaults).flatMap { remainingPasteTime($0, now: now) }
    }

    private static func remainingPasteTime(_ waiting: Waiting, now: Date) -> TimeInterval? {
        waiting.storedAt.map { $0 + pasteWindow - now.timeIntervalSince1970 }
    }

    /// What the keyboard's centre slot offers for the waiting text.
    ///
    /// - Parameter pastes: `KeyboardFeatureSettings.isPasteTranscriptionEffective`. Off,
    ///   the #860 banner as it always was: no time limit, a tap opens the app. That is
    ///   also what a text whose Smart Mode did not run gets, on or off.
    public static func offer(in defaults: UserDefaults = AppGroup.defaults,
                             pastes: Bool,
                             now: Date = Date()) -> RecoveredTranscriptionOffer {
        guard let waiting = waiting(in: defaults) else { return .none }
        guard pastes, waiting.unappliedMode == nil else { return .openInApp }
        return pasteable(waiting, now: now) == nil ? .none : .paste
    }
}

/// What the keyboard shows for a dictation it could not type.
public enum RecoveredTranscriptionOffer: Equatable, Sendable {
    /// Nothing is waiting, or the paste window has passed.
    case none
    /// "Dictation interrupted. Your text is in the Dictus app." (#860).
    case openInApp
    /// "Paste transcription" (#881): a tap types the text into the current field.
    case paste
}
