// DictusApp/Views/MainTabView.swift
// Root navigation container: the tabs (a sidebar on a wide iPad) and the recording overlay.
import SwiftUI
import StoreKit
import DictusCore

/// Root view presenting the tab navigation: Home, Models and Settings, plus History and
/// Dictus Pro in a wide iPad window.
///
/// WHY TabView instead of NavigationStack:
/// The app has 3 distinct sections (Home, Models, Settings) that the user should be able
/// to switch between freely. A TabView provides standard iOS navigation for this pattern.
/// Each tab wraps its content in its own NavigationStack so push navigation works
/// independently per tab.
///
/// WHY `.sidebarAdaptable` (#1346, iPad plan #783): one `TabView` for every window. iPadOS draws
/// it as a sidebar in landscape and as a tab bar at the top in portrait; a compact window and
/// every iPhone get the tab bar at the bottom. The tabs stay the same views when
/// the sidebar comes and goes, so a rotation never sends the user back to a tab's root.
///
/// WHY ZStack overlay for RecordingView:
/// When dictation is active, the recording UI must cover the entire screen INCLUDING
/// the tab bar. A ZStack overlay with ignoresSafeArea achieves this, while a sheet or
/// fullScreenCover would leave the tab bar visible underneath on some iOS versions.
struct MainTabView: View {
    @EnvironmentObject var coordinator: DictationCoordinator
    @EnvironmentObject var trialCoordinator: ProTrialCoordinator
    @EnvironmentObject var proStatus: ProStatusManager
    @StateObject private var modelManager = ModelManager()

    @State private var navigation = TabNavigation()
    @ObservedObject private var featureSwitches = ProFeatureSwitches.shared

    private var historyIsOpen: Bool {
        _ = featureSwitches.isOn(.history)
        _ = proStatus.isProActive
        return HistoryAvailability.entryPoint == .open
    }

    private func navigate(_ shortcut: TabNavigation.Shortcut) {
        // Leave onboarding, paywalls and unrelated sheets in charge of their own input.
        guard navigation.historySheet || !ReviewPromptTrigger.somethingIsPresented else { return }
        navigation.perform(shortcut, hasHistoryTab: isWide, history: HistoryAvailability.entryPoint)
    }

    /// In-memory flag: true after the first URL has been handled in this process.
    /// Resets naturally when iOS terminates the process (true cold start).
    /// WHY static on MainTabView (not DictusApp): onOpenURL fires inner-to-outer in SwiftUI,
    /// so MainTabView's handler fires BEFORE DictusApp's. We need the detection here.
    /// Not private: a hosted test sets it, since the first URL and the next ones raise the
    /// overlay by two different conditions.
    static var hasHandledURL = false

    /// Tracks whether the app was opened from the keyboard for cold start dictation.
    @State private var isColdStartMode: Bool

    /// Active model preparation shown without starting a recording. The overlay dismisses
    /// itself after its contextual ready state.
    ///
    /// Three of its four writers are URL-driven — the keyboard asking for `intent=prepare` —
    /// and the two of those that can fire while the process is already alive are gated on
    /// #458's rule below. `init`'s launch-intent seed is not: a process being launched has no
    /// dictation to interrupt. The fourth is `presentModelPreparation`, an in-app record tap
    /// that landed during a load (#484), which carries its own context and its own gate.
    ///
    /// WHY the model and the context travel together in one value: the overlay's copy is
    /// chosen from the context and names the model, so a context left behind by a previous
    /// presentation would put "Return to your app and tap the microphone again." in front of
    /// a user who never left Dictus. Storing them apart makes that a two-line mistake.
    @State private var preparation: PreparationPresentation?

    /// A preparation screen to show: which model, and why it is up.
    private struct PreparationPresentation: Equatable {
        let modelIdentifier: String
        let context: ModelPreparationContext
        /// Set when the load behind the screen fails, nil while it runs (#1409).
        var failure: ModelPreparationFailure?
    }

    /// The paywall, opened from the keyboard (#404).
    ///
    /// WHY here and not in `SettingsView`, which owns the other two entry points: a
    /// `dictus://open?intent=pro` URL is answered by whichever view is in the tree, and
    /// `SettingsView` only is when the Settings tab is selected. `paywallCover` is
    /// documented as *"one way to open the paywall, shared by every entry point"*, and
    /// a cover presented here covers the tab bar as well, so which tab the user lands
    /// on stops mattering.
    @State private var showsPaywall = false

    /// The release notes What's new shows in a sheet over the tabs (#974), nil when it is not
    /// on screen. Set once per version, by `presentWhatsNewIfDue`.
    @State private var whatsNewNotes: ReleaseNotes?

    /// Whether a URL opened this activation, which defers What's new to the next one
    /// (`WhatsNew.mayAppear`, #685). Seeded from the launch, set by `.onOpenURL`, cleared
    /// when the app goes to the background.
    @State private var activationOpenedByURL: Bool

    /// Why the app is in the foreground this activation, for the rating request (#448).
    /// Seeded from the launch, set by `.onOpenURL`, back to a voluntary visit when the app
    /// goes to the background.
    @State private var foregroundReason: ReviewPrompt.ForegroundReason

    /// Whether this process launched before onboarding was complete: the install's first
    /// launch, which never asks for a rating, even once onboarding ends (#448).
    private let launchedBeforeOnboarding: Bool

    /// The shared voice notes (#620): what the Live Activity link or the cold path
    /// asked to show.
    @ObservedObject private var voiceNotes = VoiceNoteProcessor.shared

    @Environment(\.scenePhase) private var scenePhase

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    /// Whether the window takes the iPad layout: a History tab, and Settings in columns.
    /// Never on an iPhone or in a compact iPad window (`AdaptiveLayout.isWide`).
    private var isWide: Bool { AdaptiveLayout.isWide(horizontalSizeClass) }

    /// The History tab: wherever Home offers the history open (`HistoryEntryPoint.open`), and
    /// for as long as History is on screen, so a subscription that lapses there does not take
    /// the tab from under the user. Locked, Home's hint opens the paywall as on an iPhone;
    /// hidden, nothing in the app names History (#236).
    private var showsHistoryTab: Bool {
        isWide && (historyIsOpen || navigation.tab == TabNavigation.historyTab)
    }

    /// Whether the sidebar has a Dictus Pro page (#1351): the hub, for a user who has Pro.
    /// Without Pro the same name sits at the foot of the sidebar and opens the paywall. Not on
    /// iPadOS 17, which has no sidebar.
    private var offersProPage: Bool {
        guard #available(iOS 18, *) else { return false }
        return isWide && ProEntry.isVisible && proStatus.isProActive
    }

    /// The page's tab, kept for as long as it is on screen. A window that narrows on it, or a
    /// trial that ends there, would otherwise take away a feature's screen being used, or the
    /// offers sheet with a purchase under way.
    private var showsProTab: Bool {
        offersProPage || navigation.tab == TabNavigation.proTab
    }

    /// Seeds the presentation state from the URL this process was launched with (issue #264).
    ///
    /// WHY in init rather than in `.onOpenURL`:
    /// SwiftUI evaluates `body` before any URL handler runs, so a cold start decided in
    /// `.onOpenURL` always rendered one frame of the home screen first. `ColdStartLaunch`
    /// reads the launch URL at scene connection, which happens before this view is built,
    /// so the very first frame is already the right one. Every other launch leaves the
    /// intent nil and lands on the tab navigation with nothing added to the path.
    init() {
        let launchIntent = ColdStartLaunch.intent
        // #827: a launch from the keyboard before onboarding is done raises neither
        // screen; onboarding is what the user must see.
        let onboarded = KeyboardOnboardingGate.isOnboardingCompleted()
        // Nor does a launch whose mic request is over (#1393): `DictusApp` refuses that URL, and
        // « Dictée en cours » would be said of a dictation that never starts.
        let startsDictation = launchIntent == .record && KeyboardDictationRequest.mayTakeUp(in: AppGroup.defaults)
        _isColdStartMode = State(initialValue: onboarded && startsDictation)
        _preparation = State(
            initialValue: onboarded && launchIntent == .prepare
                ? PreparationPresentation(
                    modelIdentifier: Self.persistedActiveModelIdentifier,
                    context: .keyboardColdStart
                )
                : nil
        )
        // What's new is decided here too, for the same first frame: an existing user's
        // first launch of an update from the icon opens on it, not on one frame of Home. Two
        // launches leave it to the activation instead (`presentWhatsNewIfDue`), which runs
        // after the URL handlers:
        // - a launch through any URL (a dictation from the keyboard, the voice note link,
        //   the Pro entry), whose URL is handled after this frame;
        // - a launch in the background (iOS prewarming the process, measured on the
        //   simulator): its URL, if any, is not in the scene's connection options but comes
        //   later through `.onOpenURL`, so this frame cannot know it. Nothing is on screen
        //   in the background, so waiting costs no frame of Home.
        let openedByURL = ColdStartLaunch.carriedURL
        let launchedInForeground = UIApplication.shared.applicationState != .background
        _activationOpenedByURL = State(initialValue: openedByURL)
        _foregroundReason = State(
            initialValue: launchIntent != nil ? .keyboardDictation : openedByURL ? .otherLink : .voluntaryVisit
        )
        launchedBeforeOnboarding = !onboarded
        _whatsNewNotes = State(
            initialValue: launchedInForeground
                && WhatsNew.mayAppear(displayIsFree: true, activationOpenedByURL: openedByURL)
                ? Self.dueWhatsNewNotes()
                : nil
        )
    }

    /// The running version's notes if What's new is due, nil otherwise (#974). A version
    /// without notes was already recorded at launch (`WhatsNew.recordLaunch`), so it is never
    /// due here; the nil check only makes sure no path can put an empty What's new on screen.
    private static func dueWhatsNewNotes() -> ReleaseNotes? {
        guard WhatsNew.isDue() else { return nil }
        return ReleaseNotes.current()
    }

    /// Raises the preparation screen, and starts the load behind it if none is running. The
    /// keyboard's two entries and the in-app record tap all come through here (#1409).
    ///
    /// A preparation screen with nothing preparing behind it is a dead end (#542). #484's case
    /// always had a load in flight, but the cold-cache refusal can land with `modelLoadState`
    /// at `.idle`, which in a live process means the last load failed or was abandoned.
    /// Kicking the load is what makes the refusal productive.
    ///
    /// ONLY in that exact state. `.loading` is #484 untouched. `.ready` needs no load: a model
    /// is recorded as warm as soon as its engine is loaded (#1421).
    /// `preloadActiveModel` also clears the memory of an abandoned load, which is correct here:
    /// the user is asking for this load. It writes `.loading` before it returns, so the
    /// keyboard's second entry, in the same turn, starts nothing.
    private func presentPreparation(context: ModelPreparationContext) {
        if coordinator.modelLoadState == .idle {
            coordinator.preloadActiveModel()
        }
        preparation = PreparationPresentation(modelIdentifier: activeModelIdentifier, context: context)
    }

    /// Tells the preparation screen how the load behind it ended (#1409).
    ///
    /// WHY HERE and not in the screen: with the model's files missing, the load can fail before
    /// SwiftUI has mounted the screen, which would then wait for work that is already over.
    /// This view is always mounted. A later load clears the failure, and the screen follows it.
    private func recordPreparationOutcome(_ note: Notification) {
        guard let shown = preparation,
              let raw = note.userInfo?["state"] as? String, let state = ModelLoadState(rawValue: raw),
              let reason = note.userInfo?["reason"] as? String else { return }
        // A model whose files are still arriving cannot load yet, and that is not a failure:
        // the screen keeps showing the download, which loads the model when it ends (#558).
        let modelState = modelManager.modelStates[shown.modelIdentifier]
        guard modelState != .downloading, modelState != .prewarming else { return }
        preparation?.failure = ModelPreparationOutcome.loadFailed(state: state, reason: reason)
            ? ModelPreparationFailure(message: note.userInfo?["message"] as? String)
            : nil
    }

    /// The active model as persisted in the App Group, with the shipped default.
    /// Static so `init` can read it before `modelManager` exists — `ModelManager.init`
    /// loads `activeModel` from the same key, so both paths agree.
    private static var persistedActiveModelIdentifier: String {
        AppGroup.defaults.string(forKey: SharedKeys.activeModel) ?? "openai_whisper-small"
    }

    private var activeModelIdentifier: String {
        modelManager.activeModel ?? Self.persistedActiveModelIdentifier
    }

    /// Whether the app may raise one of the reverse trial's own screens (#593).
    ///
    /// Only over the ordinary tab navigation, and only when nothing else owns the
    /// display: a cold-start dictation, a model preparation screen, a recording or a
    /// paywall the user opened. The trial is announced openly, but never by
    /// interrupting a dictation.
    ///
    /// Not while What's new is up either (#685): the existing-user announcement comes
    /// after it, when the tabs come back.
    private var mayRaiseTrialScreens: Bool {
        mayRaiseWhatsNew && whatsNewNotes == nil
    }

    /// Whether nothing owns the display, so What's new may replace the tabs (#685): the
    /// trial screens' own conditions. `presentWhatsNewIfDue` adds what sits on top of the
    /// tabs and would be torn down with them.
    private var mayRaiseWhatsNew: Bool {
        !isColdStartMode && preparation == nil && coordinator.status == .idle && !showsPaywall
    }

    /// Shows What's new if it is due and nothing owns the display (#685). Returns whether
    /// it is on screen, in which case the trial screens wait for it.
    ///
    /// WHY ALSO ON ACTIVATION: an existing user's first launch of an update is often a dictation
    /// started from the keyboard, which What's new must not interrupt. It then waits for the
    /// next time the app comes to the front on its own.
    @discardableResult
    private func presentWhatsNewIfDue() -> Bool {
        if whatsNewNotes != nil { return true }
        let displayIsFree = mayRaiseWhatsNew
            && trialCoordinator.announcement == nil
            && !trialCoordinator.showsEndOfTrialPaywall
            && voiceNotes.presentation == nil
        guard WhatsNew.mayAppear(displayIsFree: displayIsFree, activationOpenedByURL: activationOpenedByURL),
              let notes = Self.dueWhatsNewNotes() else { return false }
        whatsNewNotes = notes
        return true
    }

    /// Continue: the sheet goes down, and its dismissal raises what waited behind it.
    private func finishWhatsNew() {
        whatsNewNotes = nil
    }

    /// What's new's sheet is down (Continue, or dragged away): the trial announcement in its
    /// existing-user form (#593, #685) may come up now, as it waited for it.
    private func whatsNewDismissed() {
        trialCoordinator.evaluate(canPresent: mayRaiseTrialScreens)
    }

    /// Whether What's new's sheet is up, written back when the user drags it down.
    private var showsWhatsNew: Binding<Bool> {
        Binding(
            get: { whatsNewNotes != nil },
            set: { if !$0 { whatsNewNotes = nil } }
        )
    }

    /// Whether Home is what the user sees, alone: the Home tab, the app active, and nothing
    /// over it (no dictation, preparation, paywall, What's new, trial screen or voice note).
    /// The only moment the rating request may come (#448).
    private var homeIsAloneOnScreen: Bool {
        navigation.tab == 0
            && scenePhase == .active
            && mayRaiseTrialScreens
            && trialCoordinator.announcement == nil
            && !trialCoordinator.showsEndOfTrialPaywall
            && voiceNotes.presentation == nil
    }

    /// The voice note sheet's presentation: the processor's request, held back while the preparation screen or the cold-start overlay replaces the tabs, so
    /// the sheet is never shown over either. Behind the preparation screen the request waits,
    /// and the note opens when the screen closes (#1295). The cold-start overlay ends only
    /// when the app goes to the background; the processor holds a request never shown across
    /// that, and the note opens on the next return (`VoiceNoteProcessor.appWentToBackground`,
    /// #1298).
    private var voiceNotePresentation: Binding<VoiceNoteStackRequest?> {
        Binding(
            get: { preparation == nil && !isColdStartMode ? voiceNotes.presentation : nil },
            set: { voiceNotes.presentation = $0 }
        )
    }

    /// The tabs. The screens keep the accent's text tone; only the tab bar takes
    /// `dictusTabSelected` (#1248).
    private var tabs: some View {
        TabView(selection: $navigation.tab) {
            // Tab 0: Home dashboard
            NavigationStack {
                HomeView(modelManager: modelManager, showHistory: $navigation.historySheet)
            }
            // Home's hint and swipe open the History tab where there is one, not the sheet.
            .environment(\.openHistoryColumn, isWide ? OpenHistoryColumnAction {
                navigation.tab = TabNavigation.historyTab
            } : nil)
            .tint(.dictusAccent)
            .tabItem {
                Label("Home", systemImage: "house.fill")
            }
            .tag(0)

            if showsHistoryTab {
                HistoryColumnsView()
                    .tint(.dictusAccent)
                    .tabItem {
                        Label("History", systemImage: ProFeature.history.icon)
                    }
                    .tag(TabNavigation.historyTab)
            }

            // Tab 1: Model management
            NavigationStack {
                ModelManagerView(modelManager: modelManager)
            }
            .tint(.dictusAccent)
            .tabItem {
                Label("Models", systemImage: "cpu")
            }
            .tag(1)

            // Tab 2: Settings
            Group {
                if isWide {
                    SettingsColumnsView(path: $navigation.settingsPath)
                } else {
                    NavigationStack(path: $navigation.settingsPath) {
                        SettingsView(path: $navigation.settingsPath)
                    }
                }
            }
            .tint(.dictusAccent)
            .tabItem {
                Label("Settings", systemImage: "gearshape.fill")
            }
            .tag(2)

            // Last, so in the top bar of a small iPad it is the first one past the end.
            if showsProTab {
                NavigationStack {
                    PaywallView(isPage: true)
                }
                .tint(.dictusAccent)
                .tabItem {
                    Label("Dictus Pro", systemImage: "crown.fill")
                }
                .tag(TabNavigation.proTab)
            }
        }
        .modifier(AdaptiveSidebar(showsPaywallRow: ProEntry.isVisible && !showsProTab, showsPaywall: $showsPaywall))
        // The selected tab: the Pro colour, or the label colour with one line
        // (`Color.dictusTabSelectedFollowsAccent`, #1248).
        .tint(.dictusTabSelected)
    }

    var body: some View {
        ZStack {
            if let preparation {
                ModelLoadingOverlay(
                    modelManager: modelManager,
                    modelIdentifier: preparation.modelIdentifier,
                    context: preparation.context,
                    failure: preparation.failure,
                    isPresented: Binding(
                        get: { self.preparation != nil },
                        set: { if !$0 { self.preparation = nil } }
                    )
                )
            } else if isColdStartMode {
                // Full-screen branded overlay with animated swipe gesture and bilingual text.
                // WHY SwipeBackOverlayView instead of inline code:
                // The overlay has its own animation state and bilingual logic -- keeping it
                // in a separate file follows "one file = one responsibility".
                SwipeBackOverlayView(isPreparingMicrophone: coordinator.isRecoveringAudioSession)
                    // Only this overlay ends by backgrounding. Record the request while it
                    // is here, before either scene-phase handler can remove the overlay.
                    .onReceive(voiceNotes.$presentation) { request in
                        if let request { voiceNotes.swipeBackOverlayBlocked(request) }
                    }
            } else {
                // Main navigation (normal launch path). Every presentation below hangs off it.
                tabs
                .tint(.dictusAccent)
                .environment(\.historySearchRequested, $navigation.searchRequested)
                .focusedSceneValue(\.navigateDictus, coordinator.status == .idle ? navigate : nil)
                .focusedSceneValue(\.historyIsOpen, historyIsOpen)
                // Dismissing a sheet is the app becoming idle again: a voice note that
                // waited behind it may come up now (`VoiceNoteStackPresentationPolicy`).
                .onChange(of: showsPaywall) { _, shown in
                    if !shown { voiceNotes.evaluatePresentation() }
                }
                // The reverse trial's two self-raised screens (#593). On the TabView and
                // not on the ZStack below, which already carries the user's paywall
                // cover: two full-screen covers on one view is a presentation SwiftUI
                // does not promise to honour. Here they also only exist while the
                // ordinary navigation is on screen, which is the only time they may.
                .sheet(
                    item: $trialCoordinator.announcement,
                    onDismiss: { trialCoordinator.announcementDismissed() },
                    content: { announcement in ProTrialAnnouncementView(announcement: announcement) }
                )
                .paywallCover(
                    isPresented: $trialCoordinator.showsEndOfTrialPaywall,
                    trialEnd: trialCoordinator.endOfTrialPaywall
                )
                // What's new after an update (#974), over the tabs at half height. On a
                // background view because the TabView already carries the trial's sheet and
                // the Home stack the voice note's: one sheet per view is what SwiftUI
                // honours. Only here, with the tabs: a dictation from the keyboard, the
                // cold-start overlay or a preparation screen still takes the screen first.
                .background {
                    Color.clear.sheet(isPresented: showsWhatsNew, onDismiss: whatsNewDismissed) {
                        if let whatsNewNotes {
                            WhatsNewView(notes: whatsNewNotes, onFinish: finishWhatsNew)
                        }
                    }
                }
                .onAppear {
                    trialCoordinator.evaluate(canPresent: mayRaiseTrialScreens)
                }
                // The App Store rating request (#448): only here, with the tabs, so never
                // over the cold-start overlay of a keyboard dictation.
                .modifier(ReviewPromptTrigger(
                    homeIsAloneOnScreen: homeIsAloneOnScreen,
                    foregroundReason: foregroundReason,
                    dictationInProgress: coordinator.status != .idle,
                    isFirstLaunch: launchedBeforeOnboarding
                ))
                // The trial screens wait for StoreKit's first scan; this is the
                // evaluation that runs when it lands.
                .onChange(of: proStatus.hasResolvedEntitlements) { _, resolved in
                    if resolved { trialCoordinator.evaluate(canPresent: mayRaiseTrialScreens) }
                }
            }

            // Full-screen recording overlay covers everything including tab bar.
            // WHY not shown in cold start mode: During cold start, the recording runs
            // in the background while the user sees the SwipeBackOverlayView. Showing
            // RecordingView would cover the swipe-back instructions.
            if coordinator.status != .idle && !isColdStartMode {
                RecordingView(mode: .standalone)
            }
        }
        // Detect cold start directly from URL params. MainTabView's onOpenURL fires
        // BEFORE DictusApp's (SwiftUI propagates inner-to-outer), so we can't rely
        // on DictusApp having set the AppGroup flag yet.
        //
        // A URL-launched cold start has already been answered in init, but this handler
        // still runs for it: it is what marks the URL handled, and re-asserting the same
        // state is a no-op. It remains the only path for every URL that arrives while the
        // process is already alive.
        .paywallCover(isPresented: $showsPaywall)
        // The voice note sheet (#620). On a background of the ZStack, which never leaves the tree: hung on the Home stack, it presented in the same
        // update that rebuilt the tabs after the preparation screen, before the tab bar was
        // in the window, and UIKit refused it for good (#1295; 11 of 45 runs of
        // `VoiceNoteLinkBehindOverlayTests` on a simulator). A background view because the
        // ZStack already carries the paywall's cover: one presentation per view is what
        // SwiftUI honours.
        .background {
            Color.clear.sheet(item: voiceNotePresentation) { request in
                VoiceNoteStackView(request: request)
                    // A new request is a new screen, never the previous one kept.
                    .id(request.id)
            }
        }
        // Only a wide window has the History tab (#1346). One that narrows on it (Split View,
        // Stage Manager) lands on Home, where History is the sheet again, and one that widens
        // over the sheet shows the tab. On the ZStack, which
        // never leaves the tree, so a narrowing that happens behind the preparation screen or
        // the cold-start overlay is caught too.
        .onChange(of: isWide) { _, wide in
            navigation.windowWidthChanged(isWide: wide, history: HistoryAvailability.entryPoint)
        }
        // The Pro accent colour (#1186) is drawn only while Pro is active: a trial that ends
        // or a purchase that lands repaints the app without a relaunch. On the ZStack for the
        // same reason: the launch's entitlement scan lands about a second in, often behind
        // the preparation screen or the cold-start overlay (#1290). The ping repaints a
        // keyboard left on screen in another app (`AccentRefresh`), as a colour change does.
        // `preview(nil)` rather than `reload()`: a purchase that lands while a free user
        // tries a colour in Appearance drops that preview, so the app draws the stored colour
        // the keyboard is pinged to draw. With no preview it is a plain reload.
        .onChange(of: proStatus.isProActive) { _, _ in
            AccentTheme.shared.preview(nil)
            DarwinNotificationCenter.post(DarwinNotificationName.accentChanged)
        }
        // A Live Activity tap brings Home forward: the note opens over Home, and closing it
        // leaves the user there.
        // On the ZStack, which never leaves the tree: a link opened behind the preparation
        // screen selects Home there, and the note opens when the tabs come back (#1295).
        .onChange(of: voiceNotes.presentation) { _, presentation in
            if presentation != nil { navigation.tab = 0 }
        }
        // The preparation screen and the cold-start overlay replace the tab bar without
        // being sheets; the voice note stack waits for them to go.
        // What's new's sheet would sit on the same tabs (#974).
        .onAppear { voiceNotes.mainScreenBlocked = preparation != nil || isColdStartMode || whatsNewNotes != nil }
        .onChange(of: preparation != nil || isColdStartMode || whatsNewNotes != nil) { _, blocked in
            voiceNotes.mainScreenBlocked = blocked
        }
        .onOpenURL { url in
            // Whatever this URL asks for, What's new does not take its place (#685). If it
            // was drawn before the URL was known, it has not been recorded yet (it is, once
            // the app is active), so it steps aside and stays due for the next activation.
            // If it was already on screen and recorded, it steps aside all the same: the
            // screen the URL asks for cannot come up over its sheet.
            activationOpenedByURL = true
            foregroundReason = KeyboardDictationURL.intent(from: url) != nil ? .keyboardDictation : .otherLink
            if whatsNewNotes != nil {
                whatsNewNotes = nil
            }

            // The keyboard's Pro entries (#241's panel pill, #404's fan row). Until
            // 2026-08-29 nothing routed on `dictus://open` at all, so both of them
            // brought the app forward on whatever screen it happened to be showing and
            // left the user to find the paywall — which empties a Pro row of its
            // purpose.
            //
            // Gated on `paywallVisible` on this side too (#236). The keyboard already
            // refuses to draw either entry while the flag is down, but the scheme is
            // public and the app must not be the half of the pair that trusts it.
            if KeyboardOpenURL.intent(from: url) == .pro {
                guard PremiumFlags.paywallVisible else { return }
                // #827: never a paywall over onboarding, whatever keyboard sent this.
                guard KeyboardOnboardingGate.isOnboardingCompleted() else { return }
                // Logged because the two halves of this live in different processes:
                // the keyboard records that it opened the URL, and this is the line
                // that says the app received it and answered.
                PersistentLog.log(.diagnosticProbe(
                    component: "paywall", instanceID: "0", action: "keyboardProIntent",
                    details: "source=keyboard"
                ))
                showsPaywall = true
                return
            }

            // The keyboard's "Dictation interrupted" banner (#860). The text comes from the
            // App Group, not from `lastResult`: that one lives in memory, and an app
            // relaunched since the dictation would land on an empty home screen.
            if KeyboardOpenURL.intent(from: url) == .transcription {
                let recovered = RecoveredTranscriptionChannel.take()
                if let recovered { coordinator.lastResult = recovered }
                PersistentLog.log(.diagnosticProbe(
                    component: "recoveredTranscription", instanceID: "0", action: "opened",
                    details: "source=keyboard chars=\(recovered?.count ?? 0)"
                ))
                navigation.tab = 0
                return
            }

            guard let intent = KeyboardDictationURL.intent(from: url) else { return }

            // #827: before onboarding is done a dictation URL raises nothing here — no
            // cold-start overlay, no preparation screen. Onboarding stays on screen.
            guard KeyboardOnboardingGate.isOnboardingCompleted() else {
                Self.hasHandledURL = true
                return
            }

            if intent == .prepare {
                // #458's rule applies here too. This overlay sits BELOW `RecordingView`
                // in the ZStack above, so it could never be what replaced the recording
                // screen — but raising it during a dictation would still leave the app
                // showing a preparation screen the moment the dictation ended.
                //
                // A prepare URL arrives because the keyboard refused a mic tap while a
                // load was in flight, so the app's own status is normally `.idle` here;
                // this guard is about the case where it is not.
                guard !ModelPreparationGate.dictationOwnsTheDisplay(coordinator.status) else {
                    return
                }
                presentPreparation(context: .keyboardColdStart)
                return
            }

            // The same request as in init (#1393). `DictusApp` refuses it too, and takes down an
            // overlay already up unless it belongs to a dictation under way. Nor does a retry let
            // a dictation start: the overlay would outlive it, with nothing behind it (#933).
            guard KeyboardDictationRequest.mayTakeUp(in: AppGroup.defaults), !coordinator.isRetryUnderWay else {
                Self.hasHandledURL = true
                return
            }

            if !Self.hasHandledURL {
                // True cold start: process was just launched by keyboard URL.
                isColdStartMode = true
            } else if !coordinator.isEngineRunning {
                // Engine-dead restart: app is in memory but audio engine was stopped
                // (e.g., Power button in Dynamic Island). User needs the swipe-back
                // overlay to know how to return to their keyboard.
                isColdStartMode = true
            }
            Self.hasHandledURL = true
        }
        .onReceive(NotificationCenter.default.publisher(for: .dictusKeyboardPreparationRequested)) { _ in
            // Gated for the same reason as the `.prepare` branch above, and gated with
            // it rather than instead of it: `DictusApp.handleIncomingURL` posts this
            // notification for the very same `dictate?…prepare` URL that handler sees,
            // so the two are one event and must not disagree about whether to answer it.
            guard !ModelPreparationGate.dictationOwnsTheDisplay(coordinator.status) else {
                return
            }
            presentPreparation(context: .keyboardColdStart)
        }
        .onReceive(NotificationCenter.default.publisher(for: .dictusColdStartRefused)) { _ in
            isColdStartMode = false
        }
        .onReceive(NotificationCenter.default.publisher(for: .dictusModelLoadStateChanged)) { note in
            recordPreparationOutcome(note)
        }
        // The fourth writer (#484): a record button inside the app, tapped while a model load
        // was in flight. The decision to present rather than to call `startDictation` was
        // already made at the button — `RecordTapRouting` in DictusCore, where it is tested —
        // so this handler only presents. It is installed on the ZStack rather than on the
        // TabView so `RecordingView`, a sibling and the second of the two buttons, sees it too.
        .environment(\.presentModelPreparation, PresentModelPreparationAction {
            presentPreparation(context: .appRecordTap)
        })
        // Outside the paywall's own presentation, which reads it too.
        .environment(\.openProPage, offersProPage ? OpenProPageAction {
            navigation.tab = TabNavigation.proTab
        } : nil)
        .onChange(of: scenePhase) { _, newPhase in
            // Every return to the foreground can be "the next launch" #593 speaks of:
            // the trial may have ended while the app sat suspended.
            if newPhase == .active {
                // What's new first (#685): the existing-user announcement follows it.
                if !presentWhatsNewIfDue() {
                    trialCoordinator.evaluate(canPresent: mayRaiseTrialScreens)
                }
            }
            if newPhase == .background {
                isColdStartMode = false
                activationOpenedByURL = false
                foregroundReason = .voluntaryVisit
                // The launch intent describes the frame this process launched into.
                // Forgetting it here keeps a view rebuilt later in the same process
                // from replaying the cold-start overlay (issue #264).
                ColdStartLaunch.clear()
            }
        }
    }
}

/// The tab bar that becomes a sidebar in a wide window. Without Pro, its bottom row opens the
/// paywall (#1346); with Pro, Dictus Pro is a tab (#1351).
///
/// iOS 17 has no such style: an iPad still on it keeps the plain tab bar, with the same tabs.
///
/// WHY Settings is not `.tabPlacement(.pinned)`, although iOS 26 gives the top bar about half
/// of the window, so on an iPad mini in portrait it is behind the bar's chevron: with a pinned
/// tab, a tap on any tab while History's search field is active opens the pinned one instead
/// (iOS 26.5 simulator, reproduced in a bare app).
private struct AdaptiveSidebar: ViewModifier {
    let showsPaywallRow: Bool

    /// `MainTabView`'s paywall, the one the keyboard's Pro entry opens too.
    @Binding var showsPaywall: Bool

    func body(content: Content) -> some View {
        if #available(iOS 18, *) {
            content
                .tabViewStyle(.sidebarAdaptable)
                .tabViewSidebarBottomBar {
                    if showsPaywallRow {
                        Button {
                            showsPaywall = true
                        } label: {
                            Label("Dictus Pro", systemImage: "crown.fill")
                                .foregroundStyle(Color.primary)
                                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                                // The crown lines up with the icons of the tabs above.
                                .padding(.horizontal, 28)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .padding(.bottom, 8)
                        .accessibilityIdentifier("sidebar.dictusPro")
                    }
                }
        } else {
            content
        }
    }
}

/// Asks the system for an App Store rating once Home has been alone on screen for a moment,
/// when `ReviewPrompt.shouldRequest` allows it (#448).
///
/// WHY A TASK KEYED ON THE MOMENT: `.task(id:)` starts when the moment begins and is
/// cancelled the instant any part of it changes: the user leaves Home, a sheet comes up, a
/// dictation starts, a URL arrives (a URL handled just after activation turns the reason
/// to `.keyboardDictation` inside the delay). So the request only goes out if the whole
/// moment held for `delay`.
///
/// WHY A DELAY: the sheet would otherwise cover Home the instant it opens, before the user
/// has seen what they came for.
///
/// WHY ALSO ASK UIKIT (CodeRabbit on PR #1229): Home presents its own sheets (stats, its
/// paywall) from state `MainTabView` cannot see. So the window is checked every
/// `presentationPoll`, and the delay runs from the first check that finds nothing presented
/// over it: a sheet still up holds the request back, and one opened and closed within the
/// delay still earns a full delay counted from the check that saw it gone. A presentation
/// opened and closed between two checks can be missed.
///
/// Never in DictusKeyboard: the request needs a window scene, which the extension lacks.
private struct ReviewPromptTrigger: ViewModifier {
    let homeIsAloneOnScreen: Bool
    let foregroundReason: ReviewPrompt.ForegroundReason
    let dictationInProgress: Bool
    let isFirstLaunch: Bool

    @Environment(\.requestReview) private var requestReview

    /// How long Home must stay alone on screen before the request.
    private static let delay: Duration = .seconds(2)

    /// How often the window is checked for a presentation during the delay.
    private static let presentationPoll: Duration = .milliseconds(500)

    /// Whether a sheet or cover is presented over the app's key window, whoever presented it.
    @MainActor
    static var somethingIsPresented: Bool {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first(where: \.isKeyWindow)?
            .rootViewController?
            .presentedViewController != nil
    }

    private struct Moment: Equatable {
        let homeIsAloneOnScreen: Bool
        let foregroundReason: ReviewPrompt.ForegroundReason
        let dictationInProgress: Bool
    }

    func body(content: Content) -> some View {
        content.task(id: Moment(
            homeIsAloneOnScreen: homeIsAloneOnScreen,
            foregroundReason: foregroundReason,
            dictationInProgress: dictationInProgress
        )) {
            // No StoreKit call under the unit-test host: see `DictusApp.isUnitTestHost`.
            guard homeIsAloneOnScreen, !DictusApp.isUnitTestHost else { return }
            let clock = ContinuousClock()
            // When the window was last seen clear with nothing in between, nil while presented.
            var clearSince: ContinuousClock.Instant? = clock.now
            while true {
                do { try await Task.sleep(for: Self.presentationPoll) } catch { return }
                if Self.somethingIsPresented {
                    clearSince = nil
                    continue
                }
                let since = clearSince ?? clock.now
                clearSince = since
                if since.duration(to: clock.now) >= Self.delay { break }
            }
            let version = WhatsNew.runningVersion
            guard ReviewPrompt.shouldRequest(
                usage: Self.usage(),
                moment: .init(
                    foregroundReason: foregroundReason,
                    dictationInProgress: dictationInProgress,
                    isFirstLaunch: isFirstLaunch,
                    onboardingCompleted: KeyboardOnboardingGate.isOnboardingCompleted()
                ),
                lastRequestedVersion: ReviewPrompt.lastRequestedVersion(),
                currentVersion: version
            ) else { return }
            ReviewPrompt.recordRequested(version: version)
            requestReview()
            PersistentLog.log(.reviewPromptRequested(version: version))
        }
    }

    /// The user's real usage from `DictationTally`.
    ///
    /// Debug builds only: `-DictusDebugReviewPromptUsage YES` on the launch line reads the
    /// usage as just over the thresholds, so a simulator can show the sheet without a fake
    /// tally written over the user's real one. Nothing of it is in TestFlight or App Store
    /// builds. `xcrun simctl launch <udid> com.pivi.dictus -DictusDebugReviewPromptUsage YES`
    private static func usage() -> ReviewPrompt.Usage {
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "DictusDebugReviewPromptUsage") {
            return ReviewPrompt.Usage(
                daysWithDictation: ReviewPrompt.minimumDaysWithDictation,
                words: ReviewPrompt.minimumWords
            )
        }
        #endif
        return ReviewPrompt.usage()
    }
}

#Preview {
    MainTabView()
        .environmentObject(DictationCoordinator.shared)
        .environmentObject(TranscriptionHistoryStore.shared)
        .environmentObject(ProStatusManager())
        .environmentObject(ProTrialCoordinator(proStatus: ProStatusManager()))
}
