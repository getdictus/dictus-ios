// DictusCore/Sources/DictusCore/ModelInfo.swift
import Foundation

/// Visibility state of a model in the download catalog.
///
/// WHY soft deprecation instead of removal:
/// Users who already downloaded Tiny/Base models should still be able to use them.
/// We hide deprecated models from the "new download" catalog but keep them resolvable
/// so ModelManager can display and manage them if present on device.
public enum CatalogVisibility {
    case available
    case deprecated
}

/// Metadata for a supported WhisperKit model variant.
/// Used by the model manager UI and dictation pipeline.
///
/// Each model has a WhisperKit identifier (matching the argmaxinc/whisperkit-coreml
/// repository naming), a human-readable display name, numeric gauge scores for
/// accuracy and speed (0.0-1.0), and a short English description.
public struct ModelInfo: Identifiable {
    /// Identifiable conformance uses `identifier` as the unique ID.
    /// WHY Identifiable: SwiftUI's ForEach requires elements to be Identifiable
    /// so it can efficiently diff and animate list changes.
    public var id: String { identifier }

    public let identifier: String

    /// English name, unlocalized: DictusCore ships no string catalog. The app shows
    /// `localizedDisplayName` (DictusApp), which translates the qualifier in
    /// "Small (Quantized)" and "Turbo (Legacy)" and falls back to this (issue #665).
    public let displayName: String

    /// Total bytes the downloader will pull for this model. See the measurement
    /// note above `allIncludingDeprecated` for where these numbers come from.
    public let sizeBytes: Int64

    /// The size shown on the model card and the onboarding download page.
    ///
    /// WHY computed rather than a second stored constant (issue #372):
    /// the label and the byte count used to be two hand-written values that
    /// nothing reconciled, so they could drift apart from each other as well as
    /// from the repository. One number, one place to correct.
    ///
    /// WHY truncating division by 1 000 000: it is exactly what
    /// `ModelManager.updateDownloadProgress` does for the `mbTotal` it logs and
    /// for the MB counter under the progress bar, so the size promised on the
    /// card and the total counted during the download print the same number.
    ///
    /// WHY the unit goes through a formatter (issue #661): a hard-coded "MB"
    /// showed on French iPhones, where the unit is "Mo". The figure stays the
    /// truncated one above; only the unit and its spacing follow the locale.
    public var sizeLabel: String { sizeLabel(locale: .autoupdatingCurrent) }

    /// `sizeLabel` rendered for an explicit locale. Tests pin the locale through
    /// this, since `swift test` runs in whatever locale the Mac is set to.
    public func sizeLabel(locale: Locale) -> String {
        let formatter = MeasurementFormatter()
        formatter.locale = locale
        // `.providedUnit` keeps megabytes even where the formatter would pick GB.
        formatter.unitOptions = .providedUnit
        formatter.unitStyle = .medium
        formatter.numberFormatter.maximumFractionDigits = 0
        // No grouping, to match the "%lld MB of %lld MB" download counter.
        formatter.numberFormatter.usesGroupingSeparator = false
        let megabytes = Measurement(value: Double(sizeBytes / 1_000_000), unit: UnitInformationStorage.megabytes)
        return "~" + formatter.string(from: megabytes)
    }

    /// Speech-to-text engine this model uses (WhisperKit or Parakeet).
    public let engine: SpeechEngine

    /// Accuracy score from 0.0 (worst) to 1.0 (best), used for gauge display.
    public let accuracyScore: Double

    /// Speed score from 0.0 (slowest) to 1.0 (fastest), used for gauge display.
    public let speedScore: Double

    /// Short English description for the model selection UI.
    public let description: String

    /// Whether this model is shown in the download catalog or only kept for backward compat.
    public let visibility: CatalogVisibility

    /// How long the Core ML prewarm is allowed to run for this model before the
    /// deadline guard gives up (issue #406).
    ///
    /// WHY the budget belongs to the model and not to the app:
    /// the guard serves two opposite jobs at once. On a compile that will never
    /// finish — Whisper Small on an unsupported A13, issue #362 — it is the only
    /// thing standing between the user and an endless spinner, so it wants to be
    /// short. On Turbo it has to let a legitimately long compile run to the end, so
    /// it wants to be long. One number cannot be both, and raising the global one to
    /// suit Turbo would make every #362-class device wait twice as long to be told
    /// what it could have been told in two minutes.
    ///
    /// WHAT IT BOUNDS: the wait, never the compile. Nothing can interrupt a Core ML
    /// compile, so when a budget expires the work carries on and finishes on its own;
    /// what ends is the app waiting for it. Read every sentence above with that in
    /// mind — the #362 spinner ends at 120s, the compile behind it may not.
    ///
    /// Three paths consume this, and since issue #427 all three honour it the same
    /// way, by arbitrating between two independent tasks rather than awaiting a task
    /// group that cannot return while a child runs. Until #427 the WhisperKit download
    /// path did await such a group, which is why a 5s budget once reported failure 212s
    /// later, and why anything written before that date describes a guard that only
    /// reported lateness after the fact.
    ///   - `ModelManager.downloadWhisperKitModel`, on the first compile of a download;
    ///   - `ModelManager.downloadParakeetModel`, which read nothing at all until issue
    ///     #422 and left the default onboarding model unguarded;
    ///   - `DictationCoordinator.runLaunchPreload` (issue #428), through
    ///     `preloadDeadlineSeconds(for:)`.
    public let prewarmTimeoutSeconds: Int

    /// How long this model's FIRST preparation took on the reference device, in
    /// seconds, or `nil` where nobody has watched one finish (issue #432).
    ///
    /// WHY this is a second number and not derived from `prewarmTimeoutSeconds`:
    /// the two are opposite kinds of figure. The budget above is a ceiling, sized so
    /// a slow-but-real compile on a cold, throttled, nearly full device is still
    /// allowed to finish. This one is what actually happens on a working device.
    /// Deriving would be wrong in both directions: Turbo's 300s budget divided by the
    /// 2.5x factor it was built from gives "2 minutes", which is precisely the stale
    /// figure issue #432 exists to correct, and Medium's 120s default gives 48s
    /// against a measured 32s. They also move for different reasons — a budget grows
    /// the day a device is found that needs more room, an expectation moves when the
    /// typical device changes — so tying them together would mean the first person to
    /// shrink a budget silently promised the user a shorter wait.
    ///
    /// WHAT it covers: the one-off Core ML compile that builds the bundle cache, plus
    /// the RAM load behind it. Every later load of the same model finds that cache and
    /// takes seconds instead (3636 ms, measured on Turbo in issue #427), which is the
    /// other half of what the preparation screen has to say and the half that matters
    /// more: the user needs to know this does not happen before every dictation.
    ///
    /// WORTH KNOWING and deliberately NOT on screen: the cache lives in the app
    /// container, so every development install throws it away and a tester pays the
    /// full figure again on the next launch. That is a development concern rather than
    /// a shipping one — nothing a user of a released build can act on — so it stays a
    /// comment.
    ///
    /// All readings are iPhone 15 Pro Max, iOS 26.6, which is the fastest hardware the
    /// slow models are even offered on. A supported A15 will be slower. That is why
    /// the copy rounds up rather than down; see `ModelPreparationWait`.
    public let firstPreparationSeconds: Int?

    /// The budget a model gets when its entry does not ask for another one.
    ///
    /// 120s was the Phase 37 global (issue #104), calibrated against the ~17s a
    /// Parakeet Encoder compile took on an iPhone 15 Pro Max. It stays the default:
    /// issue #406 established that it is wrong for Turbo, not that it is wrong
    /// everywhere, and no other variant has been reported timing out.
    ///
    /// Declared here rather than at the call site so the catalogue's default and
    /// `ModelManager`'s fallback for an unknown identifier cannot drift apart.
    public static let defaultPrewarmTimeoutSeconds = 120

    /// How long the app's launch preload waits for `identifier` before it gives the UI
    /// back to the user (issue #428).
    ///
    /// WHY this reuses `prewarmTimeoutSeconds` rather than introducing a second number:
    /// both budgets bound the same physical work on the same device — the Core ML
    /// compile plus the RAM load of one model — and the catalogue already carries the
    /// per-model disagreement that matters (Turbo 300s, everything else 120s, issue
    /// #406). A second constant would be a second thing to keep true, and the first
    /// time the two drifted the launch path would be the one holding the wrong number.
    ///
    /// What the budget has to survive is a variant's FIRST compile on a device, which
    /// builds the Core ML bundle cache and runs into the minutes. Three cold readings of
    /// turbo_632MB on the same iPhone 15 Pro Max agree: 236s (2026-08-25), still running
    /// at 212s (2026-08-26), and 202s start to finish (2026-08-27, the one that
    /// completed inside a launch preload and was measured end to end). Every load that
    /// finds the cache afterwards takes seconds — 3636ms measured. A budget sized
    /// against the warm figure would fire on every first install; these are sized
    /// against the cold one, which leaves 300s a real 33% of headroom over the only
    /// complete cold measurement anyone has.
    ///
    /// WORTH KNOWING when reading a device log: the bundle cache lives in the app
    /// container, so every development install throws it away. The first launch after
    /// any install pays a full cold compile, and a preload that takes minutes there is
    /// the expected reading rather than a fault.
    ///
    /// Neither figure is a ceiling for a colder or busier device, which is why the
    /// deadline frees the UI rather than failing the model — see the call site.
    ///
    /// An identifier the catalogue does not know falls back to the default rather than
    /// waiting forever; that is the same fallback `ModelManager` uses for the download
    /// path, for the same reason.
    public static func preloadDeadlineSeconds(for identifier: String) -> Int {
        forIdentifier(identifier)?.prewarmTimeoutSeconds ?? defaultPrewarmTimeoutSeconds
    }

    /// WHY an initializer written by hand:
    /// `prewarmTimeoutSeconds` needs a default, so that giving models their own
    /// budget did not mean writing `120` onto seven entries with nothing to say
    /// about it. `firstPreparationSeconds` (issue #432) needs one for the stronger
    /// reason that most entries have no measurement, and `nil` has to stay
    /// distinguishable from a number somebody typed. A `let` carrying an inline
    /// initial value is excluded from the
    /// implicit memberwise initializer entirely, so a default is only reachable
    /// through an explicit initializer — or by making the property a `var`, which
    /// would leave the catalogue with one mutable stored field among eight.
    ///
    /// Deliberately internal rather than public: nothing outside DictusCore builds a
    /// `ModelInfo`, and the implicit initializer this replaces was internal too.
    init(
        identifier: String,
        displayName: String,
        sizeBytes: Int64,
        engine: SpeechEngine,
        accuracyScore: Double,
        speedScore: Double,
        description: String,
        visibility: CatalogVisibility,
        prewarmTimeoutSeconds: Int = ModelInfo.defaultPrewarmTimeoutSeconds,
        firstPreparationSeconds: Int? = nil
    ) {
        self.identifier = identifier
        self.displayName = displayName
        self.sizeBytes = sizeBytes
        self.engine = engine
        self.accuracyScore = accuracyScore
        self.speedScore = speedScore
        self.description = description
        self.visibility = visibility
        self.prewarmTimeoutSeconds = prewarmTimeoutSeconds
        self.firstPreparationSeconds = firstPreparationSeconds
    }

    // MARK: - Deprecated label properties (backward compat)

    /// Use accuracyScore instead. Kept temporarily for existing UI references.
    @available(*, deprecated, message: "Use accuracyScore gauge instead")
    public var accuracyLabel: String {
        switch accuracyScore {
        case 0.8...: return "Best"
        case 0.5...: return "Better"
        default: return "Good"
        }
    }

    /// Use speedScore instead. Kept temporarily for existing UI references.
    @available(*, deprecated, message: "Use speedScore gauge instead")
    public var speedLabel: String {
        switch speedScore {
        case 0.8...: return "Fast"
        case 0.5...: return "Balanced"
        default: return "Slow"
        }
    }

    // MARK: - Catalog

    /// Models available for new downloads. Excludes deprecated Tiny/Base.
    /// On iOS 17+, includes the FluidAudio models (Parakeet, Nemotron). On iOS 16 they
    /// are filtered out.
    ///
    /// WHY runtime OS version check instead of #available:
    /// ModelInfo is in DictusCore (a framework), not the app target.
    /// Static properties can't use @available. ProcessInfo gives the same
    /// result at runtime, ensuring iOS 16 users never see Parakeet models
    /// they can't download or use.
    public static let all: [ModelInfo] = {
        let isIOS17OrLater = ProcessInfo.processInfo.operatingSystemVersion.majorVersion >= 17
        return allIncludingDeprecated.filter { model in
            guard model.visibility == .available else { return false }
            // Hide the FluidAudio models on iOS 16. Nemotron takes Parakeet's gate (#558):
            // iOS 17 is also FluidAudio 0.15.7's own floor.
            switch model.engine {
            case .parakeet, .nemotron, .cohere:
                // Cohere Nano (#1164): FluidAudio's floor again, and its bundles declare iOS 17.
                // Whether the Models screen offers it is `CohereNanoExperiment`'s call.
                return isIOS17OrLater
            case .whisperKit:
                return true
            case .apple:
                // Not a download: Apple's engine has its own card (`SpeechEngineChoice`).
                return false
            }
        }
    }()

    /// All known models including deprecated ones. Used for backward compatibility
    /// so already-downloaded Tiny/Base models still resolve and function.
    ///
    /// SIZES — measured 2026-08-23 against the repositories, issue #372.
    ///
    /// Every `sizeBytes` below is the exact sum of the files `ModelRepoDownloader`
    /// selects for that model: the recursive contents of `<identifier>/` in
    /// `argmaxinc/whisperkit-coreml` for WhisperKit, and the four required
    /// `.mlmodelc` folders plus root-level `.json`/`.txt` in
    /// `FluidInference/parakeet-tdt-0.6b-v3-coreml` for Parakeet. That is the
    /// number the user's connection actually has to carry, and it is what the
    /// progress bar counts down from.
    ///
    /// The previous values understated the download by up to 2.04x — Small
    /// announced 250 MB and pulled 486 MB. They were the sizes of OpenAI's
    /// PyTorch checkpoints (39/74/244/769 MB), not of the Core ML bundles Argmax
    /// serves, so nothing about them was ever measured here.
    ///
    /// `ModelCatalogueSizeAuditTests` re-measures these on demand; a divergence
    /// that appears in the field is logged by `ModelRepoDownloader` as
    /// `modelDownloadSizeMismatch`.
    public static let allIncludingDeprecated: [ModelInfo] = [
        ModelInfo(
            identifier: "openai_whisper-tiny",
            displayName: "Tiny",
            sizeBytes: 76_635_397,
            engine: .whisperKit,
            accuracyScore: 0.3,
            speedScore: 1.0,
            description: "Fast but inaccurate",
            visibility: .deprecated
        ),
        ModelInfo(
            identifier: "openai_whisper-base",
            displayName: "Base",
            sizeBytes: 146_719_453,
            engine: .whisperKit,
            accuracyScore: 0.4,
            speedScore: 0.9,
            description: "Fast but inaccurate",
            visibility: .deprecated
        ),
        // Speed scores recalibrated 2026-05-09 from measured RTF on iPhone 15 Pro Max
        // (issue #168 audit / PR #170): small ~17×, medium ~4×, turbo ~2.7×.
        // The pre-recalibration scores ranked turbo above medium for speed, which
        // contradicted measurement and misled users at model selection.
        ModelInfo(
            identifier: "openai_whisper-small",
            displayName: "Small",
            sizeBytes: 486_487_465,
            engine: .whisperKit,
            accuracyScore: 0.6,
            speedScore: 0.95,
            description: "Accurate and balanced",
            visibility: .available
        ),
        ModelInfo(
            identifier: "openai_whisper-small_216MB",
            displayName: "Small (Quantized)",
            // 217 MB measured against a name that says 216 MB — the name holds.
            sizeBytes: 217_350_763,
            engine: .whisperKit,
            accuracyScore: 0.55,
            speedScore: 0.95,
            description: "Compact and fast",
            visibility: .available
        ),
        ModelInfo(
            identifier: "openai_whisper-medium",
            displayName: "Medium",
            sizeBytes: 1_529_654_233,
            engine: .whisperKit,
            accuracyScore: 0.8,
            speedScore: 0.55,
            description: "Best accuracy",
            visibility: .available,
            // 32s cold, the figure issue #432 sets against the Turbo readings as the
            // gap the preparation copy has to carry. A model that is ready in half a
            // minute and one that takes four cannot honestly share one sentence, and
            // before #432 they did.
            firstPreparationSeconds: 32
        ),
        ModelInfo(
            identifier: "parakeet-tdt-0.6b-v3",
            displayName: "Parakeet v3",
            // The one entry that OVERSTATED: 800 MB announced, 483 MB served.
            //
            // Re-derived 2026-09-14 for FluidAudio 0.15.7 (#558), by the method above
            // `allIncludingDeprecated`: the joint in the v3 set is now
            // `JointDecisionv3.mlmodelc` (12 658 756 bytes) and it REPLACES
            // `JointDecision.mlmodelc` (12 656 200 bytes) in the files the downloader
            // selects, it does not add to them. Hence +2 556 bytes over the 0.12 figure
            // of 483 254 686, not +12.7 MB.
            sizeBytes: 483_257_242,
            engine: .parakeet,
            accuracyScore: 0.85,
            speedScore: 0.85,
            description: "Fast and accurate (NVIDIA)",
            visibility: .available
            // No `prewarmTimeoutSeconds` here, and that is a decision rather than an
            // omission (issue #422). This entry takes the 120s default, which is
            // INHERITED, not chosen: it is the Phase 37 global from issue #104, and that
            // global was itself calibrated on this very model — a ~17s Parakeet Encoder
            // compile on one iPhone 15 Pro Max. So the number sits at roughly seven
            // times the only reading anybody has ever taken of the work it bounds.
            //
            // It was left alone on purpose when #422 finally made this path read the
            // field. Until then the budget was purely declarative here and nothing
            // enforced it, so tightening it in the same change would have introduced a
            // failure mode into the model a new user compiles during onboarding, on the
            // strength of a reading from one device in one thermal state. #422's own
            // acceptance forbids exactly that: onboarding must not start failing where
            // it used to succeed. No hang has ever been observed on this path either,
            // which is the second reason to stay generous — the guard is closing the
            // absence of a guard, not a reported symptom.
            //
            // THE FRESH FIGURE ARRIVED, and it agrees with the old one. Measured
            // 2026-08-30 on an iPhone 15 Pro Max (iPhone16,2), on a device already at
            // `thermal=serious`:
            //
            //     modelCompilationCompleted parakeet-tdt-0.6b-v3 duration=17252ms
            //
            // 17.25s against a 120s budget — 7x headroom, and within a second of the
            // ~17s Phase 37 encoder reading the default was calibrated on five months
            // earlier. Two independent readings that close together are the strongest
            // argument available for leaving this number exactly where it is: it is
            // still inherited rather than derived, but it is no longer resting on a
            // single figure nobody had rechecked.
            //
            // It is also the first Parakeet compile anyone has watched finish through
            // the guarded path, which is what #422 asked for.
            //
            // `firstPreparationSeconds` is deliberately still nil. Promoting 17s into it
            // would put a duration on the onboarding preparation screen for the default
            // model (issue #432), which is a copy decision about the first thing a new
            // user sees, not a consequence of measuring a compile. One reading, on the
            // fastest hardware this model is offered on, is thin ground for a promise
            // made to every device. Worth doing, deliberately not done here.
        ),
        // Nemotron 3.5 ASR, multilingual ship, 2240 ms chunk tier (#558). An ADDED option
        // for a user whose French Parakeet drifts into pseudo-English, never a replacement:
        // Parakeet stays the recommended default and `recommendedIdentifier(for:)` never
        // returns this. Whether it stays in the catalogue at all is decided on device after
        // #558's test list.
        ModelInfo(
            identifier: NemotronModelRepository.catalogueIdentifier,
            displayName: "Nemotron 3.5",
            // Measured 2026-09-14 from the repository tree: every file under
            // `multilingual/2240ms/` of the repository `NemotronModelRepository` names
            // (encoder 565 MB, decoder_joint 49 MB, decoder 30 MB, joint 19 MB, the
            // preprocessor, `metadata.json`, `tokenizer.json`). The downloader takes the
            // whole folder, so this is the download.
            sizeBytes: 664_846_846,
            engine: .nemotron,
            // HAND-ASSIGNED, like every other entry's accuracy. #552 measured it below
            // Parakeet on clean French (9.40% against 2.56% WER on the one long sample with
            // no drift) and above Whisper Small on the two drift samples (10.75% against
            // 16.82%, 10.41% against 13.88%). 0.75 sits between Small (0.6) and Parakeet
            // (0.85), which is what those numbers say, without pretending to be derived.
            accuracyScore: 0.75,
            // UNMEASURED ON A PHONE. On a Mac it transcribes at 90-141x real time, the same
            // order as Parakeet, and a Mac figure says nothing about an iPhone (Parakeet
            // loads in under a second there and in 17 s on the phone). Parakeet's 0.85
            // until the device test list gives a number.
            speedScore: 0.85,
            description: "Locks the language you speak (NVIDIA)",
            visibility: .available,
            // 300 s, the Turbo entries' budget, not the 120 s default. The first compile of a
            // 665 MB model on an iPhone has never been watched, and it is the one reading
            // #558 exists to take: a default that cut it off would turn that measurement
            // into a failure. Same reasoning as Turbo's, see there.
            prewarmTimeoutSeconds: 300
            // No `firstPreparationSeconds` until a device reading exists (#432's rule).
        ),
        // Cohere Transcribe 2 Nano, INT8 encoder + FP16 decoder (#1164). An ADDED option behind
        // `CohereNanoExperiment`, never a replacement: `recommendedIdentifier` never returns it.
        // The study (docs/research/1164-cohere-transcribe-2-nano.md) measured it on a Mac only.
        ModelInfo(
            identifier: CohereNanoModelRepository.catalogueIdentifier,
            displayName: "Cohere Nano",
            // Measured 2026-12-09 from the repository tree at `98f452ae`: the three entries
            // `CohereNanoModelRepository.downloadPrefixes` selects, encoder 361 MB, decoder
            // 168 MB, vocabulary 0.3 MB. The downloader takes exactly those, so this is the
            // download.
            sizeBytes: 529_794_507,
            engine: .cohere,
            // HAND-ASSIGNED. On our French recordings the study measured 4.2 % WER against
            // Whisper Small's 7.7 % and Parakeet's 12.5 % on the readings without drift [Mac];
            // English within a point of both. Parakeet's 0.85 is the closest honest claim
            // until a device run says otherwise.
            accuracyScore: 0.85,
            // UNMEASURED ON A PHONE. 43x real time on a Mac against Parakeet's 89x and Whisper
            // Small's 29x: between the two.
            speedScore: 0.8,
            description: "Accurate in French, 14 languages (Cohere)",
            visibility: .available,
            // Nemotron's 300 s, for Nemotron's reason: a first compile of this model on an
            // iPhone has never been watched, and a default that cut it off would turn the
            // first device test into a failure.
            prewarmTimeoutSeconds: 300
            // No `firstPreparationSeconds` until a device reading exists (#432's rule).
        ),
        // Phase 37 (issue #104): Whisper Turbo re-introduced using an Argmax
        // iPhone-supported QUANTIZED variant.
        //
        // The previous non-quantized `openai_whisper-large-v3_turbo` identifier was
        // the root cause of the historical failures (2026-03 removals + 2026-04-22
        // retest on iPhone 15 Pro Max): that build is M-series-only and triggers
        // `ANE model load has failed ... Must re-compile the E5 bundle` on iPhone
        // ANE regardless of chip generation, because the non-quantized TextDecoder
        // exceeds the mobile ANE's memory budget. That remains true of the identifier
        // it names; both quantized variants below are unaffected by it.
        //
        // Issue #408 changed WHICH quantized variant "Turbo" means. On the French
        // dictation corpus measured 2026-08-25 for #171
        // (https://github.com/getdictus/dictus-ios/issues/171#issuecomment-5409496092)
        // `_954MB` won no clip of five and hallucinated on three, and translated a
        // French sentence carrying English loanwords into English instead of
        // transcribing it. `_v20240930_turbo_632MB` won or tied on four of five,
        // hallucinated on one, and is 39% smaller. Both ship the same four
        // `.mlmodelc` artefacts and carry the same Argmax device gate, so
        // `directoryPatterns`, `requiredPaths` and the RAM rule all stay as they were.
        //
        // Source of truth: https://huggingface.co/argmaxinc/whisperkit-coreml/blob/main/config.json
        // The A15 family (iPhone14) and the A16/A17 Pro/A18/A19 family (iPhone15,
        // iPhone16, iPhone17, iPhone18, iPad15,7-8, iPad16,1-2) list BOTH quantized
        // turbo variants as supported. Neither is listed for A12/A13 or A14.
        ModelInfo(
            identifier: "openai_whisper-large-v3-v20240930_turbo_632MB",
            displayName: "Turbo",
            // 645 MB measured against a name that says 632 MB — the same gap the
            // `_954MB` entry below carries, for the same reason. AudioEncoder
            // (429 MB) + TextDecoder (203 MB) come to the 632 MB in the name, which
            // is the model; `directoryPatterns: ["<variant>/"]` then pulls the whole
            // folder, including the 12 MB TextDecoderContextPrefill.mlmodelc that
            // `requiredPaths` does not require. The name describes the model; this
            // constant describes the download.
            //
            // Re-derived 2026-08-25 by the method described above
            // `allIncludingDeprecated`, which reproduces `1_052_848_880` exactly.
            sizeBytes: 645_668_913,
            engine: .whisperKit,
            // `speedScore` MEASURED on device 2026-08-25, iPhone 15 Pro Max, iOS 26.6,
            // build `0d88286@HEAD`: 47.33 s of French dictation transcribed in 5 393 ms,
            // so **8.78x realtime**, and 8.8x to 12.5x across the shorter clips in the
            // same session. That falsifies #171's hypothesis 1, which predicted this
            // variant would stay slower than Medium because turbo distils only the
            // decoder.
            //
            // Medium's comparison points, both on this device and both slower: 4.16x
            // measured warm in #171 (2026-05-09, a different build), and 6.10x measured
            // cold in the same session as the reading above. Turbo beats it either way,
            // by somewhere between 1.4x and 2.1x — the spread is what happens when the
            // two numbers come from different sessions and different warm states, and
            // it is stated here rather than collapsed into the flattering end of it.
            //
            // The scale's other measured anchors, all iPhone 15 Pro Max: Small 17.3x at
            // 0.95, Medium 4.16x at 0.55. 8.78x sits between them, hence 0.75 — one
            // notch under Parakeet, clearly above Medium, which is what the numbers say
            // and what the card has to convey.
            //
            // `accuracyScore` 0.9 is unchanged and still HAND-ASSIGNED, like every other
            // entry's. The #171 corpus run puts this variant at or above Parakeet (0.85)
            // and above Medium (0.8), so 0.9 is consistent with what was measured — but
            // consistent is not derived. A real WER recalibration of the whole catalogue
            // is still owed and still needs its own issue.
            accuracyScore: 0.9,
            speedScore: 0.75,
            description: "Most accurate, and fast",
            visibility: .available,
            // 300s. It began as a GUESS (issue #406) — 2.5x a "~2 min" figure that
            // described the `_954MB` variant this entry replaced, at a time when the
            // flat 120s guard had cut every attempt short and nobody had watched a
            // Turbo compile finish on an iPhone. The readings have since arrived and
            // the guess survives them, so it stays.
            //
            // Four cold readings, iPhone 15 Pro Max, set out in full above
            // `preloadDeadlineSeconds(for:)`: 236s, 212s and still running when
            // interrupted, 202s, 210s. 300 clears the slowest of them by 27%, which is
            // the headroom a colder, busier or fuller device needs. Do NOT shrink 300
            // to hug 236: that is one device, in one thermal state, with one amount of
            // free disk, and the TestFlight report behind issue #406 came from a phone
            // with 5.3 GB free of 254 GB.
            //
            // It bounds the WAIT, not the compile — see #427 and the note at the call
            // site. Core ML cannot be interrupted mid-compile, so at the deadline the
            // app stops awaiting it and the compile is left to finish and warm the
            // cache; a retry then costs seconds instead of minutes. This comment used
            // to say the budget only reports and never interrupts, which was true of
            // the task-group version #427 replaced.
            //
            // The maintainer's iPhone 15 Pro Max hit the old flat 120s guard on THIS
            // variant on 2026-08-25, which is what shows issue #408's 39% size cut
            // does not on its own bring the compile inside the old budget.
            prewarmTimeoutSeconds: 300,
            // 236s: the SLOWEST of those four readings, not their middle. This number
            // is turned into a promise on the preparation screen (issue #432), and the
            // only expensive error a promise about a wait can make is being shorter
            // than the wait.
            firstPreparationSeconds: 236
        ),
        // Superseded by the entry above (issue #408). Kept resolvable, and only
        // resolvable: a user who already pulled 1.05 GB of Turbo on an earlier build
        // keeps dictating with it, keeps seeing it in the Settings "Downloaded"
        // section, and can delete it from there — while `available(on:)` stops
        // offering it, so nobody downloads it again. Same soft-deprecation contract
        // as Tiny/Base, and the reason there is no launch-time `activeModel` rewrite:
        // that would have cost an existing Turbo user either a 645 MB download they
        // did not ask for or a silent move off the model they picked.
        //
        // WHY the display name gains a qualifier: a user who holds both variants
        // would otherwise read two rows both called "Turbo" in that section, with
        // nothing but the size to separate them. Follows "Small (Quantized)".
        ModelInfo(
            identifier: "openai_whisper-large-v3_turbo_954MB",
            displayName: "Turbo (Legacy)",
            // 1052 MB measured against a name that says 954 MB, and both are right:
            // TextDecoder + AudioEncoder + their `.mil` files come to ~954 MB, which
            // is the model. The folder also ships TextDecoderContextPrefill.mlmodelc
            // (98 MB), which `directoryPatterns: ["<variant>/"]` pulls even though
            // `requiredPaths` does not require it. The name describes the model; this
            // constant describes the download.
            sizeBytes: 1_052_848_880,
            engine: .whisperKit,
            accuracyScore: 0.9,
            speedScore: 0.2,
            description: "Most accurate but slowest",
            visibility: .deprecated,
            // The same 300s as the entry that supersedes it, for a stronger reason:
            // `_954MB` is the variant the 2026-08-25 TestFlight report actually timed
            // out on at 120s. Declaring 120 here would leave the catalogue asserting a
            // budget the field has already disproved for this exact model.
            //
            // Unreachable in practice: `available(on:)` no longer offers this variant,
            // so no download — and therefore no prewarm — can start for it. Kept
            // correct rather than kept convenient.
            prewarmTimeoutSeconds: 300
            // No `firstPreparationSeconds`, and that is a fact rather than an
            // oversight: the flat 120s guard cut every compile of this variant short,
            // so nobody has ever seen one finish. A user who still holds it can reach
            // the preparation screen through a launch preload, and there it is told
            // the wait happens once — with no duration invented for it (issue #432).
        )
    ]

    // MARK: - Announced size vs. served size (issue #372)

    /// How far a declared size may sit from what the repository actually serves
    /// before it counts as drift.
    ///
    /// Generous on purpose: a repository gaining a metadata file is not news, a
    /// repack that doubles the payload is. Declared here rather than at either
    /// call site so the download-time check and the audit test cannot disagree
    /// about what "correct" means.
    public static let sizeTolerance = 0.05

    /// Whether the announced size has drifted from what the repository serves.
    ///
    /// The real total is only knowable after a network round trip the model card
    /// does not make, so `sizeBytes` has to stay a hand-written constant and will
    /// drift again the next time a repository is repacked. This predicate is how
    /// that drift gets noticed: `ModelRepoDownloader` calls it the moment it has
    /// both numbers, and `ModelCatalogueSizeAuditTests` calls it on demand.
    public func sizeHasDrifted(fromMeasured measuredBytes: Int64) -> Bool {
        guard sizeBytes > 0, measuredBytes > 0 else { return false }
        return abs(Double(measuredBytes - sizeBytes)) / Double(sizeBytes) > Self.sizeTolerance
    }

    /// Set of all supported model identifiers for quick lookup.
    /// Uses allIncludingDeprecated so downloaded Tiny/Base models still resolve.
    public static let supportedIdentifiers: Set<String> = Set(allIncludingDeprecated.map(\.identifier))

    /// Look up a model by its WhisperKit identifier.
    /// Searches allIncludingDeprecated so deprecated models are still resolvable.
    /// Returns nil if the identifier is not in the supported list.
    public static func forIdentifier(_ id: String) -> ModelInfo? {
        allIncludingDeprecated.first { $0.identifier == id }
    }

    /// The Parakeet v3 catalogue identifier. Named because the pre-A14 rule (#963) and
    /// the keyboard gate both single it out.
    public static let parakeetV3Identifier = "parakeet-tdt-0.6b-v3"

    // MARK: - Device-compatible Recommendation

    /// Returns the recommended model identifier based on hardware compatibility
    /// first, then device RAM.
    ///
    /// WHY compatibility before RAM:
    /// Argmax only supports Tiny/Base on A12/A13 chips, while A14 devices with the
    /// same 4 GB RAM tier support Small — so RAM alone cannot separate them, and
    /// recommending Small on an iPhone 11 traps onboarding in Core ML optimization
    /// and can jetsam the app (issue #362). `DeviceCapabilities.isPreA14` owns that
    /// test for iPhones and iPads alike; `isSupported(on:)` reads the same predicate.
    /// Since #963 the pre-A14 answer is Parakeet v3, loaded on the CPU, whatever the RAM:
    /// it is the only model those devices are offered (see `preA14SelectableIdentifiers`).
    /// After the exception, Parakeet v3 (~483 MB) remains the pick for >= 6 GB, and for
    /// 4 GB on an A15 or later (#921).
    ///
    /// WHY in ModelInfo (not ModelManager):
    /// This is catalog-level logic — which model fits this device. It doesn't
    /// depend on download state or any @Published properties. Accessible from
    /// both ModelManager and onboarding without passing an ObservableObject.
    ///
    /// WHY a function taking `DeviceCapabilities` instead of a cached static let:
    /// Phase 37 introduces per-device gating that needs deterministic inputs for
    /// unit testing. The caller-less overload still exists for convenience — it
    /// reads the current device, same behaviour as before.
    ///
    /// SINCE #649 this is the device half of the rule only: the recommendation for a
    /// language Parakeet speaks, which includes all four Dictus keyboard languages.
    /// `recommendedIdentifier(forSpokenLanguage:on:)` is the whole rule and calls this.
    /// `available(on:)` still calls it directly, because the only thing it asks of the
    /// recommendation is the pre-A14 exception, which does not depend on language.
    public static func recommendedIdentifier(for capabilities: DeviceCapabilities) -> String {
        if capabilities.isPreA14 {
            // #963: the one model these devices are offered, so the recommendation and
            // `preA14SelectableIdentifiers` cannot disagree.
            return parakeetV3Identifier
        }
        // #921: Parakeet also runs well on a 4 GB A15. Measured on an iPhone 13
        // (iPhone14,5), TestFlight 39.804: 126 s of audio transcribed in 14.5 s, no
        // failure. No 4 GB A14 was measured, so the iPhone 12 family keeps Small.
        let parakeetFits = capabilities.physicalMemoryGB >= 6
            || (capabilities.isA15OrLater && capabilities.physicalMemoryGB >= 4)
        return parakeetFits ? parakeetV3Identifier : "openai_whisper-small"
    }

    /// The Turbo variant the catalogue offers (issue #408).
    static let turboIdentifier = "openai_whisper-large-v3-v20240930_turbo_632MB"

    /// Both quantized Turbo variants, the offered one and the superseded `_954MB`. Argmax lists
    /// them for exactly the same devices, so every rule about Turbo applies to both.
    public static let turboIdentifiers: Set<String> = [
        turboIdentifier,
        "openai_whisper-large-v3_turbo_954MB"
    ]

    /// The model to recommend to someone who speaks `spokenLanguage` on `capabilities`
    /// (#649).
    ///
    /// WHY THE LANGUAGE IS AN INPUT NOW: until #649 the rule read the device only, so a
    /// Chinese speaker on a 6 GB iPhone was recommended Parakeet, which does not speak
    /// Chinese (NVIDIA documents 25 European languages, `ModelLanguageSupport.parakeetV3`).
    ///
    /// The rule, in order:
    /// 1. A pre-A14 device gets Parakeet whatever the language (#963): it is the only
    ///    model those devices are offered. A spoken language outside Parakeet's 25 has no
    ///    model there; that is the accepted cost of the rule (Pierre, 2026-11-16).
    /// 2. A language Parakeet speaks gets today's answer too: Parakeet on 6 GB or more
    ///    and on a 4 GB A15 or later (#921), Small below. All four Dictus keyboard languages land here, so nobody who
    ///    onboarded before #649 sees their recommendation move.
    /// 3. Any other language gets the best Whisper the device runs reliably: Turbo where
    ///    Argmax lists it AND the catalogue's own Turbo gate (6 GB) lets it run, Small
    ///    everywhere else.
    ///
    /// WHY TURBO AND NOT MEDIUM for rule 3: Medium is in no iPhone entry of Argmax's
    /// matrix, and it is the larger download (1.53 GB against 646 MB). Turbo is listed from
    /// the A15 on, it is the variant #408 chose after the #171 corpus run (won or tied four
    /// clips of five), it transcribes at 8.78x real time on an iPhone 15 Pro Max against
    /// Medium's 4.16-6.10x, and on the one Mandarin capture taken (18.6 s, poor audio,
    /// 2026-08-25) it came back mostly right where Medium returned only a subtitle
    /// artefact. One noisy clip is an anecdote, not a CER run; it is cited because it is
    /// the only Chinese evidence there is, and it does not point the other way. The history #144
    /// recorded belongs to the `_954MB` variant and to dictation reaching an unloaded
    /// model; #408 replaced the first and #164 gated the second.
    ///
    /// WHAT TURBO STILL COSTS, stated rather than hidden: its first preparation takes
    /// about four minutes on an iPhone 15 Pro Max (236 s, the slowest of four cold
    /// readings), and nobody has timed one on an A15. Small is the fallback rule 3 uses on
    /// every device that is not inside both gates.
    public static func recommendedIdentifier(
        forSpokenLanguage spokenLanguage: String,
        on capabilities: DeviceCapabilities
    ) -> String {
        if capabilities.isPreA14 || ModelLanguageSupport.parakeetV3LanguageCodes.contains(spokenLanguage) {
            return recommendedIdentifier(for: capabilities)
        }
        if capabilities.isA15OrLater,
           let turbo = forIdentifier(turboIdentifier),
           turbo.isSupported(on: capabilities) {
            return turboIdentifier
        }
        return "openai_whisper-small"
    }

    /// The recommendation for this device and the language the current settings say the
    /// user speaks (see `SpokenLanguage.forRecommendation()`).
    public static func recommendedIdentifier() -> String {
        recommendedIdentifier(
            forSpokenLanguage: SpokenLanguage.forRecommendation(),
            on: DeviceCapabilities.current()
        )
    }

    /// Whether the given model identifier is the one recommended for this device and the
    /// user's language. Drives the "Recommended" mark on the Models screen, which has to
    /// agree with the model onboarding installed (#649).
    public static func isRecommended(_ identifier: String) -> Bool {
        identifier == recommendedIdentifier()
    }

    // MARK: - Per-device gating (Phase 37, issue #104)

    /// Whether this model is safe to expose on a device with the given capabilities.
    ///
    /// For the quantized Whisper Turbo variants (`_v20240930_turbo_632MB` and the
    /// deprecated `_954MB`): requires an A15 or later (#660), not an iPad Pro M4 (#931), and ≥ 6 GB RAM. This matches Argmax's published
    /// compatibility matrix: the iPhone 14/15/16/17 families (iPhone14,X through
    /// iPhone18,X in Apple identifier nomenclature) list both variants as supported,
    /// and those devices ship with 6 GB+ RAM.
    /// For every other model: returns true — existing catalog entries have already
    /// been validated on the minimum supported device class.
    ///
    /// Called from the Settings UI to decide whether the Turbo row appears in the
    /// "Available" section. Backend paths (ModelManager download/delete, already-
    /// downloaded list) intentionally do NOT filter by this, so a user who obtained
    /// Turbo under a more permissive build can still manage it.
    /// The only model a pre-A14 device (`DeviceCapabilities.isPreA14`) is offered: Parakeet
    /// v3, loaded on the CPU there (`parakeetComputePolicy`, #963).
    ///
    /// WHY NOT TINY AND BASE ANY MORE, though Argmax lists them for A12/A13
    /// (https://huggingface.co/argmaxinc/whisperkit-coreml/raw/main/config.json): on
    /// these chips Whisper needs the GPU, so it cannot dictate from the keyboard (#635).
    /// Parakeet on the CPU can, and on `iPad8,1` it was as fast as Base in the app.
    /// Offering one model makes the keyboard work for everyone who follows the
    /// recommendation (Pierre, 2026-11-16).
    static let preA14SelectableIdentifiers: Set<String> = [parakeetV3Identifier]

    /// Why a model cannot run on a given device, or `nil` when it can.
    ///
    /// WHY the reason is modelled here and not phrased here:
    /// the UI has to tell the user which constraint they are looking at (issue #369),
    /// and that sentence must be localized. DictusCore owns the policy; the app layer
    /// maps each case to its French/English wording in `ModelInfo+Localized.swift`.
    public enum IncompatibilityReason: Equatable, Sendable {
        /// The chip cannot run the variant: it predates it in Argmax's support matrix, or
        /// the variant is known to fail on it (Turbo on the iPad Pro M4, #931). Not memory.
        case hardwareGeneration
        /// The device has less RAM than the variant needs.
        case insufficientMemory(requiredGB: Int)
    }

    /// The reason this model cannot run on the given device, or `nil` if it can.
    ///
    /// WHY `isSupported(on:)` delegates here rather than duplicating the rules:
    /// issue #369 renders the reason next to a disabled row, so a divergence between
    /// "is it gated" and "why is it gated" would be visible as a greyed card with no
    /// explanation, or an explanation on a tappable card. One function, no drift.
    public func incompatibilityReason(on capabilities: DeviceCapabilities) -> IncompatibilityReason? {
        // WHY this branch comes first: before A14 the limit is the chip, not memory.
        // Falling through to the RAM rule would leave Small, Small (Quantized) and
        // Medium selectable on an iPhone 11 or an A12X iPad Pro, and downloading any of
        // them reproduces the issue #362 optimization hang. Since #963 Parakeet v3 is
        // the one model left, Tiny and Base included: see `preA14SelectableIdentifiers`.
        if capabilities.isPreA14 {
            return Self.preA14SelectableIdentifiers.contains(identifier) ? nil : .hardwareGeneration
        }
        // Both quantized Turbo variants (issue #408): Argmax lists them for exactly
        // the same device families, so they share one rule. The deprecated `_954MB`
        // is matched here too — it is still installed on devices, so the Settings
        // "Downloaded" row it renders must be able to say why it is disabled.
        //
        // The chip test comes before the RAM test (#660): Argmax lists neither variant for
        // the A14 or the M1 iPads, so a 6 GB iPhone 12 Pro has the memory and lacks the
        // generation. This is the same line `recommendedIdentifier(forSpokenLanguage:on:)`
        // reads through `isA15OrLater`, so the picker and the recommendation agree. It
        // only greys the Available row: an A14 user who installed Turbo under an earlier
        // build keeps it, usable and selectable from the ungated Downloaded section, until
        // they change model themselves. Nothing moves them off it (Pierre, 2026-11-06).
        //
        // The iPad Pro M4 is refused the same way, on a measured failure rather than the
        // matrix (#931, see `DeviceCapabilities.isIPadProM4`). Same consequences: the
        // Available row is greyed, the recommendation falls back through `isSupported`,
        // and an installed Turbo stays usable from the Downloaded section.
        if identifier == CohereNanoModelRepository.catalogueIdentifier {
            return Self.cohereNanoIncompatibilityReason(on: capabilities)
        }
        guard Self.turboIdentifiers.contains(identifier) else { return nil }
        if capabilities.isPreA15 || capabilities.isIPadProM4 { return .hardwareGeneration }
        return capabilities.physicalMemoryGB >= 6 ? nil : .insufficientMemory(requiredGB: 6)
    }

    /// Cohere Nano's device floor (#1164): an A15 or later with 6 GB of memory or more,
    /// Whisper Turbo's floor without Turbo's iPad Pro M4 exception, which is about a Turbo
    /// compile.
    ///
    /// A DECISION, NOT A MEASUREMENT. Nobody has run Nano on an iPhone yet. What it rests on:
    /// the download is Turbo's size (530 MB against 646 MB) and the Neural Engine holds the
    /// weights outside the footprint a Mac reports (200 MB peak there); Hex, which ships Nano
    /// on iPhone, asks for 1,000 MiB free before loading it in its app (`CohereNanoModelStore`,
    /// anomalyco/hex#3548). A 4 GB A15 (iPhone 13, 13 mini) is left out until a device test
    /// says it holds. The first iPhones offered it: iPhone 13 Pro and 13 Pro Max, iPhone 14
    /// and 14 Plus.
    static func cohereNanoIncompatibilityReason(on capabilities: DeviceCapabilities) -> IncompatibilityReason? {
        if capabilities.isPreA15 { return .hardwareGeneration }
        return capabilities.physicalMemoryGB >= 6 ? nil : .insufficientMemory(requiredGB: 6)
    }

    public func isSupported(on capabilities: DeviceCapabilities) -> Bool {
        incompatibilityReason(on: capabilities) == nil
    }

    /// The reason the Models screen's Downloaded card for this model is greyed, or `nil`
    /// when it stays usable.
    ///
    /// WHY THE ACTIVE MODEL IS NEVER GREYED: it is the model every dictation runs on right
    /// now. A pre-A14 user who had Base before #963 keeps dictating in the app with it
    /// until Parakeet is downloaded, which then becomes active by itself; a greyed active
    /// card would announce a broken app that still works.
    ///
    /// WHY ONLY BEFORE A14: there the rule is "Parakeet and nothing else" (#963), so an
    /// installed Tiny or Base cannot be selected back once the user has moved on; it can
    /// still be deleted. Everywhere else the Downloaded section stays ungated, so an A14
    /// user who installed Turbo before #660 keeps it selectable (Pierre, 2026-11-06).
    public func downloadedCardIncompatibilityReason(
        on capabilities: DeviceCapabilities,
        isActive: Bool
    ) -> IncompatibilityReason? {
        guard capabilities.isPreA14, !isActive else { return nil }
        return incompatibilityReason(on: capabilities)
    }

    /// The rows the Settings "Available" section should render for this device:
    /// the visible catalog, plus the device's recommended model even when that model
    /// is deprecated.
    ///
    /// WHY incompatible models are NOT filtered out (issue #369, reversing #104):
    /// hiding them told the user nothing, and the absence read as a property of
    /// Dictus rather than of their phone. On a pre-A14 device the gating from
    /// issue #362 would collapse this list to a single entry. They stay in the list
    /// and the card renders them disabled with a reason; `incompatibilityReason(on:)`
    /// is what the view asks. Deprecation still filters — deprecated means superseded,
    /// not unrunnable, so those rows would have nothing to explain.
    ///
    /// WHY the recommendation is force-included (issue #362):
    /// On pre-A14 devices the recommendation is Base, which is `.deprecated` and so
    /// absent from `all`. Without this exception the app has a reachable dead end:
    /// onboarding installs Base, the user downloads a second model, deleting Base
    /// then becomes permitted, and Base cannot be reinstalled from anywhere. Base
    /// stays deprecated globally on purpose — on A14+ Small is strictly better — so
    /// the exception is scoped to the model this device is actually told to use.
    /// Since #963 the pre-A14 recommendation is Parakeet, which is not deprecated, so no
    /// device reaches the exception today. It stays because the dead end it closes
    /// comes back the day a recommendation is a deprecated model again.
    ///
    /// WHY the exception is guarded on `.deprecated` rather than matching the
    /// identifier alone: `all` also drops Parakeet on iOS 16 through a runtime OS
    /// check, while `recommendedIdentifier(for:)` returns Parakeet on any >= 6 GB
    /// device (and any 4 GB A15) regardless of OS. A bare identifier match would smuggle Parakeet back
    /// onto iOS 16. This exception must undo deprecation and nothing else.
    ///
    /// Filters `allIncludingDeprecated` rather than `all` so the rendered order stays
    /// catalog order instead of appending the recommendation at the end.
    public static func available(on capabilities: DeviceCapabilities) -> [ModelInfo] {
        let recommended = recommendedIdentifier(for: capabilities)
        let visibleIdentifiers = Set(all.map(\.identifier))
        return allIncludingDeprecated.filter { model in
            if visibleIdentifiers.contains(model.identifier) { return true }
            return model.visibility == .deprecated && model.identifier == recommended
        }
    }
}
