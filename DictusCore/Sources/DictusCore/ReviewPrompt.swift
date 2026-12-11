// DictusCore/Sources/DictusCore/ReviewPrompt.swift
// When DictusApp asks the system for an App Store rating (#448).
import Foundation

/// Whether DictusApp may ask the system for a rating now (`requestReview`, StoreKit).
///
/// WHY IN DICTUSCORE: the call is one line, the moment is the whole issue (#448). The
/// moment is a rule, and a rule is tested here, without StoreKit or a running app.
///
/// WHAT THE APP CANNOT KNOW: whether the system showed the sheet, or what the user did
/// with it. Apple shows it at most three times in 365 days per person and app, and may
/// show it zero times; on TestFlight never. So nothing here branches on an outcome, and
/// the only guard of our own is once per version.
public enum ReviewPrompt {

    // MARK: - Inputs

    /// How much the user has really dictated, from `DictationTally` (#726).
    public struct Usage: Equatable, Sendable {
        /// Distinct local days with at least one dictated word.
        public let daysWithDictation: Int
        /// Words dictated over all those days.
        public let words: Int

        public init(daysWithDictation: Int, words: Int) {
            self.daysWithDictation = daysWithDictation
            self.words = words
        }
    }

    /// Why the app is in the foreground this time.
    public enum ForegroundReason: Equatable, Sendable {
        /// The user opened Dictus: icon, app switcher, Spotlight. Nothing waits elsewhere.
        case voluntaryVisit
        /// A dictation started from the keyboard brought the app forward (#23). The user
        /// wants their text back in the app they were writing in, through « < Back ».
        case keyboardDictation
        /// Any other link: the voice note Live Activity, the keyboard's Pro entry, the
        /// recovered transcription banner. The user came for that screen, not to linger.
        case otherLink
    }

    // MARK: - Thresholds

    /// At least three distinct days with a dictation.
    ///
    /// WHY THREE: one day is a try, two can be the same evening on both sides of midnight.
    /// Coming back on a third day is the first sign Dictus is in someone's routine, and it
    /// still reaches a person who tries it for a week and stops, which is the point of
    /// asking at all (the issue's open question).
    public static let minimumDaysWithDictation = 3

    /// At least 300 words dictated in total.
    ///
    /// WHY 300: about two minutes of speech, or some twenty short messages. Enough that
    /// the person has seen Dictus get real sentences right, not a test phrase or two; low
    /// enough that three days of light use reach it. Words, not dictation counts, because
    /// `DictationTally` counts words and words are what a failed or empty dictation never adds.
    public static let minimumWords = 300

    /// The moment the app is in when it considers asking.
    public struct Moment: Equatable, Sendable {
        /// Why the app came forward this time.
        public let foregroundReason: ForegroundReason
        /// A dictation is recording, transcribing or being handed off.
        public let dictationInProgress: Bool
        /// This process launched before onboarding was complete. The whole first launch is
        /// excluded, after onboarding ends included: the user has not lived with Dictus yet.
        public let isFirstLaunch: Bool
        /// Onboarding is complete now. False while it is on screen.
        public let onboardingCompleted: Bool

        public init(foregroundReason: ForegroundReason,
                    dictationInProgress: Bool,
                    isFirstLaunch: Bool,
                    onboardingCompleted: Bool) {
            self.foregroundReason = foregroundReason
            self.dictationInProgress = dictationInProgress
            self.isFirstLaunch = isFirstLaunch
            self.onboardingCompleted = onboardingCompleted
        }

        /// Only a voluntary visit, after the first launch, with onboarding done and no
        /// dictation running.
        var allowsAsking: Bool {
            foregroundReason == .voluntaryVisit && !dictationInProgress && !isFirstLaunch && onboardingCompleted
        }
    }

    // MARK: - The rule

    /// Whether to ask for a rating now.
    ///
    /// - Parameters:
    ///   - usage: what `DictationTally` holds for this user.
    ///   - moment: why the app is in front and what it is doing.
    ///   - lastRequestedVersion: the version the app last asked in, nil if never.
    ///   - currentVersion: the running marketing version (`CFBundleShortVersionString`).
    public static func shouldRequest(usage: Usage,
                                     moment: Moment,
                                     lastRequestedVersion: String?,
                                     currentVersion: String) -> Bool {
        moment.allowsAsking
            && lastRequestedVersion != currentVersion
            && usage.daysWithDictation >= minimumDaysWithDictation
            && usage.words >= minimumWords
    }

    // MARK: - Reading the tally

    /// The usage stored by `DictationTally`, read from the App Group.
    ///
    /// WHY READ ITS STORE HERE: `DictationTally` sums words over a date range but does not
    /// say on how many days. This reads the same key in the same shape (day key → fields)
    /// and writes nothing. `ReviewPromptTests` writes through `DictationTally.record` and
    /// reads back here, so a change to the store's shape fails a test, not a user.
    public static func usage(in defaults: UserDefaults = AppGroup.defaults) -> Usage {
        let days = defaults.dictionary(forKey: SharedKeys.dictationTally) as? [String: [String: Int]] ?? [:]
        let words = days.values.map { $0[DictationTally.wordsField] ?? 0 }
        return Usage(daysWithDictation: words.filter { $0 > 0 }.count, words: words.reduce(0, +))
    }

    // MARK: - Once per version

    /// The key of the version the app last asked in, in DictusApp's own `UserDefaults`.
    ///
    /// WHY NOT THE APP GROUP: only the app asks, so only the app reads it. The App Group
    /// is for state two processes share.
    public static let lastRequestedVersionKey = "dictus.reviewPrompt.lastRequestedVersion"

    /// The version the app last asked in, nil if it never did.
    public static func lastRequestedVersion(in defaults: UserDefaults = .standard) -> String? {
        defaults.string(forKey: lastRequestedVersionKey)
    }

    /// Records that the app asked in `version`. Written when the request is made: the app
    /// cannot know whether the sheet appeared, so asking is what counts.
    public static func recordRequested(version: String, in defaults: UserDefaults = .standard) {
        defaults.set(version, forKey: lastRequestedVersionKey)
    }
}
