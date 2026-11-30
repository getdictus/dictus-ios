// DictusCore/Sources/DictusCore/KeyboardFeatureSettings.swift
// The on/off of every keyboard feature, its default, and the rules that combine them.
import Foundation

/// The keyboard features the app's "Clavier" page (and, for those still under test, its
/// "Expériences" page) switch on and off, read by the keyboard extension through the App
/// Group.
///
/// WHY one type in DictusCore rather than a default in each place that reads a key:
/// the app's screen and the keyboard are two processes reading the same key, and a key
/// whose default is written twice ends up with two defaults — the screen shows a switch
/// on while the keyboard behaves as if it were off. Here the default is written once;
/// the screen's `@AppStorage` takes it from `Defaults` instead of a literal:
///
/// ```swift
/// @AppStorage(SharedKeys.keyboardDeleteWordSwipe, store: AppGroup.defaults)
/// private var deleteWordSwipe = KeyboardFeatureSettings.Defaults.deleteWordSwipe
/// ```
///
/// WHY a missing key reads as the default instead of being registered with
/// `UserDefaults.register(defaults:)`: registration lives in one process's memory, so the
/// app and the keyboard would each have to remember to do it before the first read.
/// Reading "absent means default" needs nobody to remember anything, and changing a
/// default later reaches every install that never touched the switch.
///
/// The keyboard reads swipe typing, spatial autocorrect, the bilingual check (with its
/// partner language), Apple's dictionary in English, the English capital I, the English
/// context choice, the letter before the apostrophe, the paste pill, the suggestion bar's
/// look and the delete swipe from here.
///
/// WHY "absent means default" is also what keeps a user's choice when a default changes
/// (2.1 turned nine of them on): a switch the user flipped is stored, true or false, and a
/// stored value always wins; only a key that was never written follows the new default.
/// Nothing writes these keys but the switches themselves (`@AppStorage` writes on a flip,
/// never on a read) and the Debug launch arguments. Adaptive touch has no keyboard code reading
/// its switch on this branch (#1018 adds it).
public struct KeyboardFeatureSettings {

    /// The value of each switch on an install that never touched it. The single source of
    /// truth: neither the app's screen nor the keyboard writes a default of its own.
    public enum Defaults {
        /// On for everyone since 2.1 (Pierre, 2026-11-29, validated on build 51), like every
        /// default below marked "2.1": the switch moved from Experiments to the Keyboard page.
        public static let spatialAutocorrect = true
        /// Still an experiment: off, and on the Experiments page only.
        public static let adaptiveTouch = false
        /// 2.1. Acts on a French or English keyboard only (`bilingualPair(for:)`).
        public static let bilingualAutocorrect = true
        /// On: Pierre's decision, 2026-11-24 (#609).
        public static let deleteWordSwipe = true
        /// 2.1.
        public static let suggestionCapsules = true
        /// 2.1.
        public static let swipeTyping = true
        /// On: the trail only shows while swipe typing is on.
        public static let swipeTrail = true
        /// 2.1.
        public static let pasteTranscription = true
        /// 2.1.
        public static let appleDictionary = true
        /// 2.1.
        public static let englishCapitalI = true
        /// 2.1.
        public static let elisionLetter = true
        /// 2.1.
        public static let englishContractions = true
        /// 2.1 (#1078, Pierre, 2026-11-30).
        public static let frenchEverydayWords = true
        /// Off: the stats ship in 2.1.1 at the earliest (#728).
        public static let dictationStats = false
    }

    private let store: UserDefaults
    private let channel: BuildChannel

    /// - Parameters:
    ///   - store: where the switches live; the App Group in both targets, a scratch suite
    ///     in tests.
    ///   - channel: the build the binary comes from, which decides whether the
    ///     Experiments page exists. Injectable so tests can play each channel.
    public init(store: UserDefaults = AppGroup.defaults, channel: BuildChannel = .current) {
        self.store = store
        self.channel = channel
    }

    // MARK: - Switches
    //
    // `nonmutating set`: the struct holds no value of its own, only a reference to the
    // store, so writing a switch does not change the struct and works on a `let`.

    public var spatialAutocorrect: Bool {
        get { bool(SharedKeys.keyboardSpatialAutocorrect, default: Defaults.spatialAutocorrect) }
        nonmutating set { store.set(newValue, forKey: SharedKeys.keyboardSpatialAutocorrect) }
    }

    /// The user's choice only. Whether it has an effect is `isAdaptiveTouchEffective`.
    public var adaptiveTouch: Bool {
        get { bool(SharedKeys.keyboardAdaptiveTouch, default: Defaults.adaptiveTouch) }
        nonmutating set { store.set(newValue, forKey: SharedKeys.keyboardAdaptiveTouch) }
    }

    public var bilingualAutocorrect: Bool {
        get { bool(SharedKeys.keyboardBilingualAutocorrect, default: Defaults.bilingualAutocorrect) }
        nonmutating set { store.set(newValue, forKey: SharedKeys.keyboardBilingualAutocorrect) }
    }

    public var deleteWordSwipe: Bool {
        get { bool(SharedKeys.keyboardDeleteWordSwipe, default: Defaults.deleteWordSwipe) }
        nonmutating set { store.set(newValue, forKey: SharedKeys.keyboardDeleteWordSwipe) }
    }

    public var suggestionCapsules: Bool {
        get { bool(SharedKeys.keyboardSuggestionCapsules, default: Defaults.suggestionCapsules) }
        nonmutating set { store.set(newValue, forKey: SharedKeys.keyboardSuggestionCapsules) }
    }

    public var swipeTyping: Bool {
        get { bool(SharedKeys.keyboardSwipeTyping, default: Defaults.swipeTyping) }
        nonmutating set { store.set(newValue, forKey: SharedKeys.keyboardSwipeTyping) }
    }

    public var swipeTrail: Bool {
        get { bool(SharedKeys.keyboardSwipeTrail, default: Defaults.swipeTrail) }
        nonmutating set { store.set(newValue, forKey: SharedKeys.keyboardSwipeTrail) }
    }

    public var pasteTranscription: Bool {
        get { bool(SharedKeys.keyboardPasteTranscription, default: Defaults.pasteTranscription) }
        nonmutating set { store.set(newValue, forKey: SharedKeys.keyboardPasteTranscription) }
    }

    public var appleDictionary: Bool {
        get { bool(SharedKeys.keyboardAppleDictionary, default: Defaults.appleDictionary) }
        nonmutating set { store.set(newValue, forKey: SharedKeys.keyboardAppleDictionary) }
    }

    public var englishCapitalI: Bool {
        get { bool(SharedKeys.keyboardEnglishCapitalI, default: Defaults.englishCapitalI) }
        nonmutating set { store.set(newValue, forKey: SharedKeys.keyboardEnglishCapitalI) }
    }

    public var elisionLetter: Bool {
        get { bool(SharedKeys.keyboardElisionLetter, default: Defaults.elisionLetter) }
        nonmutating set { store.set(newValue, forKey: SharedKeys.keyboardElisionLetter) }
    }

    public var englishContractions: Bool {
        get { bool(SharedKeys.keyboardEnglishContractions, default: Defaults.englishContractions) }
        nonmutating set { store.set(newValue, forKey: SharedKeys.keyboardEnglishContractions) }
    }

    public var frenchEverydayWords: Bool {
        get { bool(SharedKeys.keyboardFrenchEverydayWords, default: Defaults.frenchEverydayWords) }
        nonmutating set { store.set(newValue, forKey: SharedKeys.keyboardFrenchEverydayWords) }
    }

    /// Not a keyboard feature: the dictation stats on Home (#728). Here because this type
    /// owns the Experiments page's switches and the rule that turns them off outside a
    /// test build; a second type would be a second copy of that rule.
    public var dictationStats: Bool {
        get { bool(SharedKeys.experimentDictationStats, default: Defaults.dictationStats) }
        nonmutating set { store.set(newValue, forKey: SharedKeys.experimentDictationStats) }
    }

    // MARK: - Rules

    /// Whether Adaptive touch changes anything: it moves the key centres the spatial
    /// decoder reads, so without the decoder it has nothing to act on.
    public var isAdaptiveTouchEffective: Bool {
        Self.isAdaptiveTouchEffective(adaptiveTouch: adaptiveTouch, spatialAutocorrect: spatialAutocorrect)
    }

    /// The same rule on values the caller already holds — the screen's `@AppStorage`
    /// bindings, which redraw on change where a read of the store would not.
    public static func isAdaptiveTouchEffective(adaptiveTouch: Bool, spatialAutocorrect: Bool) -> Bool {
        adaptiveTouch && spatialAutocorrect
    }

    /// Whether the app shows its Experiments page: on a test build (Debug, TestFlight),
    /// never in the App Store build (Pierre, 2026-11-24).
    public var isExperimentsPageVisible: Bool { Self.isExperimentsPageVisible(on: channel) }

    /// The rule behind `isExperimentsPageVisible`.
    ///
    /// WHY `BuildChannel` and not a detection of its own: it already tells a test build
    /// from the App Store one (#861), and every doubt it has resolves to `.appStore` —
    /// here the side that shows nothing. Two detections could disagree on the same
    /// binary; one cannot. Its limits are in `BuildChannel.current`; the one that matters
    /// here is that it is reliable in the app, which is where the page is.
    public static func isExperimentsPageVisible(on channel: BuildChannel) -> Bool {
        switch channel {
        case .testBuild: return true
        case .appStore: return false
        }
    }

    // MARK: - Experiments as the keyboard applies them

    /// The settings as the keyboard extension reads them: the channel is the one the app
    /// wrote (`AppDistribution.recordedChannel`), since the extension cannot read its own.
    public static func forKeyboard(store: UserDefaults = AppGroup.defaults) -> KeyboardFeatureSettings {
        KeyboardFeatureSettings(store: store, channel: AppDistribution.recordedChannel(in: store))
    }

    // Since 2.1 (Pierre, 2026-11-29) the features below are on the Keyboard page, on every
    // build, App Store included: each acts on its switch alone. Before 2.1 the App Store
    // build ignored the stored value and acted on the default (then off), because the
    // Experiments page that set it did not exist there. The `is…Effective` names stay so
    // the callers in both targets read the same API.

    /// The capsule suggestion bar (#502). It changes how the bar draws its words, never
    /// which words it offers or what space applies.
    public var isSuggestionCapsulesEffective: Bool { suggestionCapsules }

    /// Swipe typing (#1013).
    public var isSwipeTypingEffective: Bool { swipeTyping }

    /// Spatial autocorrect (#1011, #1105). The keyboard reads it at each appearance
    /// (`SpatialAutocorrect`).
    public var isSpatialAutocorrectEffective: Bool { spatialAutocorrect }

    /// The bilingual check (#1015). The keyboard reads it at each appearance
    /// (`BilingualAutocorrect`); it types two languages only where `bilingualPair(for:)`
    /// gives a pair, a French or English keyboard.
    public var isBilingualAutocorrectEffective: Bool { bilingualAutocorrect }

    /// The pair the bilingual check types on a `keyboard` keyboard: the keyboard's language
    /// and `partnerLanguage(for:)`. Nil — the monolingual keyboard — while the check does
    /// not act (`isBilingualAutocorrectEffective`), or on a keyboard with no engine pair
    /// yet (`KeyboardLanguagePair`: French and English only, so Spanish and German).
    public func bilingualPair(for keyboard: SupportedLanguage) -> KeyboardLanguagePair? {
        guard isBilingualAutocorrectEffective else { return nil }
        return KeyboardLanguagePair(primary: keyboard, secondary: partnerLanguage(for: keyboard))
    }

    /// The trail. Meaningful only while `isSwipeTypingEffective`.
    public var isSwipeTrailEffective: Bool { swipeTrail }

    /// The paste pill (#881). Read by both processes: the keyboard for the pill and for an
    /// unclaimed hand-off it finds, DictusApp for the one its watchdog gives up on
    /// (`UnclaimedHandoff`). Off is the #860 banner, unchanged.
    public var isPasteTranscriptionEffective: Bool { pasteTranscription }

    /// Apple's dictionary in English (#1102, `AppleDictionaryWords`). The keyboard reads it
    /// at each appearance (`AppleDictionaryAutocorrect`).
    public var isAppleDictionaryEffective: Bool { appleDictionary }

    /// The English pronoun's capital (#1103, `EnglishCapitalI`). The keyboard reads it at
    /// each appearance (`DictusKeyboardBridge.refreshExperiments`).
    public var isEnglishCapitalIEffective: Bool { englishCapitalI }

    /// The letter before the apostrophe (#1079, `ElisionLetter`). The keyboard reads it at
    /// each appearance (`ElisionLetterAutocorrect`).
    public var isElisionLetterEffective: Bool { elisionLetter }

    /// The English context choice (#1104: `its`/`it's`, `id`/`I'd`, `well`/`we'll` from the
    /// word pairs, `wont` -> `won't`). The keyboard reads it at each appearance
    /// (`DictusKeyboardBridge.refreshExperiments`).
    public var isEnglishContractionsEffective: Bool { englishContractions }

    /// Everyday French words (#1078, `FrenchEverydayWords`). The keyboard reads it at each
    /// appearance (`AppleDictionaryAutocorrect.refresh`).
    public var isFrenchEverydayWordsEffective: Bool { frenchEverydayWords }

    /// The dictation stats (#728) as they act. Still an Experiments switch, unlike the 2.1
    /// keyboard features above: off, and unreachable, outside a test build. Read by the
    /// app only.
    public var isDictationStatsEffective: Bool {
        Self.experiment(dictationStats, default: Defaults.dictationStats, on: channel)
    }

    /// An Experiments switch as it acts: `stored` where the page exists, `fallback` where it
    /// does not. For a feature still on the Experiments page; none of the 2.1 features
    /// goes through it any more.
    public static func experiment(_ stored: Bool, default fallback: Bool, on channel: BuildChannel) -> Bool {
        isExperimentsPageVisible(on: channel) ? stored : fallback
    }

    // MARK: - Partner language

    /// The second language the bilingual check types alongside `keyboard`: the user's
    /// choice when the engine pairs it with `keyboard`, otherwise
    /// `defaultPartnerLanguage(for:)`. Nil on a keyboard the engine pairs with nothing.
    ///
    /// The stored value is one global key, so it is checked against `keyboard` at each
    /// read: a partner equal to `keyboard` (English picked for French, then the keyboard
    /// switched to English), or one with no engine (Spanish or German, offered on the
    /// Experiments page before French and English were the only pair), reads as the
    /// default. Nothing is rewritten in the store.
    public func partnerLanguage(for keyboard: SupportedLanguage) -> SupportedLanguage? {
        if let raw = store.string(forKey: SharedKeys.keyboardPartnerLanguage),
           let chosen = SupportedLanguage(rawValue: raw),
           KeyboardLanguagePair.secondaries(for: keyboard).contains(chosen) {
            return chosen
        }
        return Self.defaultPartnerLanguage(for: keyboard)
    }

    public func setPartnerLanguage(_ language: SupportedLanguage) {
        store.set(language.rawValue, forKey: SharedKeys.keyboardPartnerLanguage)
    }

    /// The partner of each keyboard language before the user picks one: the other half of
    /// the only pair the bilingual engine builds (fr + en, #1015). Nil for Spanish and
    /// German, which have no engine pair yet, so the bilingual check is not offered there.
    ///
    /// A `switch` with no `default:` on purpose: adding a language to `SupportedLanguage`
    /// stops the build here until someone decides its partner.
    public static func defaultPartnerLanguage(for keyboard: SupportedLanguage) -> SupportedLanguage? {
        switch keyboard {
        case .french: return .english
        case .english: return .french
        case .spanish, .german: return nil
        }
    }

    // MARK: - Store

    /// The stored Bool, or `fallback` when the key is absent. `UserDefaults.bool(forKey:)`
    /// alone cannot say "absent", it answers false, which is wrong for a default of true.
    private func bool(_ key: String, default fallback: Bool) -> Bool {
        store.object(forKey: key) as? Bool ?? fallback
    }
}
