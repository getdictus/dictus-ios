// DictusApp/Views/HomeView.swift
// Home dashboard showing model status, last transcription, and the new-dictation mic.
import SwiftUI
import DictusCore

/// Home tab dashboard — the first screen users see after onboarding.
///
/// WHY a dedicated HomeView instead of reusing ContentView:
/// ContentView combined navigation, diagnostics, and model prompts in one view.
/// HomeView is focused: it's a dashboard showing current status and quick actions.
/// Diagnostics move to Settings (Plan 04-02), model management is its own tab.
struct HomeView: View {
    @EnvironmentObject var coordinator: DictationCoordinator
    @EnvironmentObject var proStatus: ProStatusManager
    @EnvironmentObject var history: TranscriptionHistoryStore
    @ObservedObject var modelManager: ModelManager

    /// Raises the model preparation screen when a tap arrives during a load (#484).
    @Environment(\.presentModelPreparation) private var presentModelPreparation

    @State private var showCopiedFeedback = false

    /// Bumped when the « Try <model> » card is closed, so the screen redraws: the
    /// dismissal lives in the App Group, which SwiftUI does not observe.
    @State private var tryCardDismissals = 0

    /// The model the card's « Utiliser » is preparing, while its preparation screen is up
    /// (#1057). Nil otherwise.
    @State private var preparingOfferedModel: String?

    /// The line « <model> est prêt : Dictus l'utilise maintenant pour dicter. », after the
    /// card's « Utiliser » switched at once to a model that was already ready (#1057).
    @State private var switchedToModelName: String?

    /// Drives the history sheet (#70).
    @Binding var showHistory: Bool

    /// Set in a wide iPad window, where History is a tab instead of this screen's sheet
    /// (#1346). Nil everywhere else.
    @Environment(\.openHistoryColumn) private var openHistoryColumn

    /// Drives the Dictus Pro hub: from the Pro banner, or when a non-subscriber
    /// reaches for the history. One cover on a view that never leaves the screen (#216).
    @State private var showPaywall = false

    /// What the home mic says about Smart Modes: whether the surface is offered, and
    /// which mode the next dictation runs (#489). A copy of the App Group, refreshed by
    /// `refreshSmartMode()` rather than read per body evaluation, because the keyboard
    /// writes it from another process and nothing publishes that write.
    @State private var smartModeMic = SmartModeHomeMic(isOffered: false, effectiveMode: nil)

    /// The rows VoiceOver's actions on the mic offer, resolved with `smartModeMic` so a
    /// body evaluation never asks Apple Intelligence anything (#489).
    @State private var smartModeChoices: SmartModeHomePicker?

    /// The open dial: one long press, from the ring opening to the release (#489).
    @State private var ringSession: SmartModeRingSession?

    /// When the last dial closed. The release of a long press can still reach the mic's
    /// button and the dashboard's swipe as a tap and a drag; neither may act on it.
    @State private var ringClosedAt: Date?

    /// Whether the mic's long-press-then-slide gesture is in flight. Resets on its own
    /// when the touch ends or is cancelled, which is how a dial whose drag never began
    /// still closes.
    @GestureState private var ringGestureActive = false

    /// The mic's frame in the dashboard's coordinate space: the drag is measured from
    /// its centre.
    @State private var micFrame: CGRect = .zero

    /// The dashboard's width, which the dial's band is sized from (#489).
    @State private var dashboardWidth: CGFloat = 0

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Observed so a Smart Mode switch flipped in the Pro hub moves the badge and the
    /// mic's face on the way back here: the switch writes the App Group, which publishes nothing.
    @ObservedObject private var switches = ProFeatureSwitches.shared

    /// The figures behind the Home card, nil until first read. Read from the App
    /// Group on appear and on return to the foreground, like `smartModeMic`, when a dictation
    /// ends and when the day changes: the tally is written by the dictation pipeline, which
    /// publishes nothing.
    @State private var dictationStats: DictationStats?

    /// Whether the stats card is among the cards. Without it Home is laid out as it was
    /// before #728: neither the trial reminder's folding nor the scroll's fade applies.
    private var showsStatsCard: Bool { dictationStats?.showsHomeFigure == true }

    /// The stats screen's languages, measured on the History's texts (#728). Computed off
    /// the main actor when the History changes, never in a view body.
    @State private var dictationLanguages: DictationStats.LanguageBreakdown = .empty

    /// Drives the Pro stats screen (#728).
    @State private var showStats = false

    private static let dashboardSpace = "home.dashboard"

    /// The fade at the bottom of the cards when they scroll.
    private static let scrollFadeHeight: CGFloat = 32

    /// Whether the cards may close up before they scroll: a wide iPad window only (#1375).
    /// An 11-inch iPad in landscape is 834 pt tall, some 30 pt short of the usual spacing.
    private var canTighten: Bool { AdaptiveLayout.isWide(horizontalSizeClass) }

    /// Whether the Home Pro card is the trial reminder, « Votre essai Pro se termine dans
    /// N jours » (#593). Only that state can fold into the header badge.
    private var showsTrialReminder: Bool {
        guard PremiumFlags.paywallVisible else { return false }
        if case .trialEnding = proStatus.homeCardContent(activeFeatures: switches.onCount) { return true }
        return false
    }

    /// What the history offers this user (#70, corrected 2026-08-28): the feature is
    /// Pro, so the hint and the gesture are open, locked, or absent.
    ///
    /// Recomputed on every body evaluation rather than stored, and read through
    /// `proStatus.isProActive` first so SwiftUI actually re-renders: `FeatureGate`
    /// goes straight to the App Group, which publishes nothing. Without touching the
    /// observed object here, a subscription that arrived or lapsed while this screen
    /// was on show would not move the hint until something else redrew it.
    private var entryPoint: HistoryEntryPoint {
        _ = proStatus.isProActive
        return HistoryAvailability.entryPoint
    }

    /// How far up the finger has to travel before the history opens.
    ///
    /// WHY 60pt and not the 20pt that would already register as a drag: this gesture
    /// sits over the whole dashboard, including two buttons and a card. A short flick
    /// while reaching for one of them must not open another screen.
    private let swipeUpThreshold: CGFloat = 60

    /// The history: its own tab in a wide iPad window (#1346), the sheet everywhere else.
    private func openHistory() {
        if let openHistoryColumn {
            openHistoryColumn()
        } else {
            showHistory = true
        }
    }

    var body: some View {
        VStack(spacing: 24) {
            // The cards scroll only when they do not fit: a short screen (iPhone SE, or
            // the iPhone layout an iPad runs in), a last transcription, a large Dynamic
            // Type. Since #788 the mic below is 92 pt tall with its halo, and without
            // this the cards pushed it and the history hint under the tab bar.
            //
            // WHY `ViewThatFits` and not a permanent ScrollView: a scroll view takes
            // every vertical drag that starts on it, which would take the swipe up to
            // the history (#70) away from most of the screen. Here it exists only on
            // the screens that need it, and there the mic and the hint below it,
            // which stay outside, are still where the swipe starts.
            //
            // With the stats card (#728), three steps, the first that fits wins. When the cards do not fit as they
            // are, the trial reminder card folds into the header's « Pro · N jours
            // restants » badge, which already says the same thing and opens the same
            // hub (`foldsTrialReminder`). That is what lets the stats card (#728) sit on
            // an iPhone 15 Pro Max with no scrolling. Only then do the cards scroll, still
            // folded, so the time-sensitive line stays at the top rather than under the fold.
            //
            // In a wide iPad window the cards close up before any of that (`canTighten`,
            // #1375): nothing folds or scrolls while tighter gaps are enough.
            ViewThatFits(in: .vertical) {
                // Centred in the space above the mic. A frame and not a `Spacer` on
                // each side: two collapsed spacers in a 24 pt stack still cost 64 pt,
                // which is what tipped an iPhone SE height into scrolling.
                dashboardCards(foldsTrialReminder: false)
                    .frame(maxHeight: .infinity)
                if canTighten {
                    dashboardCards(foldsTrialReminder: false, isTight: true)
                        .frame(maxHeight: .infinity)
                }
                if showsStatsCard {
                    dashboardCards(foldsTrialReminder: true, isTight: canTighten)
                        .frame(maxHeight: .infinity)
                    ScrollView {
                        dashboardCards(foldsTrialReminder: true, isTight: canTighten)
                    }
                    // A card crossing the bottom edge fades out instead of being sliced,
                    // and the indicator flashes once: both say « there is more below ».
                    // The content margin is the fade's height, so the last card, scrolled
                    // to, sits above the fade in full.
                    .contentMargins(.bottom, Self.scrollFadeHeight, for: .scrollContent)
                    .mask {
                        VStack(spacing: 0) {
                            Rectangle()
                            LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom)
                                .frame(height: Self.scrollFadeHeight)
                        }
                    }
                    .scrollIndicatorsFlash(onAppear: true)
                } else {
                    ScrollView {
                        dashboardCards(foldsTrialReminder: false, isTight: canTighten)
                    }
                }
            }
            .homeSmartModeRingBackdrop(ringSession != nil)

            // The primary action, a round mic since #788. At the bottom of the content
            // rather than among the cards: it is within thumb reach, it stays put when
            // the last-transcription card comes and goes, and it sits where the
            // recording screen's own mic sits.
            // A downloaded model, or Apple's engine picked and ready (#1057).
            if modelManager.canDictate {
                micRow
                    // Above the hint below it, which the dial's line overlaps.
                    .zIndex(1)
            }

            // The affordance for the history (#70), last so it sits at the bottom
            // edge the swipe starts from. Absent entirely on `.hidden`: while the
            // paywall is unreachable the app must look like there is no subscription
            // at all (#236), and a lock leading nowhere is the one place that would
            // break it.
            Group {
                switch entryPoint {
                case .open:
                    SwipeUpHintView { openHistory() }
                case .locked:
                    SwipeUpHintView(isLocked: true) { showPaywall = true }
                case .hidden:
                    EmptyView()
                }
            }
            // Gone rather than blurred while the dial's line is drawn over it.
            .opacity(ringSession != nil && HomeSmartModeRingStyle.showsReleaseHint ? 0 : 1)
            .homeSmartModeRingBackdrop(ringSession != nil)
        }
        .padding()
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.width
        } action: { width in
            dashboardWidth = width
        }
        .coordinateSpace(.named(Self.dashboardSpace))
        // After the width read and the coordinate space, so the Smart Mode dial is sized
        // from the capped column, and before the background, which fills the window.
        .readableContentWidth()
        .background(Color.dictusBackground.ignoresSafeArea())
        // The swipe itself. Attached to the whole dashboard rather than to the hint,
        // because the issue asks for a swipe up "from the home screen" — the hint
        // says where, it is not the only place the gesture is allowed to start.
        //
        // `.gesture` and not `.simultaneousGesture`: a simultaneous drag would fire
        // alongside the buttons underneath instead of losing to their taps, which is
        // exactly backwards. With `minimumDistance` set, a tap never reaches here.
        //
        // Installed only when the gesture leads somewhere. On `.hidden` there is no
        // gesture at all, so nothing on this screen behaves differently for someone
        // who has never heard of the feature; on `.locked` the same swipe opens the
        // paywall, because a user who performed the gesture has asked for the thing.
        .gesture(
            DragGesture(minimumDistance: 20)
                .onEnded { value in
                    // A finger sliding up from the mic to the dial's Normal sector is
                    // a 60 pt swipe up; it chose a mode, it did not ask for the history.
                    guard !isRingBusy else { return }
                    // The predicted end is what makes a fast flick work: the finger
                    // may lift after 30pt while still travelling. Either the actual
                    // or the predicted travel clearing the threshold opens the sheet.
                    let travelled = min(value.translation.height, value.predictedEndTranslation.height)
                    guard travelled < -swipeUpThreshold else { return }
                    if entryPoint == .open {
                        openHistory()
                    } else {
                        showPaywall = true
                    }
                },
            // `.none` rather than an optional gesture: `gesture(_:)` takes a
            // concrete `Gesture`, and the mask is the API's own way to say "declared
            // but not receiving". On `.hidden` no touch on this screen reaches the
            // drag at all.
            //
            // Off as well while the Smart Mode dial is open (#489).
            including: entryPoint == .hidden || ringSession != nil ? .none : .all
        )
        .sheet(isPresented: $showHistory) {
            // A sheet is the vertical transition the issue asks for, and it brings
            // the swipe-down back to the home screen with it. See HistoryView.
            //
            // The store is handed over explicitly rather than left to the ambient
            // environment: a sheet is presented from a different part of the view
            // tree, and an `@EnvironmentObject` that resolves today because the root
            // happens to publish it is a crash waiting for someone to move it.
            HistoryView()
                .environmentObject(history)
                .environmentObject(proStatus)
        }
        .paywallCover(isPresented: $showPaywall)
        .sheet(isPresented: $showStats) {
            if let dictationStats {
                NavigationStack {
                    DictationStatsView(stats: dictationStats, languages: dictationLanguages)
                }
            }
        }
        .onAppear {
            // Refresh model state every time HomeView appears.
            modelManager.loadState()
            refreshSmartMode()
            refreshDictationStats()
            // Apple's engine may have changed since (a language change, an install). Only
            // read for a user who picked it (#1057).
            Task { await modelManager.refreshAppleEngineReadiness() }
        }
        // The keyboard arms modes from another app, so the change lands while this
        // screen is in the background. Coming back to the foreground is when the badge
        // has to catch up — the keyboard does the same on every appearance
        // (`KeyboardState.refreshFromDefaults`), which is what makes the two agree.
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                refreshSmartMode()
                refreshDictationStats()
            }
        }
        // The languages, once per History change rather than in the sheet's body: an old
        // record is measured from its text, a few milliseconds each (#728).
        .task(id: dictationStats == nil ? nil : history.records) {
            guard dictationStats != nil else { return }
            let records = history.records
            let breakdown = await Task.detached(priority: .utility) {
                DictationLanguageCache.shared.breakdown(of: records)
            }.value
            if !Task.isCancelled { dictationLanguages = breakdown }
        }
        // A dictation adds to the tally when its transcript exists, then ends one way or
        // another. Its end and not `lastResult`: a failed Smart Mode or a cancelled polish
        // counted the words and sets no result.
        .onChange(of: coordinator.status) { _, status in
            if !DictationSessionLivenessPolicy.isActive(status) { refreshDictationStats() }
        }
        // Home left open past midnight: the seven days moved (#728). Received on the main
        // run loop because Foundation posts it on a thread of its choosing.
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: RunLoop.main)) { _ in
            refreshDictationStats()
        }
        .onChange(of: proStatus.isProActive) { _, _ in refreshSmartMode() }
        .onChange(of: switches.values) { _, _ in refreshSmartMode() }
        // A dial left open behind another tab would come back stale.
        // The switch line is said once (#1057): leaving Home ends it, so it cannot outlive a
        // model changed on Models since.
        .onDisappear {
            ringSession = nil
            switchedToModelName = nil
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("DictusOnboardingCompleted"))) { _ in
            // WHY onReceive in addition to onAppear:
            // HomeView mounts behind the onboarding fullScreenCover, so onAppear fires
            // before the model is downloaded. When onboarding completes and dismisses
            // the cover, onAppear does NOT re-fire. This notification-based refresh
            // ensures HomeView shows the correct model state immediately.
            modelManager.loadState()
        }
    }

    // MARK: - Dashboard Cards

    /// Logo, model, last transcription and Pro card.
    ///
    /// - Parameter foldsTrialReminder: the trial reminder card is left out and the
    ///   header's badge opens the hub in its place. Nothing changes in any other state.
    /// - Parameter isTight: smaller gaps and a smaller logo, for a wide iPad window too short
    ///   for the usual ones (`canTighten`).
    private func dashboardCards(foldsTrialReminder: Bool, isTight: Bool = false) -> some View {
        let folded = foldsTrialReminder && showsTrialReminder
        return VStack(spacing: isTight ? 12 : 24) {
            // Logo mark
            logoSection(opensTrialOffer: folded, isTight: isTight)

            // Model status card
            modelStatusCard
                .iPadCardHover()
                // The card's « Utiliser » with the model not ready yet (#1057): the usual
                // preparation screen, as Models shows it. On this card and not on the try
                // card, which is gone the moment « Utiliser » is tapped.
                .fullScreenCover(item: Binding(
                    get: { preparingOfferedModel.map(PreparingOfferedModel.init) },
                    set: { preparingOfferedModel = $0?.id }
                )) { item in
                    ModelLoadingOverlay(
                        modelManager: modelManager,
                        modelIdentifier: item.id,
                        context: .modelSelection,
                        isPresented: Binding(
                            get: { preparingOfferedModel != nil },
                            set: { if !$0 { preparingOfferedModel = nil } }
                        )
                    )
                }

            if let switchedToModelName {
                switchedNotice(modelName: switchedToModelName)
            }

            // The user said Non to the recommended model at the end of the onboarding (#1057).
            if showsTryModelCard {
                tryModelCard
                    .iPadCardHover()
            }

            // The free dictation figure (#728), on every build. Absent, not empty, while
            // the last seven days hold nothing: the stack then lays out exactly as it did
            // without it.
            if let dictationStats, dictationStats.showsHomeFigure {
                HomeStatsCard(
                    stats: dictationStats,
                    isPro: proStatus.isProActive,
                    paywallVisible: PremiumFlags.paywallVisible,
                    openStats: { showStats = true },
                    openPaywall: { showPaywall = true }
                )
                .iPadCardHover()
            }

            // Dictations that failed, with their audio (#933). Absent when there are none.
            FailedRecordingsCard()

            // Last transcription preview
            if let result = coordinator.lastResult {
                transcriptionCard(result: result)
                    .iPadCardHover()
            }

            // The Home Pro card: the offer, the trial reminder, or since #216 decision
            // 16 a subscriber's way into the hub. Gated behind
            // PremiumFlags.paywallVisible until the first Pro
            // feature ships and ASC setup is done (#236, #79, #215).
            if PremiumFlags.paywallVisible, !folded {
                ProBannerView { showPaywall = true }
                    .iPadCardHover()
            }
        }
        // On an iPad the shadows of the stacked cards added up to a grey band in the gaps,
        // cut flat at the column's edges once the cards scrolled (#1375). An iPhone keeps them.
        .environment(\.dictusGlassDropsShadow, UIDevice.current.userInterfaceIdiom == .pad)
    }

    /// Reads the dictation figures again (#728). On every build since the Experiments switch
    /// « Dictation stats on Home » was removed (Pierre, 2026-12-18).
    private func refreshDictationStats() {
        dictationStats = DictationStats.current()
    }

    // MARK: - Logo Section

    /// Static 3-bar brand logo at the top of the home screen.
    /// Subscribers see the Dictus Pro gradient wordmark from the paywall hero,
    /// a quiet permanent reminder of what they unlocked.
    ///
    /// - Parameter opensTrialOffer: the trial reminder card is folded into the badge
    ///   (`dashboardCards(foldsTrialReminder:)`), so the badge takes its tap and a chevron.
    /// - Parameter isTight: see `dashboardCards(foldsTrialReminder:isTight:)`.
    private func logoSection(opensTrialOffer: Bool, isTight: Bool) -> some View {
        VStack(spacing: 8) {
            DictusLogo(height: isTight ? 44 : 60)
                .padding(.top, isTight ? 0 : 8)
            if proStatus.isProActive {
                Text("Dictus Pro")
                    .font(.dictusHeading)
                    // Blue: the gradient wordmark. A Pro colour: label text, colour underline.
                    .dictusAccentTitle()
                // During the reverse trial, the one indicator it gets on this screen
                // (#593): discreet, never a nag, and honest about the wordmark above
                // it, which would otherwise read as a subscription.
                if let daysLeft = proStatus.trialBadgeDaysLeft {
                    if opensTrialOffer {
                        Button { showPaywall = true } label: {
                            ProTrialBadge(daysLeft: daysLeft, showsChevron: true)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("home.trialBadge")
                    } else {
                        ProTrialBadge(daysLeft: daysLeft)
                    }
                }
            } else {
                Text("Dictus")
                    .font(.dictusHeading)
                    .foregroundColor(.dictusAccent)
            }
        }
        .padding(.bottom, 8)
    }

    // MARK: - Model Status Card

    /// The "download a model" disc: blue as it ships (a blue disc, the arrow cut out); on a
    /// Pro colour a disc of the colour with the arrow in its ink (#1248 rule v2).
    @ViewBuilder
    private var downloadGlyph: some View {
        let glyph = Image(systemName: "arrow.down.circle.fill").font(.system(size: 40))
        if AccentTheme.shared.drawsBrandBlue {
            glyph.foregroundColor(.dictusAccent)
        } else {
            glyph.symbolRenderingMode(.palette)
                .foregroundStyle(Color.dictusOnAccent, Color.dictusAccentSurface)
        }
    }

    /// Shows active model name and ready status, or prompts to download.
    ///
    /// WHY a prominent card for "no model" state:
    /// First-time users need clear guidance. Without a model, the app can't transcribe.
    /// The card makes the first required action obvious (navigate to Models tab).
    private var modelStatusCard: some View {
        Group {
            // The engine that dictates now (#1083): Apple's when it is picked and ready,
            // even with a downloaded model on disk, which `activeModel` keeps naming.
            if modelManager.activeSpeechEngine?.engine == .apple {
                appleEngineStatusCard
            } else if let modelName = modelManager.activeSpeechEngine?.identifier {
                // Active model display using ModelInfo for human-readable name/size.
                // WHY ModelInfo.forIdentifier: The raw identifier (e.g. "openai_whisper-small")
                // is not user-friendly. ModelInfo maps it to "Small" + "~250 MB".
                HStack {
                    let info = ModelInfo.forIdentifier(modelName)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Active model")
                            .font(.dictusCaption)
                            .foregroundColor(.secondary)
                        Text(info?.localizedDisplayName ?? modelName)
                            .font(.dictusSubheading)
                        if let size = info?.sizeLabel {
                            Text(size)
                                .font(.dictusCaption)
                                .foregroundColor(.secondary)
                        }
                    }
                    Spacer()
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title2)
                        .foregroundColor(.dictusSuccess)
                }
                .padding()
                .dictusGlass()
            } else {
                // No model — prompt to download
                VStack(spacing: 12) {
                    downloadGlyph
                    Text("Download a model to get started")
                        .font(.dictusSubheading)
                        .multilineTextAlignment(.center)
                    Text("Go to the Models tab to download your first transcription model.")
                        .font(.dictusCaption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding()
                .dictusGlass()
            }
        }
    }

    /// The active-model card when Apple's engine dictates: picked and ready, with or
    /// without a downloaded model (#1057, #1083). The strings are the Models screen's
    /// Apple card's.
    private var appleEngineStatusCard: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Active model")
                    .font(.dictusCaption)
                    .foregroundColor(.secondary)
                Text("Apple (on-device)", comment: "Models screen: name of Apple's speech recognition as an engine the user can pick.")
                    .font(.dictusSubheading)
                Text("No download in Dictus", comment: "Apple engine card: where the size of a downloadable model is shown.")
                    .font(.dictusCaption)
                    .foregroundColor(.secondary)
            }
            Spacer()
            Image(systemName: "checkmark.circle.fill")
                .font(.title2)
                .foregroundColor(.dictusSuccess)
        }
        .padding()
        .dictusGlass()
        .accessibilityIdentifier("home.activeModel.apple")
    }

    // MARK: - Recommended model card (#1057)

    /// Wrapper so `.fullScreenCover(item:)` can take a plain model identifier.
    private struct PreparingOfferedModel: Identifiable {
        let id: String
    }

    /// « Utiliser <model> »: the explicit choice the card offers. Ready: switched now, and
    /// the line says so. Not ready: the preparation screen, then the switch.
    private func useOfferedModel() {
        let name = offeredModelName
        let identifier = modelManager.offeredModel
        if modelManager.useOfferedModelFromCard() {
            switchedToModelName = name
        } else if !modelManager.isOfferedModelReady {
            preparingOfferedModel = identifier
        }
        tryCardDismissals += 1
    }

    private func switchedNotice(modelName: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundColor(.dictusSuccess)
            Text("\(modelName) is ready: Dictus now uses it for dictation.",
                 comment: "Home, once, after the « Use <model> » card switched to a model that was already ready (#1057). The argument is the model's name, e.g. Parakeet v3.")
                .font(.dictusCaption)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding()
        .dictusGlass()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("home.modelSwitchNotice")
    }

    private var showsTryModelCard: Bool {
        _ = tryCardDismissals
        return ParakeetHandoff.showsTryCard(
            in: AppGroup.defaults, appleDictates: modelManager.activeSpeechEngine?.engine == .apple
        )
    }

    /// The offered model's name, never a hard-coded one: the onboarding offers whatever it
    /// recommended for the language.
    private var offeredModelName: String {
        let identifier = modelManager.offeredModel
        return ModelInfo.forIdentifier(identifier)?.localizedDisplayName ?? identifier
    }

    private var tryModelCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("Try \(offeredModelName)", comment: "Home card title (#1057), for a user who said No to the recommended model at the end of the onboarding. The argument is that model's name, e.g. Parakeet v3.")
                    .font(.dictusSubheading)
                Spacer()
                Button {
                    ParakeetHandoff.dismissTryCard(in: AppGroup.defaults)
                    PersistentLog.log(.diagnosticProbe(component: "ParakeetHandoff", instanceID: "app",
                                                       action: "tryCardDismissed", details: ""))
                    tryCardDismissals += 1
                } label: {
                    Image(systemName: "xmark")
                        .foregroundColor(.secondary)
                }
                .accessibilityLabel(Text("Close"))
                .accessibilityIdentifier("home.tryModel.close")
            }
            Text("More accurate than Apple's model.",
                 comment: "Home « Try <model> » card (#1057): why the recommended model.")
                .font(.dictusCaption)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: useOfferedModel) {
                Text("Use \(offeredModelName)", comment: "Home « Try <model> » card button (#1057): makes the recommended model the engine, now if it is ready, otherwise once it is. The argument is the model's name, e.g. Parakeet v3.")
                    .font(.dictusCaption.weight(.semibold))
            }
            .accessibilityIdentifier("home.tryModel.use")
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .dictusGlass()
    }

    // MARK: - Last Transcription Card

    /// Shows the most recent transcription result in a tappable glass card.
    /// Tap to copy to clipboard (same behavior as RecordingView result).
    private func transcriptionCard(result: String) -> some View {
        Button {
            UIPasteboard.general.string = result
            HapticFeedback.recordingStopped()
            showCopiedFeedback = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                showCopiedFeedback = false
            }
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(showCopiedFeedback ? "Copied!" : "Last transcription")
                        .font(.dictusCaption)
                        .foregroundColor(showCopiedFeedback ? .dictusSuccess : .secondary)
                        .animation(.easeOut(duration: 0.2), value: showCopiedFeedback)
                    Spacer()
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 13))
                        .foregroundColor(.secondary.opacity(0.6))
                }
                Text(result)
                    .font(.dictusBody)
                    .foregroundColor(.primary)
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)
                if let mode = coordinator.unappliedSmartMode {
                    Text("\(mode): not applied. This is the text as dictated.",
                         comment: "Under Home's last transcription (#933): a keyboard dictation made with a Smart Mode ended before the mode ran. The placeholder is the mode's name, e.g. \"→ EN\".")
                        .font(.dictusCaption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.leading)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .dictusGlass()
        }
        .buttonStyle(GlassPressStyle(pressedScale: 0.97))
    }

    // MARK: - New Dictation Button

    /// The mic, centred, with the Smart Mode dial's resting hint around it (#489).
    ///
    /// Everything Smart Mode draws here is an overlay or a background on the mic: the
    /// chevrons, the ring, the line under it. None of it owns layout, so the mic is
    /// exactly where #788 put it whatever the dial is doing, and the recording screen,
    /// which lines its own button up on this one, sees no difference.
    private var micRow: some View {
        newDictationButton
            // The ring and the resting hint behind the mic, so the mic draws over both.
            // Outside the button's accessibility modifiers on purpose: inside them, the
            // resting hint's symbols inherited the mic's identifier and read as more mics.
            .background {
                if let ringSession {
                    HomeSmartModeRing(session: ringSession)
                        // The segments spring out on their own (`HomeSmartModeRing`); this is
                        // the way back into the mic, on release or cancel.
                        .transition(reduceMotion
                                    ? .opacity
                                    : .opacity.combined(with: .scale(scale: HomeSmartModeRingStyle.segmentHiddenScale)))
                } else if smartModeMic.isOffered {
                    HomeSmartModeRestHint()
                }
            }
            .overlay(alignment: .top) {
                if let ringSession, HomeSmartModeRingStyle.showsReleaseHint {
                    HomeSmartModeRingHint(hint: ringSession.hint)
                        .fixedSize()
                        .offset(y: DictusHalo.size(isPill: false).height + 12)
                }
            }
            .frame(maxWidth: .infinity)
    }

    /// The round mic that starts a dictation. Only shown when a model is ready.
    ///
    /// WHY `AnimatedMicButton` (#788): the onboarding and the recording screen already
    /// draw their mic with it, so the home action is the same object the user taps on
    /// the next screen. Its status is pinned to `.idle`: as soon as a dictation starts,
    /// MainTabView covers this screen with the recording overlay, which carries the
    /// live states.
    ///
    /// The armed Smart Mode (#489) shows on it twice: the mode's glyph in the brand's
    /// deep blue as its face, and the keyboard pill's own corner badge. Both only when
    /// the next dictation will actually run it. Normal is a plain mic.
    ///
    /// WHY a button that starts dictation instead of a NavigationLink to TestDictationView:
    /// NavigationLink pushes TestDictationView inside the NavigationStack. Meanwhile,
    /// MainTabView shows a RecordingView overlay when coordinator.status != .idle.
    /// This creates TWO stacked RecordingViews. When the overlay dismisses (status → idle),
    /// the pushed TestDictationView is still there with its nav bar visible.
    /// A Button just starts dictation — the MainTabView overlay handles the full UI.
    private var newDictationButton: some View {
        AnimatedMicButton(
            status: .idle,
            badge: ringSession == nil ? smartModeMic.effectiveMode?.badge : nil,
            face: micFace,
            showsPressFeedback: ringSession == nil
        ) {
            // The release of a long press still arrives here as a tap when the finger
            // lifts on the mic. The dial being open, or having just closed, is what says
            // so, and it must not also start a recording: lifting on the mic is the
            // dial's cancel.
            guard !isRingBusy else { return }
            startDictation()
        }
        // The mic grows while the dial is open, around its own centre: a render scale,
        // so the layout, the anchor the recording screen lines up on (#788) and the
        // dial's geometry do not move.
        .scaleEffect(ringSession != nil && !reduceMotion ? HomeSmartModeRingStyle.openMicScale : 1)
        .animation(reduceMotion ? HomeSmartModeRingStyle.reducedMotionFade : HomeSmartModeRingStyle.micSpring,
                   value: ringSession != nil)
        // The dial's gesture: hold for the keyboard fan's 0.35 s, then slide. Simultaneous
        // rather than high-priority so a plain tap pays no delay, the fan's own reasoning
        // (`ToolbarView.micPill`). The drag is measured in the dashboard's space so the
        // finger keeps being tracked once it leaves the button.
        .simultaneousGesture(
            LongPressGesture(minimumDuration: 0.35)
                .sequenced(before: DragGesture(minimumDistance: 0,
                                               coordinateSpace: .named(Self.dashboardSpace)))
                .updating($ringGestureActive) { value, active, _ in
                    if case .second(true, _) = value { active = true }
                }
                .onChanged { value in
                    guard case .second(true, let drag) = value else { return }
                    if ringSession == nil { openRing() }
                    if let drag { moveRing(to: drag.location) }
                }
                .onEnded { value in
                    guard case .second(true, let drag) = value else { return }
                    if let drag { moveRing(to: drag.location) }
                    releaseRing()
                },
            including: smartModeMic.isOffered ? .all : .none
        )
        // A touch the system cancelled, or a long press lifted before the drag began,
        // never reaches `onEnded`: the gesture state resetting is the one signal left.
        .onChange(of: ringGestureActive) { _, active in
            if !active, ringSession != nil { closeRing(cancelled: true) }
        }
        .onGeometryChange(for: CGRect.self) { proxy in
            proxy.frame(in: .named(Self.dashboardSpace))
        } action: { frame in
            micFrame = frame
        }
        // The visible label went with the rectangle; VoiceOver keeps it, and hears the
        // mode the dictation will run as the value (#397's missing half, on this mic).
        .accessibilityLabel("New dictation")
        .accessibilityValue(smartModeMic.isOffered
                            ? Text(HomeSmartModeCopy.spokenName(of: smartModeMic.effectiveMode))
                            : Text(verbatim: ""))
        // The dial without the gesture, which VoiceOver takes for itself: one action per
        // row that may be chosen. Choosing arms the mode and stops there — the
        // double-tap that follows is the dictation, and VoiceOver reads the new value
        // first, so the user hears what they picked before anything records.
        .accessibilityActions {
            if let choices = smartModeChoices {
                ForEach(choices.entries.filter(choices.canChoose)) { entry in
                    Button(accessibilityActionName(for: entry)) { chooseFromAccessibility(entry) }
                }
            }
        }
        .accessibilityIdentifier("home.newDictation")
        // The recording screen draws its own button at this height, so tapping here
        // shows no jump (#788).
        .reportsPrimaryMicAnchor()
    }

    /// The mic's face: the targeted row's while the dial is open, the armed mode's at
    /// rest, nil for the plain mic.
    private var micFace: AnimatedMicButton.MicFace? {
        if let ringSession {
            return HomeSmartModeCopy.micFace(for: ringSession.micEntry)
        }
        return smartModeMic.effectiveMode.flatMap { HomeSmartModeCopy.micFace(for: .mode($0)) }
    }

    /// A tap on the mic, or a dial released on a mode after arming it.
    private func startDictation() {
        // A tap that lands during a model load gets the preparation screen instead of
        // being swallowed by `startDictation`'s guard (#484). The button stays live and
        // keeps its shape: `isModelReady` above says a model is on disk and elected, which
        // is a different question from whether one is loading right now.
        switch coordinator.recordTapDecision {
        case .presentPreparation:
            presentModelPreparation()
        case .startDictation:
            coordinator.startDictation(origin: .app)
        }
    }

    // MARK: - Smart Mode Dial

    /// Whether the dial is open or closed so recently that its release is still being
    /// delivered to the mic's tap and the dashboard's swipe.
    private var isRingBusy: Bool {
        if ringSession != nil { return true }
        guard let ringClosedAt else { return false }
        return Date().timeIntervalSince(ringClosedAt) < 0.4
    }

    /// Re-read what the home mic shows from the App Group.
    private func refreshSmartMode() {
        smartModeMic = SmartModeHomeMic.current
        smartModeChoices = smartModeMic.isOffered ? SmartModeHomePicker.current() : nil
    }

    /// Open the dial when the long press completes.
    ///
    /// Resolved at open, as the keyboard fan is: armability cannot change between the
    /// press and the release, and reading it once keeps `SystemLanguageModel` off the
    /// per-frame path of the drag.
    private func openRing() {
        guard let picker = SmartModeHomePicker.current() else { return }
        // Sized now, from the screen it opens on: about three quarters of the width, no
        // taller than the room above the mic.
        let radii = SmartModeRingLayout.radii(
            width: dashboardWidth,
            heightAbove: micFrame.midY - HomeSmartModeRingStyle.topClearance
        )
        // A firmer impact than the selection ticks that follow, so the hand tells
        // "it opened" from "it moved".
        HapticFeedback.longPressRecognized()
        withAnimation(reduceMotion ? HomeSmartModeRingStyle.reducedMotionFade : HomeSmartModeRingStyle.micSpring) {
            ringSession = SmartModeRingSession(
                picker: picker, innerRadius: radii.inner, outerRadius: radii.outer
            )
        }
        PersistentLog.log(.diagnosticProbe(
            component: "HomeView", instanceID: "-", action: "smartModeRingOpened",
            details: "entries=\(picker.entries.count) armed=\(picker.armedIdentifier ?? "normal") "
                + "radii=\(Int(radii.inner))-\(Int(radii.outer))"
        ))
    }

    /// Feed the finger's position, in the dashboard's space, to the dial.
    private func moveRing(to location: CGPoint) {
        guard var session = ringSession else { return }
        let point = CGPoint(x: location.x - micFrame.midX, y: location.y - micFrame.midY)
        let cue = session.move(to: point)
        ringSession = session
        if cue == .tick { HapticFeedback.keyTapped() }
    }

    /// Lift the finger: arm and record, open the paywall, refuse, or nothing.
    private func releaseRing() {
        guard let session = ringSession else { return }
        let outcome = session.commit()
        closeRing(cancelled: false)
        switch outcome {
        case .cancel:
            break
        case .refused:
            HapticFeedback.actionRefused()
        case .openPaywall:
            showPaywall = true
        case .record:
            refreshSmartMode()
            startDictation()
        }
        PersistentLog.log(.diagnosticProbe(
            component: "HomeView", instanceID: "-", action: "smartModeRingReleased",
            details: "outcome=\(Self.logName(outcome)) source=home"
        ))
    }

    private func closeRing(cancelled: Bool) {
        ringClosedAt = Date()
        withAnimation(reduceMotion ? HomeSmartModeRingStyle.reducedMotionFade : HomeSmartModeRingStyle.micSpring) {
            ringSession = nil
        }
        if cancelled {
            PersistentLog.log(.diagnosticProbe(
                component: "HomeView", instanceID: "-", action: "smartModeRingReleased",
                details: "outcome=interrupted source=home"
            ))
        }
    }

    /// VoiceOver's action for `entry`: arm it (Normal disarms), or open the paywall.
    private func chooseFromAccessibility(_ entry: SmartModeFanEntry) {
        guard let picker = SmartModeHomePicker.current() else { return }
        switch picker.choose(entry) {
        case .openPaywall:
            showPaywall = true
        case .armed, .disarmed:
            refreshSmartMode()
        case .refused:
            HapticFeedback.actionRefused()
        }
        PersistentLog.log(.diagnosticProbe(
            component: "HomeView", instanceID: "-", action: "smartModeChosen",
            details: "row=\(entry.id) source=homeAccessibility"
        ))
    }

    private func accessibilityActionName(for entry: SmartModeFanEntry) -> String {
        if case .pro = entry { return String(localized: "Dictus Pro") }
        return String(localized: "Use \(HomeSmartModeCopy.spokenName(of: entry.smartMode))",
                      comment: "VoiceOver action on the Home mic that arms this Smart Mode. The placeholder is the mode's name, or Normal.")
    }

    private static func logName(_ outcome: SmartModeRingRelease) -> String {
        switch outcome {
        case .cancel: return "cancel"
        case .refused: return "refused"
        case .openPaywall: return "paywall"
        case .record(let entry): return "record:\(entry.id)"
        }
    }
}

#Preview {
    NavigationStack {
        HomeView(modelManager: ModelManager(), showHistory: .constant(false))
            .environmentObject(DictationCoordinator.shared)
            .environmentObject(ProStatusManager())
            .environmentObject(TranscriptionHistoryStore.shared)
    }
}
