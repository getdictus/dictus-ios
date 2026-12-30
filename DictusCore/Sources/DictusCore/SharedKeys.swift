// DictusCore/Sources/DictusCore/SharedKeys.swift
import Foundation

/// Centralized UserDefaults keys for App Group shared storage.
/// Using an enum with static properties prevents typo-based bugs.
public enum SharedKeys {
    public static let dictationStatus = "dictus.dictationStatus"
    public static let lastTranscription = "dictus.lastTranscription"
    public static let lastTranscriptionTimestamp = "dictus.lastTranscriptionTimestamp"
    public static let lastError = "dictus.lastError"

    // Model management keys (added for Plan 2.3 transcription pipeline)
    public static let activeModel = "dictus.activeModel"
    public static let modelReady = "dictus.modelReady"
    public static let downloadedModels = "dictus.downloadedModels"
    /// Tri-state model lifecycle: "idle" / "loading" / "ready".
    /// "idle" = no active load in flight, but `modelReady` may still be true.
    /// "loading" = WhisperKit/Parakeet is being loaded into RAM (or compiling/downloading).
    /// "ready" = active model is loaded in RAM and `transcribe()` calls will succeed.
    /// The keyboard reads this to refuse mic taps during load (issue #144).
    public static let modelLoadState = "dictus.modelLoadState"
    /// `[modelIdentifier: installIdentity]` — which models have been loaded in THIS
    /// installation of Dictus (issue #542).
    ///
    /// The three keys above all describe the model FILE, and a downloaded file whose Core
    /// ML cache is cold cannot transcribe for minutes. This is the one that tells the two
    /// apart, and it is the reason the keyboard can refuse a dictation it would otherwise
    /// have lost. Read and written only through `ModelWarmth`.
    public static let modelWarmth = "dictus.modelWarmth"

    // Keyboard-App cross-process contracts (added for Plan 3.1)
    /// Legacy single global keyboard layout, stored as String ("azerty"/"qwerty"/"qwertz").
    /// Since #272 the layout is per dictionary language — see `keyboardLayoutsByLanguage`.
    /// This key is now only *read* by the one-time migration, and kept up to date as a
    /// mirror of the active language's layout so a rollback to a build without #272 finds
    /// the shape the user is on. Nothing else should read or write it.
    public static let keyboardLayout = "dictus.keyboardLayout"
    /// Keyboard layout per dictionary language (#272): `[SupportedLanguage.rawValue: LayoutType.rawValue]`.
    /// An entry means the user explicitly chose that layout for that language; a missing
    /// entry means the language still inherits `SupportedLanguage.defaultLayout` and keeps
    /// tracking it. The presence of the dictionary itself — even empty — is the marker that
    /// the migration from `keyboardLayout` has run. Read and written only through
    /// `KeyboardLayoutPreference`.
    public static let keyboardLayoutsByLanguage = "dictus.keyboardLayoutsByLanguage"
    /// Bool: whether the keyboard draws a persistent digit row above the letter rows (#331).
    /// Default false — absent means off, which is `UserDefaults.bool`'s natural default, so no
    /// migration and no registration is needed and every existing install keeps its geometry.
    /// One global value, not per language: a number row is a hardware habit, not a language one.
    /// Read and written only through `NumberRowPreference`, except for the Settings toggle's
    /// @AppStorage binding — the same split every other preference on that screen uses.
    public static let numberRowEnabled = "dictus.numberRowEnabled"

    // MARK: - Keyboard features
    // One on/off per keyboard feature, written by the app's "Clavier" and "Expériences"
    // screens and read by the keyboard. Defaults and the rules that combine them live in
    // `KeyboardFeatureSettings`, and every read and write goes through it, except the
    // screens' @AppStorage bindings, which take their default from it.
    //
    // WHY no stage in the names ("debug", "experiment"): a feature moves from the
    // Experiments page to the Keyboard page when it earns it, and a key that named the
    // page would have to be migrated on that move, or lie.
    //
    // `autocorrectEnabled`, `hapticsEnabled` and `numberRowEnabled` are keyboard settings
    // too and keep their older names: renaming them would reset every install's choice.

    /// Bool, default false: the space bar reads where the finger landed on each key (#1011).
    public static let keyboardSpatialAutocorrect = "dictus.keyboard.spatialAutocorrect"
    /// Bool, default false: the keyboard also corrects its partner language (#1015).
    public static let keyboardBilingualAutocorrect = "dictus.keyboard.bilingualAutocorrect"
    /// String, a `SupportedLanguage` raw value: the second language the bilingual check
    /// types alongside the keyboard's. Absent, or not paired with the keyboard's language
    /// (its own, or Spanish and German), means no choice: `KeyboardFeatureSettings.partnerLanguage(for:)`
    /// then decides (English for a French keyboard; French for an English one only on a sign
    /// that the user types French, #1144). Written by the Keyboard page's bilingual switch when
    /// it is turned on from an English keyboard.
    public static let keyboardPartnerLanguage = "dictus.keyboard.partnerLanguage"
    /// Bool, default TRUE: sliding left from Delete erases word by word (#609).
    public static let keyboardDeleteWordSwipe = "dictus.keyboard.deleteWordSwipe"
    /// Bool, default false: the suggestion bar drawn as Apple's, a capsule behind the word
    /// space will apply and a capsule undo chip (#502). Display only.
    public static let keyboardSuggestionCapsules = "dictus.keyboard.suggestionCapsules"
    /// Bool, default false: typing a word by sliding across the letters.
    public static let keyboardSwipeTyping = "dictus.keyboard.swipeTyping"
    /// Bool, default true: draws the finger's trail while swipe typing.
    public static let keyboardSwipeTrail = "dictus.keyboard.swipeTrail"
    /// Bool, default false: a dictation the keyboard could not type is offered as a
    /// "Paste transcription" pill, and a hand-off nobody claimed in time is never typed on
    /// its own (#881). See `KeyboardFeatureSettings.isPasteTranscriptionEffective`.
    public static let keyboardPasteTranscription = "dictus.keyboard.pasteTranscription"
    /// Bool, default false: in English, a word the keyboard's list lacks is kept when Apple's
    /// dictionary knows it, and takes Apple's capital when it knows it only capitalised,
    /// `venmo` → `Venmo` (#1102). See `KeyboardFeatureSettings.isAppleDictionaryEffective`.
    public static let keyboardAppleDictionary = "dictus.keyboard.appleDictionary"
    /// Bool, default false: in English, the pronoun written with its capital mid-sentence,
    /// `i` → `I`, `im` → `I'm` (#1103). See `KeyboardFeatureSettings.isEnglishCapitalIEffective`.
    public static let keyboardEnglishCapitalI = "dictus.keyboard.englishCapitalI"
    /// Bool, default false: in French, the letter before an apostrophe is corrected like any
    /// other (`k'experiéce` → `l'expérience`), a doubled elision is undone (`c'c'est` →
    /// `c'est`), and a missing apostrophe competes with the typos (`dair`) (#1079). See
    /// `KeyboardFeatureSettings.isElisionLetterEffective`.
    public static let keyboardElisionLetter = "dictus.keyboard.elisionLetter"
    /// Bool, default false: in English, `its`/`it's`, `id`/`I'd`, `well`/`we'll`... chosen
    /// from the word pairs, and `wont` written `won't` (#1104). See
    /// `KeyboardFeatureSettings.isEnglishContractionsEffective`.
    public static let keyboardEnglishContractions = "dictus.keyboard.englishContractions"
    /// Bool, default false: in French, everyday slang the list lacks (`kiffe`, `chelou`) is
    /// kept, and an unknown word of five letters or more is not replaced by a far-fetched
    /// correction, `kiffe` → `livre` (#1078). See `KeyboardFeatureSettings.isFrenchEverydayWordsEffective`.
    public static let keyboardFrenchEverydayWords = "dictus.keyboard.frenchEverydayWords"
    /// Bool, default false: the space-bar trackpad reads the finger's speed from its moves
    /// alone and keeps a drag along a line on that line, to go as far as Apple's (#1279). See
    /// `KeyboardFeatureSettings.isTrackpadApplePaceEffective`.
    public static let keyboardTrackpadApplePace = "dictus.keyboard.trackpadApplePace"
    /// Bool, default false: Apple's key plane on the iPhone Duo, read from the keyboard's own
    /// screen (#1157). Debug builds only, off in Release whatever is stored. See
    /// `KeyboardFeatureSettings.isDuoKeyPlaneEffective`.
    public static let keyboardDuoKeyPlane = "dictus.keyboard.duoKeyPlane"
    /// Bool, default false: the iPhone Duo's grid heights per posture, so the keyboard declares
    /// the height Apple's rows need there (#1158). Debug builds only, off in Release whatever is
    /// stored. See `KeyboardFeatureSettings.isDuoGridHeightsEffective`.
    public static let keyboardDuoGridHeights = "dictus.keyboard.duoGridHeights"
    /// Bool, default false (joined): the ☰ panel's « Joint » / « Séparé » choice (#1190),
    /// offered on every foldable iPhone. Acts only on the Duo open upright (`DuoSplitKeyboard`).
    public static let keyboardDuoSplitSelected = "dictus.keyboard.duoSplitSelected"
    /// String, an `AppDistribution` raw value (`debug`, `testFlight`, `appStore`): where the
    /// app says it was installed from, written by the app at each activation. The keyboard
    /// reads it to know whether the Experiments page exists, which its own receipt cannot
    /// tell (`BuildChannel.current`'s limits). Absent or unknown reads as the App Store.
    /// Read and written only through `AppDistribution`.
    public static let appDistribution = "dictus.appDistribution"

    // Keyboard-App cross-process contracts (Plan 3.1, continued)
    /// JSON-encoded [Float] waveform energy data written by app during recording
    public static let waveformEnergy = "dictus.waveformEnergy"
    /// Bool flag set by keyboard to request recording stop
    public static let stopRequested = "dictus.stopRequested"
    /// Double: wall-clock time of the keyboard's stop tap, seconds since 1970 (#862).
    /// Read and written only through `StopTimingTrace`.
    public static let stopTapEpoch = "dictus.stopTapEpoch"
    /// String: the keyboard session id the stop tap above belongs to (#862).
    public static let stopTapSessionID = "dictus.stopTapSessionID"
    /// Bool flag set by keyboard to request recording cancellation
    public static let cancelRequested = "dictus.cancelRequested"
    /// String: the id of the keyboard's latest dictation request, written at the mic tap (#899).
    /// Read and written only through `KeyboardDictationRequest`.
    public static let keyboardRequestID = "dictus.keyboardRequestID"
    /// Double: when that request was made, in seconds since 1970 (#1393).
    /// Read and written only through `KeyboardDictationRequest`.
    public static let keyboardRequestedAt = "dictus.keyboardRequestedAt"
    /// String: the request id the keyboard's last cancel was tapped on (#899). Absent when
    /// unknown. Read and written only through `KeyboardDictationRequest`.
    public static let cancelledRequestID = "dictus.cancelledRequestID"
    /// String: the name of the microphone the current dictation records from, absent when iOS
    /// reports none (#1327). Written by DictusApp, shown by both recording screens.
    public static let microphoneInUse = "dictus.microphoneInUse"
    /// Double: elapsed recording seconds, updated at ~5Hz during recording
    public static let recordingElapsedSeconds = "dictus.recordingElapsedSeconds"

    // User preferences (added for Plan 4.1 onboarding + settings)
    /// Keyboard language code ("fr"/"en"/"es"/"de"), default "fr".
    /// Drives the keyboard layout, key labels, and autocorrect/prediction.
    /// Since issue #226 this is NO longer the STT language by itself — see
    /// `transcriptionLanguage` below. STT only follows this key when the
    /// transcription language mode is "follow" (the default).
    public static let language = "dictus.language"

    // Transcription language decoupling (issue #226)
    /// Transcription (STT) language mode, decoupled from the keyboard language.
    /// Values: "follow" (default — STT follows `language` above, today's behavior),
    /// "auto" (Whisper language auto-detection, unlocks the long tail incl. zh),
    /// or an explicit code "fr"/"en"/"es"/"de".
    /// A missing or unrecognized value behaves as "follow" so fresh and upgraded
    /// installs keep the exact pre-#226 behavior without any migration.
    /// Written ONLY by the app's Settings — the keyboard toolbar language
    /// switcher keeps writing `language`/`keyboardLayout` and can therefore
    /// never override an explicit or auto transcription choice.
    public static let transcriptionLanguage = "dictus.transcriptionLanguage"
    /// Whether haptic feedback is enabled, default true
    public static let hapticsEnabled = "dictus.hapticsEnabled"
    /// Whether the user has completed onboarding, default false
    public static let hasCompletedOnboarding = "dictus.hasCompletedOnboarding"
    /// LEGACY. The onboarding step as an integer index (0-5) in the flow before #649.
    /// Since #649 the step is `onboardingStep` below; this key is only read once, by
    /// `OnboardingStep.current`, to place an install that was mid-onboarding on the old
    /// numbering, and is removed right after.
    public static let onboardingCurrentPage = "dictus.onboardingCurrentPage"
    /// Current onboarding step, stored as an `OnboardingStep` raw value (#649). Persisted
    /// so the user resumes at the right step even after iOS TCC-triggered terminations
    /// (e.g., when "Allow Full Access" is toggled during keyboard setup).
    ///
    /// WHY a name instead of the old index: the index meant a different page every time
    /// a page was added or removed, so a persisted value had to be reinterpreted on every
    /// change to the flow. A step name means the same thing for as long as the step exists.
    public static let onboardingStep = "dictus.onboardingStep"
    /// Bool: whether the onboarding's Smart Mode pick was confirmed by its Continue during
    /// the onboarding run in progress (#725). Set by `SmartModePick.commit()`, removed when
    /// the onboarding finishes. Absent means the pinned list, if any, was not written by
    /// this run, so the pick opens empty instead of reloading it.
    /// Read and written only through `SmartModePick`.
    public static let onboardingSmartModePickCommitted = "dictus.onboardingSmartModePickCommitted"
    /// The app version this install is up to date with (#685, #974), as a marketing version
    /// string ("2.0.2"). It gates What's new: an install that completed onboarding and is
    /// behind the running version sees its release notes once. Absent on every install from before 2.0.0,
    /// which is how an existing user is told apart on the first launch that has the key.
    /// Read and written only through `WhatsNew`.
    public static let lastVersionSeen = "dictus.lastVersionSeen"
    /// The language the user said they speak, as an ISO 639-1 code (#649). Written by the
    /// onboarding language screen. Can be a language with no Dictus keyboard ("zh").
    ///
    /// It is the input the model recommendation needs when the transcription language is
    /// Auto-detect, the one mode where the settings alone do not say which language comes
    /// out of the user's mouth. Absent on installs that onboarded before #649, where the
    /// recommendation falls back to the iPhone's language — see `SpokenLanguage`.
    public static let spokenLanguage = "dictus.spokenLanguage"

    // Text prediction preferences (added for Phase 08)
    /// Whether autocorrect is enabled, default true
    public static let autocorrectEnabled = "dictus.autocorrectEnabled"

    // Autocorrect debug logging (DEBUG builds only - see AutocorrectDebugLog).
    /// Bool: when true, logs autocorrect decisions with the typed word + correction
    /// to the App Group persistent log for debugging. CONTAINS USER TEXT — never
    /// active in Release builds (code is compile-time excluded via #if DEBUG).
    public static let autocorrectDebugLogging = "dictus.autocorrectDebugLogging"

    #if DEBUG
    // Forced Pro entitlement (DEBUG builds only - see PremiumFlags.debugProEntitlementForced).
    /// Bool: when true, `ProStatusManager.isProActiveStatic` reports Pro active whatever
    /// StoreKit says, so the Smart Mode surface #460 hides can still be tested on device.
    ///
    /// WHY the key itself is inside the conditional, unlike `autocorrectDebugLogging`
    /// above: #460 asks for a Release binary in which *nothing* names the force path, and
    /// a `static let` outside it would leave the string in the binary for a `strings` pass
    /// to find. Every reader is `#if DEBUG` too, so the constant has no Release caller to
    /// lose.
    public static let debugProEntitlementForced = "dictus.debugProEntitlementForced"

    // Forced Apple Intelligence (DEBUG builds only - see SmartModeAvailability.engineState).
    /// Bool: when true, the Smart Mode surfaces read Apple Foundation Models as available,
    /// so a simulator without Apple Intelligence can draw an armable mode (#489's dial
    /// captures). It forces what the surfaces *show*: a generation still asks the real
    /// model and fails where it is missing. Inside the conditional for the reason above.
    public static let debugAppleIntelligenceForced = "dictus.debugAppleIntelligenceForced"

    // Forced unsupported device (DEBUG builds only - see SmartModeAvailability.engineState).
    /// Bool: when true, the Smart Mode surfaces read Apple Foundation Models as
    /// `deviceNotEligible`, the iPhone 15 / iPhone 13 case. A simulator on a Mac reports
    /// `appleIntelligenceNotEnabled`, which is *capable*, so without it the screens #922
    /// changes for an iPhone without Apple Intelligence cannot be captured there.
    /// `debugAppleIntelligenceForced` wins when both are set.
    public static let debugAppleIntelligenceUnsupported = "dictus.debugAppleIntelligenceUnsupported"

    /// Bool: when true, the keyboard never opens the voice note reader on its own; it
    /// opens from a tap on ☰ only (#637 decision 3, #639). Absent reads false,
    /// the default "auto-open". Exists for one device comparison between the two
    /// behaviours; the losing branch and this key are deleted in a follow-up. Inside
    /// the conditional for `debugProEntitlementForced`'s reason.
    public static let debugVoiceNoteAutoOpenDisabled = "dictus.debugVoiceNoteAutoOpenDisabled"

    // Forced model refusal (DEBUG builds only - see PolishService.activeEngine).
    /// Bool: when true, every polish call throws Apple's safety refusal, so the #455
    /// copy and the text it keeps can be seen in a simulator, where Apple Intelligence
    /// does not run, or on a device without a phrase Apple refuses. Inside the
    /// conditional for `debugProEntitlementForced`'s reason.
    public static let debugPolishRefusalForced = "dictus.debugPolishRefusalForced"
    #endif

    // Live Activity preference
    /// Whether Live Activity (Dynamic Island + Lock Screen) is enabled, default true
    public static let liveActivityEnabled = "dictus.liveActivityEnabled"

    // Microphone (issue #1287)
    /// Raw value of `AudioInputPreference`: the microphone the next dictation records from.
    /// Missing means Automatic, the behaviour before the setting.
    public static let audioInputPreference = "dictus.audioInputPreference"

    // Inactivity timeout (issue #380)
    /// Raw value of `WarmEngineTimeoutOption`: how long the warm audio engine waits after
    /// a dictation before releasing. Missing means the 10-minute default.
    public static let warmEngineTimeout = "dictus.warmEngineTimeout"

    // Post-STT polish (issue #141)
    /// Whether the polish layer runs between STT final output and App Group write, default false.
    /// Off by default — round 1 is opt-in measurement. See ADR 0002.
    public static let polishEnabled = "dictus.polishEnabled"
    /// Bool: whether polish has stopped calling its engine for the rest of this app
    /// process (#315). Written only by DictusApp, read by whichever surface has to
    /// say so — the keyboard toolbar today. Absent reads false, which is the
    /// available state, so no registration and no migration are needed.
    ///
    /// Read and written only through `PolishAvailabilityChannel`, which is where
    /// the rule about clearing it lives.
    public static let polishUnavailable = "dictus.polishUnavailable"

    // Polish in the keyboard extension (issue #361)
    /// Data: the JSON-encoded `TranscriptionLanguagePolicy` snapshot for the
    /// transcription sitting in `lastTranscription`. Written by DictusApp beside the
    /// raw text, read by the keyboard, which polishes with it instead of re-reading
    /// the live settings — see `PendingDictation.policy` for why that distinction is
    /// the whole point.
    ///
    /// **Its presence is also the marker that says the text is a hand-off.** DictusApp
    /// posts `transcriptionReady` for its own dictations too, and has since long
    /// before #361; those carry finished text and clear this key, so the keyboard
    /// types them without running the pipeline a second time.
    public static let lastTranscriptionPolicy = "dictus.lastTranscriptionPolicy"
    /// Double: how many seconds of audio produced `lastTranscription`. The keyboard
    /// cannot measure this — it never saw the audio — and the polish duration gate
    /// (#141) is decided on it.
    public static let lastTranscriptionDuration = "dictus.lastTranscriptionDuration"
    /// String: the speech engine's own output for the transcription sitting in
    /// `lastTranscription`, written **only** when the custom-vocabulary pass (#80)
    /// rewrote something and therefore the two differ.
    ///
    /// It exists so the keyboard's polish export records what the engine produced
    /// rather than what the vocabulary made of it. #80's corpus has to be mined from
    /// those exports, and a feature that quietly rewrites the record its own
    /// validation depends on is a design fault rather than a logging detail.
    ///
    /// Absent is the normal case and means "identical to `lastTranscription`", so
    /// nothing is written and nothing is read for the users who never touch the
    /// feature. Claimed and cleared with the rest of the hand-off keys.
    public static let lastTranscriptionEngineRaw = "dictus.lastTranscriptionEngineRaw"
    /// Data: the JSON-encoded `PendingDictation` the keyboard has claimed and not
    /// yet typed. Read and written only through `PendingDictationChannel`, which is
    /// where the rule about who clears it lives.
    public static let pendingDictation = "dictus.pendingDictation"
    /// Int: how many times "Clear history" has run (#1441). Each dictated text in the App Group
    /// carries the number it was handed over under; a lower one is from before a clear.
    public static let clearNumber = "dictus.clearNumber"
    /// Int: that number for `lastTranscription`. Absent, for a text from an older version, is 0.
    public static let lastTranscriptionClearNumber = "dictus.lastTranscriptionClearNumber"
    /// Double: `SharedInstant.uptime` when `lastTranscription` was written.
    public static let lastTranscriptionUptime = "dictus.lastTranscriptionUptime"
    /// String: the final text the keyboard produced, written back just before the
    /// insertion so DictusApp can show the polished version rather than the raw one
    /// in its Live Activity preview and its last-transcription card (#361 decision 6).
    ///
    /// Since #495 its presence means the text *exists*, not that it was typed — a
    /// refused insertion produces text too, and deleting it left the user's only copy
    /// of that dictation on the raw. `lastPolishedWasInserted` below is what says where
    /// it went. Read and written only through `PolishedTextChannel`, which is where the
    /// rule about the two keys moving together lives.
    public static let lastPolishedTranscription = "dictus.lastPolishedTranscription"
    /// Bool: whether the text in `lastPolishedTranscription` reached the user's
    /// document, or was produced and refused (#391, #495).
    ///
    /// Never read on its own — a flag that outlived its text would claim an insertion
    /// that did not happen, so `PolishedTextChannel.read` ignores it unless there is a
    /// text beside it, and the two keys are only ever written and cleared together.
    public static let lastPolishedWasInserted = "dictus.lastPolishedWasInserted"
    /// Int: the clear number of `lastPolishedTranscription` (`clearNumber`), absent for 0.
    public static let lastPolishedClearNumber = "dictus.lastPolishedClearNumber"
    /// String: a fresh identifier DictusApp writes with each hand-off, which the
    /// keyboard carries and echoes back on `polishDidFinish`.
    ///
    /// Darwin notifications carry no payload, so a bare post says only "some polish
    /// finished". The keyboard is allowed to post more than once for one dictation —
    /// early when the answer is known, again when the generation returns — and since
    /// the app's watchdog started withdrawing dictations, accepting a post from the
    /// wrong one can end a *live* dictation. The token is what makes the post name
    /// which hand-off it belongs to.
    public static let handoffToken = "dictus.handoffToken"
    /// String: the token the keyboard echoes beside `lastPolishedTranscription`.
    public static let lastPolishedHandoffToken = "dictus.lastPolishedHandoffToken"
    /// String: the text of the last keyboard dictation the document refused, until the
    /// user opens it in DictusApp or starts another dictation (#860). Read and written
    /// only through `RecoveredTranscriptionChannel`; the keyboard's banner is drawn
    /// from it.
    public static let recoveredTranscription = "dictus.recoveredTranscription"
    /// Double, seconds since 1970: when `recoveredTranscription` was stored. The paste
    /// pill's ten minutes run from it (#881).
    public static let recoveredTranscriptionStoredAt = "dictus.recoveredTranscriptionStoredAt"
    /// Int: the clear number of `recoveredTranscription` (`clearNumber`), absent for 0.
    public static let recoveredTranscriptionClearNumber = "dictus.recoveredTranscriptionClearNumber"

    // MARK: - Smart Modes (issue #79)
    /// String: identifier of the armed Smart Mode, or absent for Normal. Sticky —
    /// it survives keyboard and app restarts, like the keyboard language, and is
    /// cleared by selecting Normal.
    ///
    /// An identifier rather than a record, so a built-in's prompt is never frozen at
    /// the version that was current when the user armed it. Read and written only
    /// through `SmartModeStore`, which is where the rule about when a read may
    /// disarm lives.
    ///
    /// Distinct from `smartModeEnabled` below, which is the per-feature Pro toggle:
    /// that one says whether the feature is switched on at all, this one says which
    /// mode the next dictation runs.
    public static let smartModeArmed = "dictus.smartModeArmed"
    /// [String]: identifiers of the modes pinned to the keyboard's long-press fan,
    /// in the user's own order. Absent means they have never chosen, which seeds
    /// from `SmartModeCatalogue.defaultPinnedIdentifiers`; an empty array is a real
    /// choice and is honoured.
    public static let smartModePinned = "dictus.smartModePinned"
    /// [String]: `TranslationTarget.code`s the user added through "Other language…",
    /// most recently chosen first (#622). Each one is a `translate.<code>` mode in the
    /// catalogue, and the order is the picker's "recent" order. Absent or empty means
    /// the four built-in Translate modes only. Read and written only through
    /// `TranslationTargetStore`.
    public static let translationTargetsChosen = "dictus.translationTargetsChosen"
    /// Bool: whether the user has ever completed the long-press fan gesture.
    ///
    /// The only thing it does is retire the discovery hint from the toolbar's centre
    /// slot. Set once and never cleared — a user who has performed the gesture knows
    /// it exists, and re-teaching them is what makes a hint into noise. See
    /// `SmartModeDiscovery`.
    public static let smartModeGestureUsed = "dictus.smartModeGestureUsed"
    /// Data: the JSON-encoded `SmartMode` armed for the transcription sitting in
    /// `lastTranscription`, or absent when the dictation runs Normal.
    ///
    /// Written by DictusApp beside the raw text and the language policy, read by the
    /// keyboard, which applies it. The whole record travels rather than the
    /// identifier for the same reason `lastTranscriptionPolicy` carries values
    /// instead of keys: re-resolving on the far side would let a mode change made
    /// while transcription was running reach a dictation that was started under a
    /// different one — and the keyboard is exactly where the mode is armed.
    public static let lastTranscriptionSmartMode = "dictus.lastTranscriptionSmartMode"
    /// Data: the JSON-encoded `SmartModeSkipNotice` for a dictation whose armed mode
    /// was resolved away, or absent when nothing was skipped (#423).
    ///
    /// The mirror image of the key above, and it exists because the two ends of the
    /// fact are in different processes: DictusApp resolves the armed mode at
    /// transcription start and decides it will not run; the toolbar that has to say
    /// so belongs to the keyboard. Without this the fallback is silent — text is
    /// inserted, the outcome is an ordinary success, and the only trace is a WARNING
    /// in a log the user never reads.
    ///
    /// Written and cleared beside `lastTranscriptionSmartMode`, so the two can never
    /// both be set: a mode that ran was not skipped.
    public static let lastTranscriptionSmartModeSkipped = "dictus.lastTranscriptionSmartModeSkipped"
    /// String: the `identifier|reason` of the last skip the user was actually told
    /// about, or absent when there is nothing outstanding (#423).
    ///
    /// What makes the notice fire **once, the first time it happens after the state
    /// changes** rather than on every dictation forever. Cleared by arming, by
    /// disarming, and by any resolve that succeeds — each of those is the state
    /// changing. Written only by the surface that showed the sentence, never by the
    /// resolve, so an in-app dictation cannot burn the token with nobody told.
    public static let smartModeSkipAnnounced = "dictus.smartModeSkipAnnounced"

    // Audio heartbeat (added for background waveform reliability)
    /// Double (timeIntervalSince1970): written directly from the audio thread at ~1Hz
    /// during active recording. The keyboard watchdog reads this as a fallback
    /// when Darwin waveform notifications don't arrive (iOS main thread throttling
    /// in background). If the heartbeat is fresh (< 5s), the app is still recording.
    public static let recordingHeartbeat = "dictus.recordingHeartbeat"

    // Cold start detection keys (added for Phase 13)
    /// Bool flag: true when the app was opened from the keyboard for cold start dictation.
    /// Set by handleIncomingURL when source=keyboard query parameter is present.
    /// Cleared when the app enters background.
    public static let coldStartActive = "dictus.coldStartActive"

    // Keyboard teardown diagnostics (issue #281)
    /// String: DictusApp's last reported scene phase, one of `AppScenePhaseMarker`.
    /// Written by the app on every scene phase change, read by the keyboard extension
    /// when its controllers are torn down. Observation only — nothing branches on it.
    public static let appScenePhase = "dictus.appScenePhase"
    /// Double (timeIntervalSince1970): when `appScenePhase` was written. The pair is
    /// only meaningful together: the keys outlive the app process, so the age is what
    /// separates "the app is in the background right now" from a stale leftover.
    public static let appScenePhaseTimestamp = "dictus.appScenePhaseTimestamp"

    // MARK: - Sound Feedback
    /// Whether sound feedback is enabled for recording events, default true
    public static let soundFeedbackEnabled = "dictus.soundFeedbackEnabled"
    /// Name of the WAV file (without extension) to play when recording starts
    public static let recordStartSoundName = "dictus.recordStartSoundName"
    /// Name of the WAV file (without extension) to play when recording stops
    public static let recordStopSoundName = "dictus.recordStopSoundName"
    /// Name of the WAV file (without extension) to play when recording is cancelled
    public static let recordCancelSoundName = "dictus.recordCancelSoundName"
    /// Sound volume from 0.0 to 1.0, default 0.5
    public static let soundVolume = "dictus.soundVolume"

    // MARK: - Pro / Subscription
    /// Bool: true when the user has an active Pro subscription.
    /// Written by SubscriptionManager (DictusApp), read by the keyboard extension.
    public static let proActive = "dictus.proActive"
    /// Bool: per-feature toggle for Smart Mode. Seeded to true, once, by
    /// `ProStatusManager.seedFeatureTogglesIfNeeded()`; written afterwards only by the
    /// Settings toggle. Stored, never merely registered -- the keyboard extension reads
    /// these and a registered default would not reach it (#401).
    public static let smartModeEnabled = "dictus.smartModeEnabled"
    /// Bool: per-feature toggle for History. Seeded like `smartModeEnabled` above.
    public static let historyEnabled = "dictus.historyEnabled"
    /// Bool: per-feature toggle for Vocabulary. Seeded like `smartModeEnabled` above.
    public static let vocabularyEnabled = "dictus.vocabularyEnabled"
    /// [String]: folded spellings the user dismissed from the vocabulary suggestions
    /// (#512). Read and written only through `VocabularySuggestionIgnoreList`.
    public static let vocabularySuggestionsIgnored = "dictus.vocabularySuggestionsIgnored"
    /// Bool: per-feature toggle for shared voice notes (#620). Seeded like
    /// `smartModeEnabled` above, and read by the share extension.
    public static let voiceNotesEnabled = "dictus.voiceNotesEnabled"

    // MARK: - Shared voice notes (#620)
    /// String: the language a shared voice note is transcribed in — "auto" or a
    /// `SupportedLanguage` raw value. Absent reads as "auto". See `VoiceNoteSettings`.
    public static let voiceNoteLanguage = "dictus.voiceNoteLanguage"
    /// String: what runs on the transcript when the result opens — "none" or a Smart
    /// Mode identifier. Absent reads as `Résumé`. See `VoiceNoteSettings`.
    public static let voiceNoteMode = "dictus.voiceNoteMode"
    /// Bool: whether a Live Activity was running when DictusApp last took a voice note
    /// from the inbox, so the share extension can say where progress will be shown.
    public static let voiceNoteAcceptedWithActivity = "dictus.voiceNoteAcceptedWithActivity"
    /// Bool: whether the user has ever opened the keyboard's voice note reader with a
    /// tap on ☰ (#639). Arms the toolbar hint that teaches where the panel went: a
    /// user who has met the new tap is the one who needs telling. Set once, never
    /// cleared. See `MenuPanelDiscovery`.
    public static let voiceNoteReaderOpenedByTap = "dictus.voiceNoteReaderOpenedByTap"
    /// Bool: whether the user has ever opened the keyboard panel with a long press on
    /// ☰ (#639). Retires that hint. Set once and never cleared, `smartModeGestureUsed`'s
    /// reasoning. See `MenuPanelDiscovery`.
    public static let menuLongPressUsed = "dictus.menuLongPressUsed"

    // MARK: - Reverse trial (#593)
    /// Double (seconds since 1970): when the reverse trial started. The App Group
    /// **mirror** of a record whose source of truth is the Keychain; see
    /// `ProTrialStore`. Absent when no trial was ever granted.
    public static let proTrialStartedAt = "dictus.proTrialStartedAt"
    /// Double (seconds since 1970): when the reverse trial ends. Mirrored beside
    /// `proTrialStartedAt`, and what the keyboard reads to agree with the app.
    public static let proTrialEndsAt = "dictus.proTrialEndsAt"
    /// Bool: the end-of-trial paywall has been shown. It is shown once (#593).
    public static let proTrialEndPaywallShown = "dictus.proTrialEndPaywallShown"
    /// Bool: the launch reconcile restored, into an empty App Group, a trial that had
    /// already ended (a reinstall). Its end-of-trial paywall is the ordinary one (#837).
    public static let proTrialEndedBeforeInstall = "dictus.proTrialEndedBeforeInstall"
    /// Int: Smart Mode dictations that succeeded while the trial ran. Written by
    /// whichever process ran the mode, read by the end-of-trial recap.
    public static let proTrialSmartModeUses = "dictus.proTrialSmartModeUses"
    /// Int: words the custom vocabulary rewrote while the trial ran.
    public static let proTrialVocabularyFixes = "dictus.proTrialVocabularyFixes"

    // MARK: - Dictation tally (#726)
    /// [String: [String: Int]]: words dictated and seconds of audio, per local day
    /// (`"2026-10-20"` → `["words": 312, "audioSeconds": 140]`). Every user, Pro or
    /// not, from the first dictation on 2.0.0. Integers only, never text. See
    /// `DictationTally`.
    public static let dictationTally = "dictus.dictationTally"

    // MARK: - Speech engine choice
    /// String: which engine the app dictates with, "model" (the downloaded
    /// `activeModel`) or "apple" (Apple's on-device recognizer). Absent = "model", so
    /// nothing changes for a user who never picks Apple. `activeModel` keeps naming the
    /// downloaded model either way. See `SpeechEngineChoice`.
    public static let speechEngineChoice = "dictus.speechEngineChoice"
    /// String: the dictation language Apple's engine was last found READY for
    /// (`AppleEngineAvailability.ready`), written by DictusApp each time it reads that
    /// availability. Absent = not known ready. Lets the gates that cannot await Apple's
    /// framework (the keyboard, Home, `startDictation`) ask whether a user with no
    /// downloaded model can dictate. See `AppleEngineReadinessRecord` (#1057).
    public static let appleEngineReadyLanguage = "dictus.appleEngineReadyLanguage"
    /// Bool: the user said Oui at the end of the onboarding, for the recommended model
    /// (`handoffModel`) to take over from Apple's model once it is ready (#1057). Absent =
    /// false. Cleared by the switch, and as soon as the user picks an engine on the Models
    /// page. See `ParakeetHandoff`.
    public static let parakeetHandoffPending = "dictus.parakeetHandoffPending"
    /// String, `ParakeetHandoff.Offer`: the recommended model offered behind Apple's model
    /// and not answered yet, or declined (Non) (#1057). Absent = no offer.
    public static let parakeetOffer = "dictus.parakeetOffer"
    /// String: the identifier of the model the onboarding offered behind Apple's model
    /// (#1057). Absent = no offer.
    public static let handoffModel = "dictus.handoffModel"
    /// Bool: the user closed Home's « Essayer <model> » card (#1057).
    public static let tryParakeetCardDismissed = "dictus.tryParakeetCardDismissed"

    // MARK: - Retired keys
    /// The #357 probe's arming flag, removed with the probe in #361. Kept as a
    /// literal, and only here, so DictusApp can delete it from the App Group on
    /// devices that armed it once — the flag defaults to false, but a device where
    /// the toggle was left on would carry a `true` no code reads any more.
    ///
    /// Drop this and its one caller once a release has shipped with the cleanup.
    static let retiredAppleFMExtensionProbeArmed = "dictus.debug.appleFMExtensionProbeArmed"

    /// The « open on 123 » setting (`"letters"` / `"numbers"`), removed in #888: the
    /// keyboard now always opens on the letters. Nothing reads it, so a device that
    /// had chosen 123 is already back on the letters; clearing it only leaves no
    /// stale `"numbers"` behind.
    static let retiredDefaultKeyboardLayer = "dictus.defaultKeyboardLayer"

    /// The three-mode setting the key above replaced in v1.3 (`"micro"`, `"full"`,
    /// `"emojiMicro"`). Its migration is gone with #888; a device that never ran it
    /// can still carry the value.
    static let retiredKeyboardMode = "dictus.keyboardMode"

    /// The Experiments switch « iPhone Duo: split keyboard » (#1190), removed when the split
    /// keyboard went to every iPhone Duo user (Pierre, 2026-12-14). Nothing reads it: the ☰
    /// panel's choice (`keyboardDuoSplitSelected`) alone decides, so a tester who had turned
    /// the switch on keeps the choice they made; clearing it only leaves no stale `true` behind.
    static let retiredKeyboardDuoSplit = "dictus.keyboard.duoSplit"

    // The five Experiments switches validated by Pierre on 2026-12-18 and now always on for
    // everyone, on every build: their behaviour is the keyboard's only one, so nothing reads
    // them. A tester who had turned one off gets the feature like everyone else; clearing the
    // key only leaves no stale value behind.

    /// « Adaptive touch » (#1014). It still acts only while spatial autocorrect does
    /// (`KeyboardFeatureSettings.isAdaptiveTouchEffective`); what it learned is kept.
    static let retiredKeyboardAdaptiveTouch = "dictus.keyboard.adaptiveTouch"
    /// « Fix the previous word » (#980).
    static let retiredKeyboardRetroactiveCorrection = "dictus.keyboard.retroactiveCorrection"
    /// « Predictive key targets » (#949).
    static let retiredKeyboardKeyTargets = "dictus.keyboard.keyTargets"
    /// « Trackpad: one finger only » (#950).
    static let retiredKeyboardTrackpadOwnFinger = "dictus.keyboard.trackpadOwnFinger"
    /// « Simultaneous fingers » (#1089).
    static let retiredKeyboardSimultaneousTaps = "dictus.keyboard.simultaneousTaps"

    // Two app Experiments switches retired by Pierre on 2026-12-18, their features on for
    // everyone on every build, the App Store one included. Nothing reads them; clearing the
    // key only leaves no stale value behind.

    /// « Dictation stats on Home » (#728): Home's figure, the Pro stats screen and the share
    /// image show for everyone. The tally they read (`dictationTally`) is kept.
    static let retiredExperimentDictationStats = "dictus.experiments.dictationStats"
    /// « Pro accent colors » (#1186): a Pro subscriber's colour (`AccentSettings.Keys.palette`)
    /// and app icon (`AppIconColor.storeKey`) act without it; both choices are kept.
    static let retiredAccentProPaletteSwitch = "dictus.accent.proPaletteEnabled"

    /// « Numbers in digits » (#1068), retired by Pierre on 2026-12-21: dictated numbers are
    /// written in digits for everyone, on every build (`DictationTranscript.withSpokenNumbers`).
    /// Nothing reads it; a tester who had left it off gets digits like everyone else.
    static let retiredDictationSpokenNumbersToDigits = "dictus.dictation.spokenNumbersToDigits"

    /// Every key no live code reads, cleared once per app launch.
    static let retiredKeys = [
        retiredAppleFMExtensionProbeArmed,
        retiredDefaultKeyboardLayer,
        retiredKeyboardMode,
        retiredKeyboardDuoSplit,
        retiredKeyboardAdaptiveTouch,
        retiredKeyboardRetroactiveCorrection,
        retiredKeyboardKeyTargets,
        retiredKeyboardTrackpadOwnFinger,
        retiredKeyboardSimultaneousTaps,
        retiredExperimentDictationStats,
        retiredAccentProPaletteSwitch,
        retiredDictationSpokenNumbersToDigits
    ]

    /// Remove the retired keys above. Called from DictusApp's launch, which is the
    /// only process that owns hygiene over shared state.
    public static func clearRetiredKeys() {
        clearRetiredKeys(in: AppGroup.defaults)
    }

    /// The cleanup on a given store: tests pass a throwaway suite, never the App Group.
    static func clearRetiredKeys(in defaults: UserDefaults) {
        for key in retiredKeys where defaults.object(forKey: key) != nil {
            defaults.removeObject(forKey: key)
        }
        defaults.synchronize()
    }
}
