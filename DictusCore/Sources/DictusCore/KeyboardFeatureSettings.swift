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
/// The keyboard reads swipe typing, spatial autocorrect, Adaptive touch, the bilingual check
/// (with its partner language), Apple's dictionary in English, the English capital I, the
/// English context choice, the letter before the apostrophe, the paste pill, the suggestion
/// bar's look and the delete swipe from here.
///
/// WHY "absent means default" is also what keeps a user's choice when a default changes
/// (2.1 turned nine of them on): a switch the user flipped is stored, true or false, and a
/// stored value always wins; only a key that was never written follows the new default.
/// Nothing writes these keys but the switches themselves (`@AppStorage` writes on a flip,
/// never on a read) and the Debug launch arguments.
///
/// Seven of them have no switch in a Release build (Pierre, 2026-11-30, after build 52:
/// the Keyboard page was too busy): see `alwaysOnInRelease(_:in:)`. All of them, those seven
/// included, act only while the general Autocorrect switch lets a space correct
/// (`autocorrectRuns(hostAllowsAutocorrect:)`).
public struct KeyboardFeatureSettings {

    /// The value of each switch on an install that never touched it. The single source of
    /// truth: neither the app's screen nor the keyboard writes a default of its own.
    public enum Defaults {
        /// On for everyone since 2.1 (Pierre, 2026-11-29, validated on build 51), like every
        /// default below marked "2.1": the switch moved from Experiments to the Keyboard page.
        public static let spatialAutocorrect = true
        /// Still an experiment: off, and on the Experiments page only.
        public static let adaptiveTouch = false
        /// Off, and a Debug-only switch (#1178): Apple's iPad keyboard, built step by step
        /// behind it (docs/research/ipad-keyboard/README.md, "## Plan").
        public static let iPadLayout = false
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
        /// An experiment (#980): off, on the Experiments page only, until a device test and
        /// the bench say otherwise.
        public static let retroactiveCorrection = false
        /// An experiment (#950, Pierre, 2026-12-11): off, on the Experiments menu only (test
        /// builds), until a device test says the second finger no longer moves the cursor.
        public static let trackpadOwnFinger = false
        /// An experiment (#1279, Pierre, 2026-12-16): off, on the Experiments menu only (test
        /// builds), until a device test says fast drags and slants feel like Apple's.
        public static let trackpadApplePace = false
        /// An experiment (#1089, touch study of 2026-12-15): off, on the Experiments menu only
        /// (test builds), until a device test says two thumbs landing together type both letters.
        public static let simultaneousTaps = false
        /// Still an experiment (#1068, Titus, 2026-12-08): off, and on the Experiments page
        /// only. A dictation feature, read by DictusApp.
        public static let spokenNumbersToDigits = false
        /// Off, and a Debug-only switch (#1157, Pierre, 2026-12-07): the iPhone Duo's own key
        /// plane, still to be checked on a device.
        public static let duoKeyPlane = false
        /// Off, and a Debug-only switch of its own (#1158, Pierre, 2026-12-07): the iPhone Duo's
        /// grid heights, which set the keyboard's declared height (#166).
        public static let duoGridHeights = false
        /// Off, on the Experiments menu (#949; Titus, 2026-12-11): `isKeyTargetsEffective`.
        public static let keyTargets = false
        /// Joined (#1190): the ☰ panel's choice before the user makes one. No switch gates it
        /// any more (Pierre, 2026-12-14): every foldable iPhone offers the choice.
        public static let duoSplitSelected = false
        /// Off: the stats ship in 2.1.1 at the earliest (#728).
        public static let dictationStats = false
    }

    private let store: UserDefaults
    private let channel: BuildChannel
    private let configuration: BuildConfiguration

    /// - Parameters:
    ///   - store: where the switches live; the App Group in both targets, a scratch suite
    ///     in tests.
    ///   - channel: the build the binary comes from, which decides whether the
    ///     Experiments page exists. Injectable so tests can play each channel.
    ///   - configuration: Debug or Release, which decides whether seven features follow
    ///     their switch (`alwaysOnInRelease(_:in:)`). Injectable so tests can play both.
    public init(
        store: UserDefaults = AppGroup.defaults,
        channel: BuildChannel = .current,
        configuration: BuildConfiguration = .current
    ) {
        self.store = store
        self.channel = channel
        self.configuration = configuration
    }

    // MARK: - Switches
    //
    // `nonmutating set`: the struct holds no value of its own, only a reference to the
    // store, so writing a switch does not change the struct and works on a `let`.

    /// The general Autocorrect switch (Frappe › Correction automatique). Its key predates
    /// this type, so it is not in `Defaults`; on when never touched, as it has always been.
    public var autocorrect: Bool {
        get { bool(SharedKeys.autocorrectEnabled, default: true) }
        nonmutating set { store.set(newValue, forKey: SharedKeys.autocorrectEnabled) }
    }

    public var spatialAutocorrect: Bool {
        get { bool(SharedKeys.keyboardSpatialAutocorrect, default: Defaults.spatialAutocorrect) }
        nonmutating set { store.set(newValue, forKey: SharedKeys.keyboardSpatialAutocorrect) }
    }

    /// The user's choice only. Whether it has an effect is `isAdaptiveTouchEffective`.
    public var adaptiveTouch: Bool {
        get { bool(SharedKeys.keyboardAdaptiveTouch, default: Defaults.adaptiveTouch) }
        nonmutating set { store.set(newValue, forKey: SharedKeys.keyboardAdaptiveTouch) }
    }

    /// The « Clavier iPad » switch, the stored choice only. Whether it acts is
    /// `isIPadLayoutEffective(on:)`.
    public var iPadLayout: Bool {
        get { bool(SharedKeys.keyboardIPadLayout, default: Defaults.iPadLayout) }
        nonmutating set { store.set(newValue, forKey: SharedKeys.keyboardIPadLayout) }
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

    /// The user's choice only. Whether it has an effect is `isRetroactiveCorrectionEffective`.
    public var retroactiveCorrection: Bool {
        get { bool(SharedKeys.keyboardRetroactiveCorrection, default: Defaults.retroactiveCorrection) }
        nonmutating set { store.set(newValue, forKey: SharedKeys.keyboardRetroactiveCorrection) }
    }

    /// The user's choice only. Whether it acts is `isTrackpadOwnFingerEffective`.
    public var trackpadOwnFinger: Bool {
        get { bool(SharedKeys.keyboardTrackpadOwnFinger, default: Defaults.trackpadOwnFinger) }
        nonmutating set { store.set(newValue, forKey: SharedKeys.keyboardTrackpadOwnFinger) }
    }

    /// The user's choice only. Whether it acts is `isTrackpadApplePaceEffective`.
    public var trackpadApplePace: Bool {
        get { bool(SharedKeys.keyboardTrackpadApplePace, default: Defaults.trackpadApplePace) }
        nonmutating set { store.set(newValue, forKey: SharedKeys.keyboardTrackpadApplePace) }
    }

    /// The user's choice only. Whether it acts is `isSimultaneousTapsEffective`.
    public var simultaneousTaps: Bool {
        get { bool(SharedKeys.keyboardSimultaneousTaps, default: Defaults.simultaneousTaps) }
        nonmutating set { store.set(newValue, forKey: SharedKeys.keyboardSimultaneousTaps) }
    }

    /// The user's choice only. Whether it acts is `isSpokenNumbersToDigitsEffective`.
    public var spokenNumbersToDigits: Bool {
        get { bool(SharedKeys.dictationSpokenNumbersToDigits, default: Defaults.spokenNumbersToDigits) }
        nonmutating set { store.set(newValue, forKey: SharedKeys.dictationSpokenNumbersToDigits) }
    }

    /// The user's choice only. Whether it acts is `isDuoKeyPlaneEffective`.
    public var duoKeyPlane: Bool {
        get { bool(SharedKeys.keyboardDuoKeyPlane, default: Defaults.duoKeyPlane) }
        nonmutating set { store.set(newValue, forKey: SharedKeys.keyboardDuoKeyPlane) }
    }

    /// The user's choice only. Whether it acts is `isDuoGridHeightsEffective`.
    public var duoGridHeights: Bool {
        get { bool(SharedKeys.keyboardDuoGridHeights, default: Defaults.duoGridHeights) }
        nonmutating set { store.set(newValue, forKey: SharedKeys.keyboardDuoGridHeights) }
    }

    /// The user's choice only. Whether it acts is `isKeyTargetsEffective`.
    public var keyTargets: Bool {
        get { bool(SharedKeys.keyboardKeyTargets, default: Defaults.keyTargets) }
        nonmutating set { store.set(newValue, forKey: SharedKeys.keyboardKeyTargets) }
    }

    /// The ☰ panel's « Séparé » (true) or « Joint » (false). It splits the keyboard only on the
    /// Duo open upright (`DuoSplitKeyboard.applies`); nothing else reads it.
    public var duoSplitSelected: Bool {
        get { bool(SharedKeys.keyboardDuoSplitSelected, default: Defaults.duoSplitSelected) }
        nonmutating set { store.set(newValue, forKey: SharedKeys.keyboardDuoSplitSelected) }
    }

    /// Not a keyboard feature: the dictation stats on Home (#728). Here because this type
    /// owns the Experiments page's switches and the rule that turns them off outside a
    /// test build; a second type would be a second copy of that rule.
    public var dictationStats: Bool {
        get { bool(SharedKeys.experimentDictationStats, default: Defaults.dictationStats) }
        nonmutating set { store.set(newValue, forKey: SharedKeys.experimentDictationStats) }
    }

    // MARK: - Rules

    /// Whether Adaptive touch acts: its Experiments switch, off by default and the user's
    /// choice on every build since 2.1 (Pierre, 2026-12-02), and only while spatial
    /// autocorrect acts too — it moves the key centres the spatial decoder reads, so
    /// without the decoder it has nothing to act on. The decoder as it acts
    /// (`isSpatialAutocorrectEffective`), not its stored switch: in Release the decoder is
    /// always on, whatever is stored. The keyboard reads it at each appearance
    /// (`AdaptiveTouchRuntime.refresh`).
    public var isAdaptiveTouchEffective: Bool {
        Self.experiment(adaptiveTouch, default: Defaults.adaptiveTouch, on: channel) && isSpatialAutocorrectEffective
    }

    /// Whether dictated numbers are written in digits (`SpokenNumbers`, #1068): its
    /// Experiments switch, off by default. DictusApp reads it once per dictation, right after
    /// the transcript exists (`DictationTranscript.withSpokenNumbers`).
    public var isSpokenNumbersToDigitsEffective: Bool {
        Self.experiment(spokenNumbersToDigits, default: Defaults.spokenNumbersToDigits, on: channel)
    }

    /// Spatial autocorrect as it acts in this build, from a stored value the caller already
    /// holds (the Experiments page's `@AppStorage`): the same rule as
    /// `isSpatialAutocorrectEffective`.
    public static func isSpatialAutocorrectEffective(
        stored: Bool, in configuration: BuildConfiguration = .current
    ) -> Bool {
        alwaysOnInRelease(stored, in: configuration)
    }

    /// The same rule on values the caller already holds — the screen's `@AppStorage`
    /// bindings, which redraw on change where a read of the store would not. The channel
    /// is left out: the screen exists only where the stored switches act.
    public static func isAdaptiveTouchEffective(adaptiveTouch: Bool, spatialAutocorrect: Bool) -> Bool {
        adaptiveTouch && spatialAutocorrect
    }

    /// Whether the next word may correct the word before it (#980): its Experiments switch,
    /// off by default and the user's choice on every build, as adaptive touch's
    /// (`experiment(_:default:on:)`).
    ///
    /// WHY the Experiments page and not the Debug section of #1129: the Debug section holds
    /// features that are always on in Release (`alwaysOnInRelease`), so a switch there would
    /// turn this on for every TestFlight and App Store user. This one is unproven and must
    /// stay off unless the user turns it on.
    public var isRetroactiveCorrectionEffective: Bool {
        Self.experiment(retroactiveCorrection, default: Defaults.retroactiveCorrection, on: channel)
    }

    /// Whether the space-bar trackpad follows only the finger that started it (#950,
    /// `TrackpadFinger`): its Experiments switch, off by default, the user's choice in Debug and
    /// TestFlight builds and its default in the App Store build, as every Experiments switch
    /// (`experiment(_:default:on:)`, `ExperimentsMenu.value`, #1203). Off, the trackpad reads
    /// its touches as develop did before the switch existed.
    ///
    /// WHY the Experiments menu and not `offInRelease`: the fix needs a device test, which
    /// happens on a TestFlight build, where an `offInRelease` switch would do nothing.
    public var isTrackpadOwnFingerEffective: Bool {
        Self.experiment(trackpadOwnFinger, default: Defaults.trackpadOwnFinger, on: channel)
    }

    /// Whether the space-bar trackpad goes at Apple's pace (#1279, `TrackpadCursor.Pace.apple`):
    /// its Experiments switch, off by default, the user's choice in Debug and TestFlight builds
    /// and its default in the App Store build, as every Experiments switch
    /// (`experiment(_:default:on:)`). Off, the trackpad moves as develop did before the switch
    /// existed (`TrackpadCursor.Pace.hex`).
    ///
    /// WHY the Experiments menu and not `offInRelease`: as for #950, the feel of a fast drag is
    /// judged on a device, on a TestFlight build.
    public var isTrackpadApplePaceEffective: Bool {
        Self.experiment(trackpadApplePace, default: Defaults.trackpadApplePace, on: channel)
    }

    /// Whether fingers that land on letters in the same frame each type their letter (#1089,
    /// `PendingKey.isTyped(byLandingOf:typesEveryFinger:)`): its Experiments switch, off by
    /// default, the user's choice in Debug and TestFlight builds and its default in the App
    /// Store build, as every Experiments switch (`experiment(_:default:on:)`). Off, the
    /// keyboard reads a landing as develop did: only the last finger of the frame types.
    ///
    /// WHY the Experiments menu and not `offInRelease`: as for #950, the fix needs a device
    /// test, which happens on a TestFlight build.
    public var isSimultaneousTapsEffective: Bool {
        Self.experiment(simultaneousTaps, default: Defaults.simultaneousTaps, on: channel)
    }

    /// Whether the app shows its Experiments page: on every build since 2.1, the App Store
    /// one included (Pierre, 2026-12-02: adaptive touch ships as an opt-in experiment).
    /// From 2026-11-24 to then it was test builds (Debug, TestFlight) only.
    public var isExperimentsPageVisible: Bool { Self.isExperimentsPageVisible(on: channel) }

    /// The rule behind `isExperimentsPageVisible`. Since #1203 it is `ExperimentsMenu`'s:
    /// test builds (Debug, TestFlight) only, the App Store build never, whatever the summary
    /// above says of 2.1.
    public static func isExperimentsPageVisible(on channel: BuildChannel) -> Bool {
        ExperimentsMenu.isVisible(on: channel)
    }

    // MARK: - Experiments as the keyboard applies them

    /// The settings as the keyboard extension reads them: the channel is the one the app
    /// wrote (`AppDistribution.recordedChannel`), since the extension cannot read its own.
    /// The configuration is the extension's own, which is the app's: both targets are
    /// compiled together.
    public static func forKeyboard(
        store: UserDefaults = AppGroup.defaults,
        configuration: BuildConfiguration = .current
    ) -> KeyboardFeatureSettings {
        KeyboardFeatureSettings(
            store: store, channel: AppDistribution.recordedChannel(in: store), configuration: configuration
        )
    }

    // Since 2.1 (Pierre, 2026-11-29) the features below left the Experiments page. Before
    // 2.1 the App Store build ignored the stored value and acted on the default (then off),
    // because the Experiments page that set it did not exist there. Swipe typing and its
    // trail, the bilingual check and the paste pill act on their switch, on the Keyboard
    // page of every build. The seven marked "Always on in Release" have their switch in
    // Debug builds only (Pierre, 2026-11-30, `alwaysOnInRelease(_:in:)`). The `is…Effective`
    // names stay so the callers in both targets read the same API.

    /// The capsule suggestion bar (#502). It changes how the bar draws its words, never
    /// which words it offers or what space applies. Always on in Release.
    public var isSuggestionCapsulesEffective: Bool { Self.alwaysOnInRelease(suggestionCapsules, in: configuration) }

    /// Swipe typing (#1013).
    public var isSwipeTypingEffective: Bool { swipeTyping }

    /// Spatial autocorrect (#1011, #1105). The keyboard reads it at each appearance
    /// (`SpatialAutocorrect`). Always on in Release.
    public var isSpatialAutocorrectEffective: Bool { Self.alwaysOnInRelease(spatialAutocorrect, in: configuration) }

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
    /// at each appearance (`AppleDictionaryAutocorrect`). Always on in Release.
    public var isAppleDictionaryEffective: Bool { Self.alwaysOnInRelease(appleDictionary, in: configuration) }

    /// The English pronoun's capital (#1103, `EnglishCapitalI`). The keyboard reads it at
    /// each appearance (`DictusKeyboardBridge.refreshExperiments`). Always on in Release.
    public var isEnglishCapitalIEffective: Bool { Self.alwaysOnInRelease(englishCapitalI, in: configuration) }

    /// The letter before the apostrophe (#1079, `ElisionLetter`). The keyboard reads it at
    /// each appearance (`ElisionLetterAutocorrect`). Always on in Release.
    public var isElisionLetterEffective: Bool { Self.alwaysOnInRelease(elisionLetter, in: configuration) }

    /// The English context choice (#1104: `its`/`it's`, `id`/`I'd`, `well`/`we'll` from the
    /// word pairs, `wont` -> `won't`). The keyboard reads it at each appearance
    /// (`DictusKeyboardBridge.refreshExperiments`). Always on in Release.
    public var isEnglishContractionsEffective: Bool { Self.alwaysOnInRelease(englishContractions, in: configuration) }

    /// Everyday French words (#1078, `FrenchEverydayWords`). The keyboard reads it at each
    /// appearance (`AppleDictionaryAutocorrect.refresh`). Always on in Release.
    public var isFrenchEverydayWordsEffective: Bool { Self.alwaysOnInRelease(frenchEverydayWords, in: configuration) }

    // MARK: - Debug-only switches

    /// Whether the Keyboard page shows the switches of the seven features that are always
    /// on in Release (`alwaysOnInRelease(_:in:)`): Debug only.
    public var areDebugOnlySwitchesVisible: Bool { Self.areDebugOnlySwitchesVisible(in: configuration) }

    /// The rule behind `areDebugOnlySwitchesVisible`.
    public static func areDebugOnlySwitchesVisible(in configuration: BuildConfiguration) -> Bool {
        configuration == .debug
    }

    /// One of seven features as it acts: the stored switch in a Debug build, always on in
    /// a Release build (TestFlight and App Store), whatever is stored. The single place
    /// that decides it, for spatial autocorrect, the letter before the apostrophe, everyday
    /// French words, Apple's dictionary in English, the capital I, English contractions and
    /// the new suggestion bar; the keyboard reads their `is…Effective`, which call it, and
    /// the app's page shows their switches only where it returns the stored value.
    ///
    /// WHY Release ignores the stored value instead of deleting it: Pierre decided after
    /// build 52 (2026-11-30) that these are how the keyboard corrects, not options, and took
    /// their switches off the page. A user who had turned one off has no switch left to turn
    /// it back on, so the feature acts. The stored value is neither read nor written here
    /// (`stored` is an autoclosure, evaluated in Debug only), so it is still there if a
    /// switch comes back, and Debug builds keep the switch for tests and the bench.
    ///
    /// "Always on" stays under the general Autocorrect switch: off, a space corrects
    /// nothing (`autocorrectRuns(hostAllowsAutocorrect:)`), these included.
    public static func alwaysOnInRelease(_ stored: @autoclosure () -> Bool, in configuration: BuildConfiguration) -> Bool {
        switch configuration {
        case .debug: return stored()
        case .release: return true
        }
    }

    /// The iPhone Duo key plane (#1157, `KeyPlaneGeometry.forKeyboard`): the stored switch in a
    /// Debug build, off in Release. The keyboard reads it each time it lays out its keys.
    public var isDuoKeyPlaneEffective: Bool { Self.offInRelease(duoKeyPlane, in: configuration) }

    /// The same rule read straight from `store`, for the keyboard's layout pass, which runs
    /// on every page change: a Release build reads nothing at all, not even the channel
    /// `forKeyboard` would read.
    public static func isDuoKeyPlaneEffective(
        store: @autoclosure () -> UserDefaults = AppGroup.defaults,
        in configuration: BuildConfiguration = .current
    ) -> Bool {
        offInRelease(
            store().object(forKey: SharedKeys.keyboardDuoKeyPlane) as? Bool ?? Defaults.duoKeyPlane,
            in: configuration
        )
    }

    /// The iPhone Duo grid heights (#1158, `DuoGridHeight`): the stored switch in a Debug
    /// build, off in Release. The keyboard reads it each time it computes its height.
    ///
    /// WHY a switch of its own and not « Disposition iPhone Duo » (#1157): this one moves the
    /// declared height (#166), the zone that has regressed three times, and the key plane does
    /// not. Apart, a device test can turn the heights off and keep the plane, and tell which
    /// of the two a fault comes from; each one alone is safe (the plane falls back to its even
    /// grid where the grid is too short, and a taller grid keeps its keys at the bottom).
    public var isDuoGridHeightsEffective: Bool { Self.offInRelease(duoGridHeights, in: configuration) }

    /// The same rule read straight from `store`, for the keyboard's height computation: a
    /// Release build reads nothing at all.
    public static func isDuoGridHeightsEffective(
        store: @autoclosure () -> UserDefaults = AppGroup.defaults,
        in configuration: BuildConfiguration = .current
    ) -> Bool {
        offInRelease(
            store().object(forKey: SharedKeys.keyboardDuoGridHeights) as? Bool ?? Defaults.duoGridHeights,
            in: configuration
        )
    }

    /// A Debug-only switch for a change still being checked: the stored switch in a Debug
    /// build, off in a Release build (TestFlight and App Store), whatever is stored. The
    /// opposite of `alwaysOnInRelease(_:in:)`, which is for features that ship.
    ///
    /// WHY off rather than the stored value: the switch is shown in Debug builds only, so a
    /// Release build must behave as if nobody had touched it, byte for byte as before the
    /// change. `stored` is an autoclosure, so Release never reads the store.
    public static func offInRelease(_ stored: @autoclosure () -> Bool, in configuration: BuildConfiguration) -> Bool {
        switch configuration {
        case .debug: return stored()
        case .release: return false
        }
    }

    /// Whether a space may correct the word at all: the general Autocorrect switch, and a
    /// field that allows it (`HostFieldPolicy`). The keyboard's space path asks this before
    /// any correction runs, so with the switch off none of the features above acts,
    /// whatever their `is…Effective` says, in Debug as in Release.
    public func autocorrectRuns(hostAllowsAutocorrect: Bool) -> Bool {
        autocorrect && hostAllowsAutocorrect
    }

    /// Key-target resizing (#949) as it acts, by the Experiments menu's rule
    /// (`ExperimentsMenu.value`, #1203): the stored switch in a Debug or TestFlight build, its
    /// default (off) in the App Store build, whatever is stored. Its switch is on the
    /// Experiments menu. The keyboard reads it at each appearance, never per tap.
    public var isKeyTargetsEffective: Bool { Self.experiment(keyTargets, default: Defaults.keyTargets, on: channel) }

    /// The dictation stats (#728) as they act, by the Experiments menu's rule
    /// (`ExperimentsMenu.value`, #1203): the stored switch in a Debug or TestFlight build, its
    /// default (off) in the App Store build, whatever is stored. Read by the app only.
    public var isDictationStatsEffective: Bool {
        Self.experiment(dictationStats, default: Defaults.dictationStats, on: channel)
    }

    /// An Experiments switch as it acts: `stored` in a test build, `fallback` (its default)
    /// in the App Store build, whatever is stored (`ExperimentsMenu.value`, #1203). For a
    /// feature still on the Experiments page; none of the 2.1 features goes through it any more.
    public static func experiment(_ stored: Bool, default fallback: Bool, on channel: BuildChannel) -> Bool {
        ExperimentsMenu.value(stored, default: fallback, on: channel)
    }

    // MARK: - iPad keyboard

    /// Whether the keyboard draws Apple's iPad keyboard (#1178, `PadKeyboardGeometry`): the
    /// « Clavier iPad » switch, on iPad hardware, in a Debug build. Nothing reads it yet; the
    /// keyboard starts to in K2 of the plan (docs/research/ipad-keyboard/README.md).
    public func isIPadLayoutEffective(on device: DeviceCapabilities) -> Bool {
        Self.isIPadLayoutEffective(store: store, on: device, in: configuration)
    }

    /// The same rule read straight from `store`, for the keyboard's layout pass. The model is
    /// « Disposition iPhone Duo »'s (#1161), plus the hardware:
    ///
    /// - Not an iPad (`DeviceCapabilities.isIPad`, the identifier rule `HideKeyboardKey`
    ///   uses): false, and the store is not read. Every iPhone keeps today's path, whatever
    ///   is stored and whatever the build.
    /// - A Release build (TestFlight and App Store): false, whatever is stored, and the store
    ///   is not read either: the switch is shown in Debug builds only, so a Release build
    ///   behaves as if nobody had touched it.
    /// - A Debug build on an iPad: the stored switch, off when never written.
    ///
    /// WHY the hardware and not `userInterfaceIdiom`: the idiom follows the host app, `.phone`
    /// in an iPhone-only app on an iPad (study, line 10); the identifier says iPad in both.
    ///
    /// `store` is an autoclosure, so the two "false" cases never touch it.
    public static func isIPadLayoutEffective(
        store: @autoclosure () -> UserDefaults = AppGroup.defaults,
        on device: DeviceCapabilities,
        in configuration: BuildConfiguration = .current
    ) -> Bool {
        guard device.isIPad else { return false }
        switch configuration {
        case .debug: return store().object(forKey: SharedKeys.keyboardIPadLayout) as? Bool ?? Defaults.iPadLayout
        case .release: return false
        }
    }

    // MARK: - Partner language

    /// The second language the bilingual check types alongside `keyboard`: the user's
    /// choice when the engine pairs it with `keyboard`, otherwise
    /// `defaultPartnerLanguage(for:)` when it is implied (`isPartnerImplied(for:)`) or the
    /// user shows they type it (`showsTyping(_:)`). Nil on a keyboard the engine pairs with
    /// nothing, and on an English keyboard with no sign of French (#1144).
    ///
    /// The stored value is one global key, so it is checked against `keyboard` at each
    /// read: a partner equal to `keyboard` (English picked for French, then the keyboard
    /// switched to English), or one with no engine (Spanish or German, offered on the
    /// Experiments page before French and English were the only pair), reads as no choice.
    /// Nothing is rewritten in the store.
    public func partnerLanguage(for keyboard: SupportedLanguage) -> SupportedLanguage? {
        if let raw = store.string(forKey: SharedKeys.keyboardPartnerLanguage),
           let chosen = SupportedLanguage(rawValue: raw),
           KeyboardLanguagePair.secondaries(for: keyboard).contains(chosen) {
            return chosen
        }
        guard let partner = Self.defaultPartnerLanguage(for: keyboard) else { return nil }
        return Self.isPartnerImplied(for: keyboard) || showsTyping(partner) ? partner : nil
    }

    /// Whether `keyboard`'s default partner applies with no sign from the user: a French
    /// keyboard's English, unchanged (#1111 measures it). An English keyboard's French
    /// needs one (#1144).
    ///
    /// WHY English needs one (#1101 round 2): a fresh install with only English typed with
    /// a French dictionary behind it, which broke 7 correct English words of 706 (`tbh` ->
    /// `Tu`, `idk` -> `Ici`, `texted` -> `textes`). Hex gives a keyboard a partner only from
    /// the languages the user chose (github.com/anomalyco/hex, branch `dev`, `be0fe9fc`,
    /// MIT, Copyright (c) 2026 Christopher Langton, `ios/HEXShared/FullKeyboard/
    /// KeyboardLanguage.swift:1065-1077`, `partner(available:)`).
    public static func isPartnerImplied(for keyboard: SupportedLanguage) -> Bool {
        keyboard == .french
    }

    /// Whether the user told Dictus, somewhere other than the partner itself, that they
    /// type `language`: a keyboard layout chosen for it (`SharedKeys.keyboardLayoutsByLanguage`,
    /// which holds only the layouts a user picked, #272), dictation set to it
    /// (`SharedKeys.transcriptionLanguage`), or the language they said they speak during
    /// onboarding (`SharedKeys.spokenLanguage`).
    ///
    /// WHY these and nothing else: Dictus has one keyboard language at a time and no list
    /// of enabled ones, as Hex has, so these are the only places a user says it. The
    /// keyboard language the user switched away from is not recorded anywhere.
    func showsTyping(_ language: SupportedLanguage) -> Bool {
        if let layouts = store.dictionary(forKey: SharedKeys.keyboardLayoutsByLanguage),
           layouts[language.rawValue] != nil {
            return true
        }
        let dictation = TranscriptionLanguageMode(storedValue: store.string(forKey: SharedKeys.transcriptionLanguage))
        if dictation == .explicit(language) {
            return true
        }
        return store.string(forKey: SharedKeys.spokenLanguage) == language.rawValue
    }

    public func setPartnerLanguage(_ language: SupportedLanguage) {
        store.set(language.rawValue, forKey: SharedKeys.keyboardPartnerLanguage)
    }

    /// The partner each keyboard language takes when it takes one without a choice: the
    /// other half of the only pair the bilingual engine builds (fr + en, #1015). Nil for
    /// Spanish and German, which have no engine pair yet, so the bilingual check is not
    /// offered there. An English keyboard takes it only on a sign that the user types French
    /// (`partnerLanguage(for:)`, #1144).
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
