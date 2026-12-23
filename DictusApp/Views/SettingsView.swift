// DictusApp/Views/SettingsView.swift
// iOS-style grouped settings list with preferences persisted via App Group.
import SwiftUI
import UIKit
import DictusCore

/// Settings screen: Dictus Pro, Transcription, Keyboard (its own page), About.
///
/// WHY @AppStorage with App Group store:
/// Preferences need to be readable by both the main app AND the keyboard extension.
/// @AppStorage with the App Group suite writes to the shared UserDefaults container,
/// making preferences available across processes without any additional sync logic.
///
/// WHY grouped List style:
/// iOS standard settings pattern — users immediately recognize the familiar
/// grouped rows with section headers and footers.
struct SettingsView: View {

    @EnvironmentObject var proStatus: ProStatusManager

    /// The saved dictations, for the destructive row below (#70).
    @EnvironmentObject var history: TranscriptionHistoryStore

    // MARK: - Preferences (App Group persisted)

    /// Transcription (STT) language mode, decoupled from the keyboard language (#226).
    /// Stored as its raw App Group encoding: "follow" (default), "auto", or an
    /// explicit code ("fr"/"en"/"es"/"de"). "follow" preserves the historical
    /// behavior where STT tracks the keyboard language.
    @AppStorage(SharedKeys.transcriptionLanguage, store: UserDefaults(suiteName: AppGroup.identifier))
    private var transcriptionLanguage = TranscriptionLanguageMode.followStoredValue

    @AppStorage(SharedKeys.activeModel, store: UserDefaults(suiteName: AppGroup.identifier))
    private var activeModel = "openai_whisper-small"

    /// Observed so picking Apple's engine on the Models screen redraws the language footer.
    @AppStorage(SharedKeys.speechEngineChoice, store: UserDefaults(suiteName: AppGroup.identifier))
    private var speechEngineChoice = SpeechEngineChoice.downloadedModel.rawValue

    @AppStorage(SharedKeys.liveActivityEnabled, store: UserDefaults(suiteName: AppGroup.identifier))
    private var liveActivityEnabled = true

    /// The dictation microphone (#1287), read by the audio engine when a dictation starts.
    @AppStorage(SharedKeys.audioInputPreference, store: UserDefaults(suiteName: AppGroup.identifier))
    private var microphone: AudioInputPreference = .defaultOption

    /// The inactivity timeout (#380). `@AppStorage` stores an enum with a `String` raw
    /// value as that string, and reads an unknown one back as the default, which is the
    /// same fallback `WarmEngineTimeout.option()` applies on the engine's side.
    @AppStorage(SharedKeys.warmEngineTimeout, store: UserDefaults(suiteName: AppGroup.identifier))
    private var warmEngineTimeout: WarmEngineTimeoutOption = .defaultOption

    /// Post-STT polish toggle (issue #141). Off by default — opt-in measurement at round 1.
    @AppStorage(SharedKeys.polishEnabled, store: UserDefaults(suiteName: AppGroup.identifier))
    private var polishEnabled = false

    #if DEBUG
    /// Debug-only: logs autocorrect decisions with user text to the debug log.
    /// This toggle only exists in DEBUG builds — the Release binary doesn't contain
    /// either this @AppStorage or the AutocorrectDebugLog code that reads it.
    @AppStorage(SharedKeys.autocorrectDebugLogging, store: UserDefaults(suiteName: AppGroup.identifier))
    private var autocorrectDebugLogging = false

    /// Debug-only: the keyboard never opens the voice note reader by itself; a tap on
    /// ☰ still does (#637 decision 3, #639). Stored inverted — "disabled" —
    /// so the key's absence, which is every Release build and every fresh install, is
    /// the default "auto-open". Read by the keyboard at each appearance.
    @AppStorage(SharedKeys.debugVoiceNoteAutoOpenDisabled, store: UserDefaults(suiteName: AppGroup.identifier))
    private var voiceNoteAutoOpenDisabled = false

    /// Debug-only: every polish call throws Apple's safety refusal, so the #455 sentence
    /// can be seen without a phrase Apple refuses. Read by `PolishService` in the
    /// keyboard and the app; off writes false, which is the same as the key's absence.
    @AppStorage(SharedKeys.debugPolishRefusalForced, store: UserDefaults(suiteName: AppGroup.identifier))
    private var polishRefusalForced = false

    /// Debug-only: Smart Modes read as `deviceNotEligible`, so the screens an iPhone
    /// without Apple Intelligence gets (#922) can be walked on a capable iPhone. Read
    /// live by `SmartModeAvailability.engineState` in both processes; `ProStatusManager`
    /// reads the capability once per launch, hence the relaunch the footer asks for.
    @AppStorage(SharedKeys.debugAppleIntelligenceUnsupported, store: UserDefaults(suiteName: AppGroup.identifier))
    private var appleIntelligenceUnsupported = false
    #endif

    /// Whether the currently active model uses the Parakeet engine (CTC/TDT).
    /// Parakeet auto-detects language — the language picker has no effect on it.
    ///
    /// Nemotron is NOT Parakeet here (#558), even though both run through FluidAudio: the
    /// setting forces Nemotron's language, so the "only applies to Whisper models" caveat
    /// this drives must not show while it is active.
    private var isParakeetActive: Bool {
        activeEngine == .parakeet
    }

    /// The engine that dictates now, Apple's included (#1083). Reads the three stored
    /// values it depends on so that a change to any of them redraws the footer.
    private var activeEngine: SpeechEngine? {
        _ = (activeModel, speechEngineChoice, transcriptionLanguage)
        return ActiveSpeechEngine.current()?.engine
    }

    /// Whether Auto-detect's "any language Whisper supports" sentence describes the active
    /// engine. Only Whisper's, or no model at all, which is how the footer read before #558.
    /// Parakeet already has its caveat, and Nemotron's auto-detect is not Whisper's.
    private var describesWhisperAutoDetect: Bool {
        switch activeEngine {
        case .whisperKit, nil:
            return true
        case .parakeet, .nemotron, .apple, .cohere:
            return false
        }
    }

    /// Tracks log export async operation for spinner display.
    @State private var isExporting = false
    @State private var exportURL: URL?

    /// Hidden polish debug screen (#141). Reached via long-press 3s on the Version row.
    @State private var showPolishDebug = false

    /// Confirmation dialog for emptying the transcription history (#70).
    @State private var showClearHistoryConfirmation = false

    /// What "Clear history" could not delete, for its alert (#1278).
    @State private var clearHistoryFailure: HistoryDeletionFailure?

    /// Whether "Clear history" has anything to delete, polish journal included
    /// (#906). Kept in state because nothing publishes a change to the journal:
    /// refreshed when the screen appears, when the app comes back to the
    /// foreground, and after the row runs.
    @State private var hasSomethingToClear = false

    @Environment(\.scenePhase) private var scenePhase

    /// The page beside this list in the iPad's two columns (#1176), or nil in the single
    /// column every iPhone draws. Set, a row that opens a page selects it instead of
    /// pushing it (`SettingsColumnsView`).
    private let columnSelection: Binding<SettingsPage>?

    init(columnSelection: Binding<SettingsPage>? = nil) {
        self.columnSelection = columnSelection
    }

    /// The feedback sheet (#565). Its content lives in `FeedbackComposer` so a
    /// closed sheet keeps what the user typed.
    @State private var showFeedback = false

    /// The running version's release notes (#974), read once: the bundle does not change
    /// while the app runs.
    @State private var releaseNotes = ReleaseNotes.current()

    /// Drives the Dictus Pro hub's cover, opened by the one Dictus Pro row (#216).
    @State private var showPaywall = false

    /// Whether the Dictus Pro row renders at all (#236, #577, #216).
    ///
    /// `paywallVisible` decides what may be **sold**; this decides whether a user
    /// can **manage** what they already have. The two coincide in Release and part
    /// company in Debug, because `PremiumFlags.debugProEntitlementForced` (#460)
    /// grants the entitlement without opening the paywall.
    ///
    /// WHY that split has to exist: `SmartModeListView` is the only screen in the
    /// app that pins or reorders a Smart Mode, and since #216 it hangs off the hub
    /// this row opens. With the fan capped at `SmartModeCatalogue.maximumPinnedModes`
    /// and a seed that predates half the catalogue, a forced entitlement without this
    /// exception grants a fan nobody can arrange — which is #460 blocking the work it
    /// exists to protect, one screen further in. Under the force the hub sells
    /// nothing (`ProHubBottomBlock.entitledWithoutPurchase`), so opening the row does
    /// not put anything on sale while the paywall is hidden.
    ///
    /// WHY it is not just `proStatus.isProActive`: that would make the row appear
    /// in Release for any future subscriber whose purchase predates the paywall
    /// flip, which is the state #236 exists to forbid. The exception is compiled out
    /// entirely, so Release has exactly one gate.
    private var proManagementVisible: Bool {
        #if DEBUG
        // Read the revision so flipping the switch redraws this gate, the same
        // reason the binding below reads it.
        _ = proEntitlementRevision
        #endif
        return ProEntry.isVisible
    }

    #if DEBUG
    /// Redraw trigger for the forced-entitlement switch below, the same shape
    /// `KeyboardSettingsView.layoutRevision` uses and for the same reason.
    @State private var proEntitlementRevision = 0

    /// The Developer section's forced-entitlement switch (#460).
    ///
    /// A `Binding` onto `PremiumFlags` rather than an `@AppStorage` on the same key:
    /// #460 asks for **one** source of truth for entitlement, and a second property
    /// wrapper reading the key directly would be a parallel force path — one this
    /// screen could then diverge from without the compiler noticing.
    ///
    /// The setter also refreshes `proStatus` (#460 review). `proStatus.isProActive` is
    /// a published cache of the same answer this switch changes, and every Pro row in
    /// the app redraws off it — without the refresh the switch changed what
    /// `FeatureGate` and the keyboard believed while every observing view kept
    /// rendering the old answer until the next launch. `refreshFromAppGroup` and not
    /// `setProActive`, deliberately: a forced entitlement must never be written into
    /// `SharedKeys.proActive`, where it would outlive the switch.
    private var proEntitlementForced: Binding<Bool> {
        Binding(
            get: {
                _ = proEntitlementRevision
                return PremiumFlags.debugProEntitlementForced
            },
            set: { forced in
                PremiumFlags.debugProEntitlementForced = forced
                proStatus.refreshFromAppGroup()
                proEntitlementRevision += 1
            }
        )
    }
    #endif

    private var proRowTitle: some View {
        Text("Dictus Pro")
            .foregroundColor(.primary)
    }

    // MARK: - Body

    var body: some View {
        List {
            // Section 0: Dictus Pro — always first, and since #216 the only Pro
            // entry in Settings: the hub it opens owns the feature switches and
            // their screens, which a "Pro Features" section used to hold here.
            // Gated behind PremiumFlags.paywallVisible until the first Pro
            // feature ships and ASC setup is done (#236, #79, #215), with the
            // DEBUG exception `proManagementVisible` documents (#577).
            if proManagementVisible {
                Section {
                    Button {
                        showPaywall = true
                    } label: {
                        HStack {
                            Image(systemName: "crown.fill")
                                .foregroundColor(.dictusAccent)
                            // The trial's badge before the checkmark (#593): a checkmark
                            // alone reads as a subscription, and the user on trial is
                            // owed the date it stops.
                            if let daysLeft = proStatus.trialBadgeDaysLeft {
                                // Under the name where the two do not fit on one line: the
                                // iPad's list column, large text (#1346).
                                ViewThatFits(in: .horizontal) {
                                    HStack {
                                        proRowTitle
                                        Spacer()
                                        ProTrialBadge(daysLeft: daysLeft)
                                    }
                                    VStack(alignment: .leading, spacing: 4) {
                                        proRowTitle
                                        ProTrialBadge(daysLeft: daysLeft)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                }
                            } else {
                                proRowTitle
                                Spacer()
                            }
                            if proStatus.trialBadgeDaysLeft == nil && proStatus.isProActive {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundColor(.dictusSuccess)
                                    .accessibilityLabel("Pro active")
                            }
                            // A Button in a List draws no disclosure indicator,
                            // and this row still leads somewhere. Matching the
                            // system one by hand keeps the section reading like
                            // the rows around it.
                            listDisclosureIndicator
                        }
                    }
                }
            }

            // Section 1: Transcription
            Section {
                // STT language, decoupled from the keyboard language (#226).
                // "Follow keyboard language" is the default and preserves the
                // historical coupled behavior. "Auto-detect" lets Whisper pick
                // the language itself, unlocking languages without a Dictus
                // keyboard (Chinese, Italian, …). Explicit entries stay limited
                // to the four tested languages by product decision — the long
                // tail goes through Auto-detect only.
                Picker("Transcription language", selection: $transcriptionLanguage) {
                    Text("Follow keyboard language")
                        .tag(TranscriptionLanguageMode.followStoredValue)
                    Text("Auto-detect")
                        .tag(TranscriptionLanguageMode.autoStoredValue)
                    ForEach(SupportedLanguage.allCases, id: \.rawValue) { lang in
                        Text(lang.displayName).tag(lang.rawValue)
                    }
                }
                if isParakeetActive {
                    Text("Parakeet automatically detects the spoken language. This setting only applies to Whisper models.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Picker("Microphone", selection: $microphone) {
                    ForEach(AudioInputPreference.allCases, id: \.self) { option in
                        microphoneLabel(for: option).tag(option)
                    }
                }
                .accessibilityIdentifier("settings.microphone")
                Text(microphoneCaption)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if PolishAvailability.isToggleVisible {
                    Toggle("Polish transcription", isOn: $polishEnabled)
                    polishStateFooter
                }

                // Dictation rows, here since the keyboard got its own page: both decide
                // how long Dictus stays ready to dictate, not how the keyboard types.
                Toggle("Live Activity", isOn: $liveActivityEnabled)
                    .onChange(of: liveActivityEnabled) { _, enabled in
                        if !enabled {
                            LiveActivityManager.shared.stopStandbyActivity()
                        }
                    }

                // Beside the Live Activity toggle because it decides how long the standby
                // pill lasts (#380). Applied at once: a warm engine re-arms on the new value.
                Picker("Inactivity timeout", selection: $warmEngineTimeout) {
                    ForEach(WarmEngineTimeoutOption.allCases, id: \.self) { option in
                        Text(warmEngineTimeoutLabel(for: option)).tag(option)
                    }
                }
                .onChange(of: warmEngineTimeout) { _, _ in
                    DictationCoordinator.shared.warmEngineTimeoutDidChange()
                }

                // Visible for a subscriber, and for anyone who still has dictated
                // text on the device: saved transcriptions after an entitlement
                // went away (#70), or the polish journal, which every dictation
                // writes Pro or not (#906). See `HistoryAvailability.clearRowIsVisible`.
                if HistoryAvailability.clearRowIsVisible(
                    isEntitled: historyIsEntitled, hasSavedRecords: hasSomethingToClear
                ) {
                    clearHistoryRow
                }
            } header: {
                Text("Transcription")
            } footer: {
                // Explain Auto-detect behavior (#226) — since #239 polish runs
                // in this mode with the language-agnostic prompt — plus a
                // pointer to the per-model language details (#240).
                // The Whisper-specific line is hidden while Parakeet is active
                // (the caveat above already says the setting has no effect
                // there), but the per-model language pointer stays useful for
                // both engines.
                VStack(alignment: .leading, spacing: 4) {
                    if transcriptionLanguage == TranscriptionLanguageMode.autoStoredValue {
                        if describesWhisperAutoDetect {
                            Text("Auto-detect lets you dictate in any language Whisper supports. Polish adapts to the language you speak.")
                        }
                        Text("Language support varies by model. Tap ⓘ on a model card in Models for details.")
                    }
                    if !liveActivityEnabled {
                        Text("Dynamic Island and Lock Screen notification are disabled.")
                    }
                    // No exact timing promised: iOS can end a background app earlier, and
                    // Unlimited means exactly that, not "forever".
                    Text("The inactivity timeout is how long Dictus stays ready after your last dictation. A shorter one saves battery and ends the Dynamic Island sooner. A longer one starts your next keyboard dictation faster. Unlimited lasts until iOS ends it.")
                }
            }

            // Section 2: Keyboard. One row since the page split: its settings, grouped
            // by kind, live in `KeyboardSettingsView`.
            Section {
                pageRow("Keyboard", opens: .keyboard)
                    .accessibilityIdentifier("settings.keyboard")
            }

            // The Pro accent colour (#1186): on every build since its Experiments switch
            // was removed (Pierre, 2026-12-18).
            Section {
                pageRow("Appearance", opens: .appearance)
                    .accessibilityIdentifier("settings.appearance")
            }

            // The switches of features under test (#1203): Debug and TestFlight builds only,
            // never the App Store one (`ExperimentsMenu`, which hides it on any doubt). Its own
            // section, out of Keyboard: several of its switches are not the keyboard's. No row
            // either while the page would open empty.
            if ExperimentsMenu.isVisibleInThisApp && KeyboardExperimentsView.hasSwitches {
                Section {
                    pageRow("Experiments", opens: .experiments)
                        .accessibilityIdentifier("settings.experiments")
                } footer: {
                    Text("Features still being tested, off by default. TestFlight and Debug builds only.")
                }
            }

            #if DEBUG
            // Section: Developer (visible ONLY in Debug builds — not in Release/TestFlight/App Store).
            // WHY #if DEBUG: Code inside is compile-time excluded from production builds.
            // Impossible to accidentally ship a toggle that logs user text.
            Section {
                Toggle("Autocorrect debug logs", isOn: $autocorrectDebugLogging)
            } header: {
                Text("Developer")
            } footer: {
                if autocorrectDebugLogging {
                    Text("Warning: logs contain typed words and corrections. Debug builds only.")
                        .foregroundColor(.orange)
                } else {
                    Text("Logs autocorrect decisions for debugging. Off by default.")
                }
            }

            // The way back into a surface #460 hides from everyone, the maintainer
            // included. Its own section rather than a row beside the autocorrect log:
            // that one is about what gets written down, this one changes what the app
            // and the keyboard both believe about the user.
            Section {
                Toggle("Force Pro entitlement", isOn: proEntitlementForced)
            } footer: {
                if proEntitlementForced.wrappedValue {
                    Text("Smart Modes and every other Pro feature behave as if subscribed, and the Dictus Pro row above opens their settings. Nothing is for sale. Debug builds only.")
                        .foregroundColor(.orange)
                } else {
                    Text("Grants Pro without a purchase, so hidden Pro features can be tested on device. Off by default.")
                }
            }

            // The reverse trial's states, reachable on a device without waiting two
            // weeks or losing the Keychain record for good (#593).
            ProTrialDebugSection()

            // #1081: what the keyboard learned of where this user taps, out of the App Group
            // container, which devicectl cannot copy from the Mac.
            AdaptiveTouchExportSection()

            // #637 decision 3: one build, both behaviours, for the device verdict.
            // Deleted with the losing branch once the verdict is in.
            Section {
                Toggle("Keyboard opens voice notes by itself", isOn: Binding(
                    get: { !voiceNoteAutoOpenDisabled },
                    set: { voiceNoteAutoOpenDisabled = !$0 }
                ))
            } footer: {
                if voiceNoteAutoOpenDisabled {
                    Text("Tap only: a waiting voice note opens from a tap on the keyboard's menu button. Debug builds only.")
                        .foregroundColor(.orange)
                } else {
                    Text("The keyboard opens a new voice note transcript the first time it appears. A tap on the menu button works either way.")
                }
            }

            // #455: a refusal cannot be produced on demand. Verbatim strings, so the
            // build extracts nothing from this section into the catalog.
            Section {
                Toggle(isOn: $polishRefusalForced) {
                    Text(verbatim: "Force Apple Intelligence refusal")
                }
            } footer: {
                Text(verbatim: "The keyboard treats every Smart Mode and polish call as refused by Apple Intelligence. Debug builds only.")
            }

            // #922: the path of an iPhone without Apple Intelligence, on a phone that has
            // it. Verbatim strings, like the section above.
            Section {
                Toggle(isOn: $appleIntelligenceUnsupported) {
                    Text(verbatim: "Simulate no Apple Intelligence")
                }
                .accessibilityIdentifier("settings.debug.simulateNoAppleIntelligence")
            } footer: {
                Text(verbatim: "Smart Modes read as unsupported (deviceNotEligible), as on an iPhone 15. The paywall, the Pro hub and the keyboard follow at once; relaunch the app for Home and the trial. To replay the trial, use \"Forget the trial\" above, then relaunch. Debug builds only.")
            }
            #endif

            // Section 4: A propos
            Section("About") {
                LabeledContent("Version", value: appVersion)
                    .contentShape(Rectangle())
                    // Five quick taps reveals the polish debug ring. Replaces
                    // the previous 3-second long-press — taps are easier to
                    // perform on the device than holding still on a List row,
                    // and the secret-gesture posture stays the same.
                    .onTapGesture(count: 5) {
                        if let columnSelection {
                            columnSelection.wrappedValue = .polishDebug
                        } else {
                            showPolishDebug = true
                        }
                    }

                // Every change of the running version, the list App Store Connect gets;
                // the sheet after the update shows only its highlights (#974). Absent on a
                // version without notes.
                if releaseNotes != nil {
                    pageRow("What's new", opens: .whatsNew)
                        .accessibilityIdentifier("settings.whatsNew")
                }

                Button {
                    showFeedback = true
                } label: {
                    HStack {
                        Text("Send feedback")
                        Spacer()
                        listDisclosureIndicator
                    }
                }
                .accessibilityIdentifier("settings.sendFeedback")

                // WHY Button instead of Link:
                // Link doesn't respond to ButtonStyle and gets no press highlight
                // in a List with .scrollContentBackground(.hidden). Using Button
                // with UIApplication.shared.open gives native row press feedback.
                Button {
                    // Force unwrap is safe: compile-time constant URL that cannot be malformed.
                    // swiftlint:disable:next force_unwrapping
                    UIApplication.shared.open(URL(string: "https://github.com/getdictus/dictus-ios")!)
                } label: {
                    HStack {
                        Text("GitHub")
                        Spacer()
                        Image(systemName: "arrow.up.right")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }

                pageRow("Licenses", opens: .licenses)

                pageRow("Diagnostic", opens: .diagnostic)

                pageRow("Debug Logs", opens: .debugLogs)

                Button {
                    exportLogs()
                } label: {
                    HStack {
                        Text("Export logs")
                        Spacer()
                        if isExporting {
                            ProgressView()
                        } else {
                            Image(systemName: "square.and.arrow.up")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }
                .disabled(isExporting)
            }
        }
        .scrollContentBackground(.hidden)
        .readableContentWidth()
        .background(Color.dictusBackground.ignoresSafeArea())
        .navigationTitle("Settings")
        .onAppear(perform: refreshHasSomethingToClear)
        .onChange(of: history.count) { _, _ in refreshHasSomethingToClear() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { refreshHasSomethingToClear() }
        }
        // The pages the rows push in the single column, as values (`SettingsPage`).
        .navigationDestination(for: SettingsPage.self) { page in
            SettingsPageView(page: page)
        }
        .navigationDestination(isPresented: $showPolishDebug) {
            SettingsPageView(page: .polishDebug)
        }
        .paywallCover(isPresented: $showPaywall)
        .sheet(isPresented: $showFeedback) {
            FeedbackView()
        }
        .sheet(isPresented: Binding(
            get: { exportURL != nil },
            set: { isPresented in
                if !isPresented {
                    exportURL = nil
                }
            }
        )) {
            if let exportURL {
                ShareSheet(items: [exportURL])
            }
        }
    }

    // MARK: - Private

    /// Whether the user is entitled to the history right now.
    ///
    /// Reads `proStatus.isProActive` so the row reacts: `FeatureGate` goes to the
    /// App Group, which publishes nothing on its own.
    private var historyIsEntitled: Bool {
        _ = proStatus.isProActive
        return HistoryAvailability.isEntitled
    }

    private func refreshHasSomethingToClear() {
        hasSomethingToClear = ClearHistory.hasSomethingToDelete(history: history)
    }

    /// Empties the transcription history (#70, brief decision 3) and the polish
    /// journal (#906), the two places that keep what the user dictated.
    ///
    /// WHY this row exists at all: the history is a local plaintext record of
    /// everything the user has ever dictated. A store like that needs a visible
    /// switch that removes it, both for the user and for what Dictus declares at
    /// review time. Per-item delete stays where the issue put it, on the cards.
    ///
    /// WHY the count sits on the row and not in the confirmation sentence: a count
    /// inside a sentence has to agree with it in both languages, and "1
    /// transcriptions" is the bug that always ships. As a trailing detail it is a
    /// number next to a label, which is also how iOS writes it.
    private var clearHistoryRow: some View {
        Button(role: .destructive) {
            showClearHistoryConfirmation = true
        } label: {
            HStack {
                Text("Clear history")
                Spacer()
                // `format:` rather than an interpolated literal: the latter would put
                // a "%lld" key in the string catalogue for a number that has nothing
                // to translate, and this way the digits group per the user's locale.
                // No "0" next to a row that still deletes the polish journal (#906).
                if !history.isEmpty {
                    Text(history.count, format: .number)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .disabled(!hasSomethingToClear)
        .confirmationDialog(
            "Clear history?",
            isPresented: $showClearHistoryConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete all", role: .destructive) {
                // Shared voice notes leave their queue and the keyboard too (#1278, #639).
                clearHistoryFailure = VoiceNoteProcessor.shared.clearHistory()
                refreshHasSomethingToClear()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Every transcription saved on this device will be deleted. This cannot be undone.")
        }
        .historyDeletionAlert($clearHistoryFailure)
    }

    /// A row that opens `page`: pushed in the single column, shown beside the list in the
    /// iPad's two columns, where the row stays highlighted while its page is up (#1176).
    @ViewBuilder
    private func pageRow(_ title: LocalizedStringKey, opens page: SettingsPage) -> some View {
        if let columnSelection {
            Button {
                columnSelection.wrappedValue = page
            } label: {
                HStack {
                    Text(title)
                        .foregroundColor(.primary)
                    Spacer()
                    listDisclosureIndicator
                }
            }
            .listRowBackground(columnSelection.wrappedValue == page ? Color.dictusAccent.opacity(0.2) : nil)
            .accessibilityAddTraits(columnSelection.wrappedValue == page ? .isSelected : [])
        } else {
            NavigationLink(title, value: page)
        }
    }

    /// The chevron `NavigationLink` draws on a List row, for rows that open a
    /// cover instead and therefore have to draw it themselves.
    private var listDisclosureIndicator: some View {
        Image(systemName: "chevron.forward")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.tertiary)
            .accessibilityHidden(true)
    }

    /// Export logs via iOS share sheet.
    ///
    /// WHY write to a temp file instead of sharing raw text:
    /// UIActivityViewController with a file URL shows the file name ("dictus-logs.txt")
    /// in the share sheet and lets the user save, AirDrop, or attach it to email/GitHub.
    /// Raw text sharing doesn't give a meaningful filename.
    /// WHY async with isExporting flag:
    /// Log gathering reads from disk and can take a moment on large log files.
    /// The spinner gives visual feedback that something is happening. The share
    /// sheet presentation must happen on the main thread (UIKit requirement).
    private func exportLogs() {
        guard !isExporting else { return }
        isExporting = true
        Task {
            let start = CFAbsoluteTimeGetCurrent()
            // The typing measurement's daily totals ride along (#1250): they outlive the
            // rotating log, so one export at the end of the protocol carries all its days.
            let content = PersistentLog.exportContent() + TypingSessionDailyStore.exportSection()
            let duration = CFAbsoluteTimeGetCurrent() - start
            PersistentLog.log(.logExportCompleted(durationMs: Int(duration * 1000), sizeBytes: content.utf8.count))
            let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("dictus-logs.txt")
            try? content.write(to: tempURL, atomically: true, encoding: .utf8)

            await MainActor.run {
                isExporting = false
                exportURL = tempURL
            }
        }
    }

    /// Footer row under the polish toggle — surfaces the specific reason
    /// Apple Foundation Models is or isn't usable. When the state is `.available`
    /// no footer is shown (the toggle alone is enough).
    @ViewBuilder
    private var polishStateFooter: some View {
        #if DEBUG
        // #1058: the Debug "Simulate no Apple Intelligence" switch shows the
        // unsupported-device notice, which no simulator reports on its own.
        let state = appleIntelligenceUnsupported ? .deviceNotEligible : PolishAvailability.state
        #else
        let state = PolishAvailability.state
        #endif
        if state != .available {
            VStack(alignment: .leading, spacing: 6) {
                Text(polishStateMessage(for: state))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if PolishAvailability.canOpenSystemSettings(for: state) {
                    Button {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    } label: {
                        Text("Open \(DeviceNoun.current) Settings")
                            .font(.caption.bold())
                    }
                }
            }
            .padding(.vertical, 2)
        }
    }

    /// User-facing explanation per availability state. Strings live in this
    /// view so Localizable.xcstrings can auto-detect them.
    ///
    /// WHY `LocalizedStringKey` (#792): `Text` shows a `String` verbatim, so these
    /// sentences stayed English on a French iPhone. A key is looked up in the catalog,
    /// and the interpolated `reason` below becomes its `%@`.
    private func polishStateMessage(for state: PolishAvailabilityState) -> LocalizedStringKey {
        switch state {
        case .available:
            return ""
        case .appleIntelligenceNotEnabled:
            return "Apple Intelligence is required for polish. Enable it in \(DeviceNoun.current) Settings → Apple Intelligence & Siri. Apple requires Siri and your \(DeviceNoun.current) to use the same language — if Siri is in English and your \(DeviceNoun.current) is in French (or vice versa), Apple Intelligence stays off."
        case .modelNotReady:
            return "The Apple Intelligence model is downloading on your device. Try again in a few minutes."
        case .deviceNotEligible:
            // #1058: an iPad has its own chip list (support.apple.com/121115). Read from the
            // hardware identifier, since the iPhone-only app reports `.phone` on an iPad.
            if DeviceCapabilities.current().isIPad {
                return "Apple Intelligence isn't supported on this device. Polish requires an iPad with an M1 chip or later, or an iPad mini with an A17 Pro chip or later."
            }
            return "Apple Intelligence isn't supported on this device. Polish requires an iPhone 15 Pro / 15 Pro Max or newer."
        case .osTooOld:
            return "Polish requires iOS 26 or later."
        case .sdkMissing:
            return "Polish isn't available in this build of Dictus."
        case .other(let reason):
            return "Apple Intelligence is unavailable (\(reason))."
        }
    }

    /// Picker label per microphone choice (#1287). The device and Bluetooth names are not
    /// translated; the device's own name because Dictus also runs on an iPad.
    private func microphoneLabel(for option: AudioInputPreference) -> Text {
        switch option {
        case .automatic: return Text("Automatic")
        case .iPhone: return Text(verbatim: UIDevice.current.model)
        case .bluetooth: return Text(verbatim: "Bluetooth")
        }
    }

    private var microphoneCaption: LocalizedStringKey {
        switch microphone {
        case .automatic:
            return "Uses a wired headset, a USB microphone or CarPlay when connected, otherwise the built-in microphone."
        case .iPhone:
            return "Always uses the built-in microphone, even in CarPlay."
        case .bluetooth:
            return "Uses your AirPods, headset or Bluetooth car. Music drops in quality while you dictate, and each keyboard dictation opens Dictus for a moment."
        }
    }

    /// Picker label per inactivity timeout preset (#380). In the view, as a
    /// `LocalizedStringKey`, so the catalog looks each one up.
    private func warmEngineTimeoutLabel(for option: WarmEngineTimeoutOption) -> LocalizedStringKey {
        switch option {
        case .immediately: return "Immediately"
        case .oneMinute: return "1 min"
        case .fiveMinutes: return "5 min"
        case .tenMinutes: return "10 min"
        case .thirtyMinutes: return "30 min"
        case .oneHour: return "1 hour"
        case .unlimited: return "Unlimited"
        }
    }

    /// App version string from Info.plist — marketing version + build number.
    ///
    /// Format: "1.6.0 (10)" — lets testers report bugs against a specific build,
    /// since TestFlight ships multiple builds under the same marketing version.
    private var appVersion: String {
        let marketing = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"
        return "\(marketing) (\(build))"
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
