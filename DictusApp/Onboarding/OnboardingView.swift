// DictusApp/Onboarding/OnboardingView.swift
// Container for the onboarding flow with programmatic-only step advancement.
import SwiftUI
import AVFoundation
import DictusCore

/// Onboarding flow presented as a fullScreenCover on first launch.
/// Steps (#649, #675): intro, language, keyboard setup, Apple Intelligence (#683, only on a
/// capable iPhone where it is not ready), the Smart Modes scene (#679) and right after it
/// the pick of three Smart Modes (#677), then the voice notes, vocabulary and history
/// scenes (#680), all only where Smart Modes can run, model
/// preparation (only while the model is still downloading or compiling), microphone (only
/// while not yet granted), first dictation through the globe key, how to stop Dictus from the
/// Dynamic Island or the Lock Screen (#681), completion. The order is
/// `OnboardingStep.allCases`; which steps are passed over is
/// `OnboardingStep.next(skipping:deviceCanRunSmartModes:)`.
///
/// WHY switch/case instead of TabView:
/// TabView(.page) allows the user to swipe between pages, which means they could
/// skip required steps (mic permission, keyboard setup, model download).
/// Using a manual switch/case on the current step ensures the user can ONLY
/// advance via each page's completion button — no swiping. This guarantees every
/// prerequisite is properly set up before the user reaches the test recording step.
///
/// WHY @Binding isComplete:
/// The parent (DictusApp.swift) owns `hasCompletedOnboarding` and writes it to the App Group.
/// When the last page (the completion step) finishes, it sets isComplete = true,
/// which writes to App Group UserDefaults and dismisses the fullScreenCover.
///
/// WHY THE POLISH PAGE IS GONE (#649 decision 2): polish adds seconds to every dictation,
/// Parakeet's output is already clean, and a new user judges Dictus on speed. Polish stays
/// off by default and is found in Settings; a user who already turned it on keeps it.
struct OnboardingView: View {
    @Binding var isComplete: Bool

    /// The step on screen, persisted on every change.
    ///
    /// WHY persisted, and in the App Group: when the user enables "Allow Full Access" in
    /// iOS Settings, iOS's TCC daemon kills the main app because the
    /// kTCCServiceKeyboardNetwork permission changes. The step has to survive that
    /// termination so the user resumes at the right place. `OnboardingStep.current()` also
    /// places an install that was mid-onboarding on the pre-#649 page numbering.
    ///
    /// WHY @State + an explicit save instead of @AppStorage: the stored value is a step
    /// name with a one-time migration in front of it, which @AppStorage cannot express.
    @State private var step: OnboardingStep = OnboardingStep.current()

    /// One `ModelManager` for the whole flow, shared by the language page that starts the
    /// download and the preparation page that waits for it (#649).
    ///
    /// WHY HERE and not in the pages: the download now starts two pages before anybody
    /// watches it. A manager owned by the language page would be released with that page,
    /// and the preparation page would build a second one that only learns about the
    /// transfer through the peer broadcast. One owner for the length of the flow keeps a
    /// single source of truth for "is the model ready", which is also what decides whether
    /// the preparation step is shown at all.
    @StateObject private var modelManager = ModelManager()

    /// The engine route the language step decided, and Apple's install on the Apple route
    /// (#1057). Owned here for the same reason as `modelManager`: the install starts on
    /// the language step and is watched by the preparation step.
    @StateObject private var appleSetup = OnboardingAppleEngineSetup()

    /// Set while the language step reads Apple's availability to decide the route, so a
    /// second tap on Confirm does not decide it twice.
    @State private var isDecidingRoute = false

    /// The model whose download the language screen just started, while the keep-open
    /// popup is up (`keepOpenWarning`). nil otherwise.
    @State private var keepOpenWarningModel: String?

    /// Whether that download is Parakeet's behind Apple's model (#1057), so the popup says
    /// the user can already dictate. False on today's route, whose text is unchanged.
    @State private var keepOpenWarningBehindApple = false

    /// Whether this iPhone could ever run Smart Modes, which decides whether the Pro steps
    /// are part of the flow (#677, #593 decision 2). Read once: hardware, OS and SDK do
    /// not change during an onboarding, and the progress bar must not change length.
    @State private var deviceCanRunSmartModes = SmartModeAvailability.deviceIsCapable

    /// The language step's choices as the user left them by going back to the intro
    /// (#700), so the step shows them again instead of the prefill. nil until then.
    ///
    /// WHY HERE: the page is rebuilt on every visit (`.id(step)`), and its own state goes
    /// with it. Held in memory only: nothing is written before the step is confirmed,
    /// because confirming is what applies the setup and starts the download.
    @State private var languageDraft: LanguageSetup?

    /// The Smart Mode pick as the user left it (#725), so going back to the pick, or
    /// coming forward to it again, shows that selection instead of an empty pick. nil until
    /// the user has touched it.
    ///
    /// WHY HERE: like `languageDraft`, the page goes with its state on every step change.
    /// After a kill it is nil again, and the page opens on what this run's Continue wrote
    /// (`SmartModePick.committed(spokenLanguage:)`), whichever way it is reached.
    @State private var smartModePickDraft: SmartModePick?

    /// Whether the last step change went back (#700, #725), which turns the slide around:
    /// the step gone back to comes in from the leading edge and the one left goes out by the
    /// trailing one.
    @State private var isGoingBack = false

    /// Whether the completion step asks about the recommended model (#1057, design v3).
    /// Decided when the step is reached, not on every redraw: the answer and the switch
    /// change what `ModelOfferPage.isShown` reads, and the page must stay up through both.
    @State private var showsModelOffer = ModelOfferPage.isShown

    /// Return on a hardware keyboard, shared by every page's primary button (#1352).
    @State private var returnKey = OnboardingReturnKey()

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    /// Reset when the first dictation is left, so Home does not open on its transcription.
    @EnvironmentObject private var coordinator: DictationCoordinator

    var body: some View {
        GeometryReader { geometry in
            let layout = layout(in: geometry)
            let card = layout.size(in: geometry.size)
            ZStack(alignment: .topTrailing) {
                // Current page content — only one page visible at a time
                currentPage
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    // The Skip under the primary button (#700), drawn by the page's shell
                    // (`OnboardingSkipRow`) on the steps that offer it.
                    .environment(\.onboardingSkip, step.isSkippable ? OnboardingSkipAction(perform: skip) : nil)
                    // Under the top row; a split page (#1352) runs the card's full height and
                    // leaves the row's room in its right half only.
                    .padding(.top, layout == .split ? 0 : layout.headerTop)
                    .padding(.bottom, layout == .split ? 0 : layout.bottomInset)
                    .transition(pageTransition(in: layout))
                    .id(step) // Force SwiftUI to treat each page as a unique view for transitions

                // The shell's top row (#675, #700, #725): back chevron and progress bar. Outside
                // the sliding page so it stays put while the pages change under it, and
                // only its segments animate.
                OnboardingTopBar(
                    step: step,
                    deviceCanRunSmartModes: deviceCanRunSmartModes,
                    onBack: step.stepBack != nil ? goBack : nil
                )
                .padding(.top, OnboardingMetrics.topBarTopPadding + layout.topInset)
                .frame(width: layout == .split ? card.map { $0.width / 2 } : nil)
            }
            .frame(width: card?.width, height: card?.height)
            .modifier(OnboardingCardSurface(layout: layout))
            // Centred in the window, or in what an open keyboard leaves of it.
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .environment(\.onboardingLayout, layout)
            .background { OnboardingBackdrop(layout: layout).ignoresSafeArea() }
        }
        // Return on a hardware keyboard presses the step's primary button (#1352), or
        // closes the popup while it is up.
        //
        // WHY FROM HERE AND NOT ON THE POPUP'S BUTTON: Return goes to the page even under
        // an alert, and a shortcut on "Got it" never fires.
        .environment(\.onboardingReturnKey, keepOpenWarningModel == nil ? returnKey : nil)
        .background {
            if keepOpenWarningModel != nil {
                OnboardingReturnShortcut(returnKey: returnKey) { keepOpenWarning.wrappedValue = false }
            }
        }
        .alert(keepOpenWarningTitle, isPresented: keepOpenWarning) {
            Button("Got it") {}
        } message: {
            keepOpenWarningMessage
        }
        // A run iOS killed mid-onboarding (Full Access) picks the Apple route back up.
        .onAppear(perform: resumeAppleRouteIfNeeded)
        // Prevent interactive dismiss (swipe down) on the fullScreenCover
        .interactiveDismissDisabled()
        .animation(.easeInOut(duration: 0.3), value: step)
    }

    // MARK: - Layout

    /// A full page, or a card on an iPad (#1352). Read from the whole window: the geometry
    /// is what the safe areas leave, and an open keyboard is one of them.
    private func layout(in geometry: GeometryProxy) -> OnboardingLayout {
        let insets = geometry.safeAreaInsets
        let window = CGSize(
            width: geometry.size.width + insets.leading + insets.trailing,
            height: geometry.size.height + insets.top + insets.bottom
        )
        return .resolve(window: window, isWide: AdaptiveLayout.isWide(horizontalSizeClass))
    }

    /// Slide transition: new page slides in from trailing edge,
    /// old page slides out to leading edge — standard forward navigation feel.
    /// Going back (#700) runs it the other way round.
    ///
    /// WHY A FADE WHEN SPLIT: the top row is over the right half only, and the left half
    /// would slide across it.
    private func pageTransition(in layout: OnboardingLayout) -> AnyTransition {
        guard layout != .split else { return .opacity }
        return .asymmetric(
            insertion: .move(edge: isGoingBack ? .leading : .trailing),
            removal: .move(edge: isGoingBack ? .trailing : .leading)
        )
    }

    /// The page of the step on screen.
    @ViewBuilder
    private var currentPage: some View {
        switch step {
        case .welcome:
            WelcomePage(onNext: advance)
        case .language:
            LanguageSetupPage(draft: $languageDraft, onConfirm: confirmLanguage)
        case .keyboardSetup:
            KeyboardSetupPage(onNext: advance)
        case .appleIntelligence:
            AppleIntelligencePage(
                modelManager: modelManager,
                modelIdentifier: onboardingModel,
                onNext: advance
            )
        case .smartModesScene:
            SmartModesScenePage(
                modelManager: modelManager,
                modelIdentifier: onboardingModel,
                onNext: advance
            )
        case .smartModePick:
            SmartModePickPage(
                modelManager: modelManager,
                modelIdentifier: onboardingModel,
                draft: $smartModePickDraft,
                onContinue: advance
            )
        case .voiceNotesScene:
            VoiceNotesScenePage(
                modelManager: modelManager,
                modelIdentifier: onboardingModel,
                onNext: advance
            )
        case .vocabularyScene:
            VocabularyScenePage(
                modelManager: modelManager,
                modelIdentifier: onboardingModel,
                onNext: advance
            )
        case .historyScene:
            HistoryScenePage(
                modelManager: modelManager,
                modelIdentifier: onboardingModel,
                onNext: advance
            )
        case .modelPreparation:
            // Apple's route waits for Apple's model; an install that failed
            // has already turned the route into today's, so the Dictus
            // download page takes this place with its progress and retry.
            if appleSetup.isAppleRoute {
                AppleModelPreparationPage(setup: appleSetup, onNext: advance)
            } else {
                ModelDownloadPage(
                    modelManager: modelManager,
                    modelIdentifier: onboardingModel,
                    onNext: advance
                )
            }
        case .microphone:
            MicPermissionPage(onNext: advance)
        case .firstDictation:
            GlobeKeyTutorialPage(onComplete: leaveFirstDictation)
        case .stopStandby:
            StopStandbyPage(onNext: advance)
        case .completion:
            // Apple's route with a model downloading behind it (#1057): the last
            // step first asks whether to use it, then ends on the usual screen.
            if showsModelOffer {
                ModelOfferPage(modelManager: modelManager, onFinish: finish)
            } else {
                OnboardingSuccessView(onComplete: finish)
            }
        }
    }

    // MARK: - Skip

    /// The shell's Skip, under the primary button on the steps that offer it
    /// (`OnboardingStep.isSkippable`, `OnboardingSkipRow`).
    ///
    /// - A feature scene (Smart Modes, voice notes, vocabulary, history): jumps the whole
    ///   scene sequence, the pick inside it included (#679, #680, #649 decision 8). Nothing
    ///   is written, so the fan keeps the seed, or the pick's list if Continue wrote one.
    /// - The Smart Mode pick: writes nothing, so the fan keeps the seed (#677), or the list
    ///   this run's Continue already wrote when the user came back to the pick (#725), and
    ///   jumps the rest of the sequence like the scenes around it.
    ///
    ///   WHY THE PICK JUMPS TOO (#680): the shell draws one Skip at one place on every page
    ///   of the sequence, and decision 8 gives it one meaning. Before #680 the pick was the
    ///   sequence's last step, so its plain "next" and the jump landed on the same step;
    ///   with the three scenes after it, keeping a plain "next" would make the same button
    ///   leave the sequence on one page and stay in it on the next.
    /// - The first dictation: closes the keyboard and moves on, as a finished dictation
    ///   does, to how to stop Dictus (#681).
    private func skip() {
        switch step {
        case .smartModesScene, .voiceNotesScene, .vocabularyScene, .historyScene:
            skipSceneSequence()
        case .smartModePick:
            PersistentLog.log(.onboardingSmartModePickSkipped)
            skipSceneSequence()
        case .firstDictation:
            PersistentLog.log(.onboardingGlobeTutorialSkipped)
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
            leaveFirstDictation()
        case .welcome, .language, .keyboardSetup, .appleIntelligence, .modelPreparation, .microphone,
             .stopStandby, .completion:
            advance()
        }
    }

    /// Leaves the scene sequence for the first step after it (`stepAfterSceneSequence`).
    private func skipSceneSequence() {
        guard let next = step.stepAfterSceneSequence(
            skipping: satisfiedSteps, deviceCanRunSmartModes: deviceCanRunSmartModes
        ) else { return }
        PersistentLog.log(.onboardingSceneSequenceSkipped(from: step.rawValue, to: next.rawValue))
        go(to: next)
    }

    // MARK: - Model

    /// The model the onboarding installs: the recommendation for the language the user
    /// confirmed and this device.
    ///
    /// Read from the settings the language page wrote, not held in memory, so it is still
    /// the same model after iOS kills the app during keyboard setup and the flow resumes.
    private var onboardingModel: String {
        ModelInfo.recommendedIdentifier()
    }

    /// Whether `identifier` has finished preparing, so the preparation step has nothing to
    /// show. Same test the preparation page applies (#433): files listed AND some model
    /// active, because a listed model whose compile was interrupted cannot transcribe yet.
    private func isReady(_ identifier: String) -> Bool {
        modelManager.downloadedModels.contains(identifier) && modelManager.isModelReady
    }

    // MARK: - Navigation

    private func advance() {
        guard let next = step.next(skipping: satisfiedSteps, deviceCanRunSmartModes: deviceCanRunSmartModes) else {
            return
        }
        go(to: next)
    }

    /// The steps with nothing left to ask, which `OnboardingStep.next(skipping:deviceCanRunSmartModes:)` passes
    /// over (#675). Which steps may be passed over is DictusCore's rule; this only reads
    /// the facts it needs from the app and the system.
    ///
    /// - Apple Intelligence: shown only on a capable iPhone where it is not ready (#683,
    ///   #649 decision 7). Read when the keyboard step moves on, so a user who turned it on
    ///   earlier, or an iPhone that can never run it, never sees the step.
    /// - The preparation: shown only while there is something to wait for (#649 decision
    ///   1.6). A download that finished while the user was in Settings goes straight on,
    ///   and so does Apple's model once it is installed and picked (#1057).
    /// - The microphone: already granted on a second run, or by an install that went
    ///   through the order before #675, where the microphone came first. A denied
    ///   microphone is still shown, because that page says where to turn it back on.
    /// - How to stop Dictus: passed over on an iPad, where iPadOS shows no Live Activity
    ///   (#681, `OnboardingStep.passedOver(on:)`). Every iPhone sees it.
    private var satisfiedSteps: Set<OnboardingStep> {
        var satisfied: Set<OnboardingStep> = []
        if !AppleIntelligenceOnboarding.isStepNeeded {
            satisfied.insert(.appleIntelligence)
        }
        if isReady(onboardingModel) || appleSetup.phase == .ready {
            satisfied.insert(.modelPreparation)
        }
        if AVAudioApplication.shared.recordPermission == .granted {
            satisfied.insert(.microphone)
        }
        // How to stop Dictus: nothing to show on an iPad, which has no Live Activity (#681).
        satisfied.formUnion(OnboardingStep.passedOver(on: DeviceCapabilities.current()))
        return satisfied
    }

    private func go(to newStep: OnboardingStep) {
        if newStep == .completion {
            showsModelOffer = ModelOfferPage.isShown
        }
        OnboardingStep.save(newStep)
        show(newStep, goingBack: false)
    }

    /// The shell's back control (#700, #725): from the language step to the intro, which
    /// starts again at its first page (`WelcomePage` is rebuilt), and inside the scene
    /// sequence to the step before (`OnboardingStep.stepBack`), whose scene starts its loop
    /// again from the beginning (the page is rebuilt, and its player's clock with it).
    /// `OnboardingStep.goBack` records the step first, so an app killed now resumes there.
    ///
    /// Nothing here touches the model download: `modelManager` belongs to this view, not
    /// to the pages, so the transfer and the pages' download pill carry on across it.
    private func goBack() {
        let from = step
        guard let back = OnboardingStep.goBack(from: from) else { return }
        PersistentLog.log(.onboardingWentBack(from: from.rawValue, to: back.rawValue))
        show(back, goingBack: true)
    }

    /// Puts `newStep` on screen with the slide that matches the direction.
    ///
    /// WHY THE STEP CHANGES ONE TURN LATER WHEN THE DIRECTION FLIPS: a page that leaves
    /// slides out with the transition it was last drawn with. Changing the direction and
    /// the step together would send the leaving page off with the old direction's edge,
    /// against the page coming in. The new direction is drawn first, then the step changes.
    private func show(_ newStep: OnboardingStep, goingBack: Bool) {
        guard goingBack != isGoingBack else {
            withAnimation {
                step = newStep
            }
            return
        }
        isGoingBack = goingBack
        DispatchQueue.main.async {
            withAnimation {
                step = newStep
            }
        }
    }

    /// Writes the language setup, decides the engine route, and moves on (#649, #1057).
    ///
    /// THE ROUTE (#1057, `OnboardingEngineRoute`): where Apple's on-device model covers the
    /// confirmed language on this iPhone, confirming asks iOS for that model, which the
    /// user dictates with. Parakeet recommended: its download starts behind Apple, with the
    /// popup saying the user can already dictate (`startDownloadBehindApple`). Anywhere
    /// else, today's route below, unchanged. If Apple's install fails, the route falls back
    /// to the download without stopping the user (`OnboardingAppleEngineSetup.start`).
    ///
    /// WHY THE DOWNLOAD STARTS HERE: the microphone and keyboard steps take the user a
    /// minute or two, much of it in iOS Settings. Starting the transfer now spends that
    /// time downloading instead of making the user wait for it afterwards. It runs on the
    /// background `URLSession` (#449), on any network and without asking (decision 5),
    /// survives the trip to Settings and the kill that enabling Full Access causes, and
    /// its compile waits for the foreground (`ModelManager.waitForForegroundToCompile`).
    private func confirmLanguage(_ setup: LanguageSetup) {
        guard !isDecidingRoute else { return }
        setup.apply()
        let model = setup.recommendedModel(on: DeviceCapabilities.current())
        isDecidingRoute = true
        Task {
            let route = await appleSetup.decide(for: setup, recommendedModelReady: isReady(model),
                                                modelManager: modelManager)
            isDecidingRoute = false
            if case .apple(let code, _) = route {
                appleSetup.start(languageCode: code, modelManager: modelManager, onFallback: startRecommendedDownload)
                startDownloadBehindApple(OnboardingConfirmDownload.decide(route: route, recommendedModel: model))
            } else {
                startTodaysRoute(model)
            }
        }
    }

    /// Apple's route (#1057): Parakeet downloads behind Apple's model when it is the
    /// recommendation, with the Parakeet handoff marked and a popup that says the user can
    /// already dictate. Any other recommendation (Whisper Small on a 4 GB iPhone 12):
    /// nothing downloads, no marker, no popup. Apple stays the engine either way: the
    /// download's completion records the model as `activeModel` as it always did, but the
    /// engine choice stays Apple (`ensureEngineReady` resolves Apple first).
    private func startDownloadBehindApple(_ download: OnboardingConfirmDownload) {
        if download.marksParakeetHandoff, let model = download.model {
            // An offer, answered on the last step (#1057, design v3); the download starts now.
            ParakeetHandoff.markOffered(model: model, in: AppGroup.defaults)
        } else {
            ParakeetHandoff.cancel(in: AppGroup.defaults)
        }
        PersistentLog.log(.diagnosticProbe(component: "AppleEngine", instanceID: "app", action: "onboardingDownload",
                                           details: "plan=\(download) handoff=\(download.marksParakeetHandoff)"))
        if let model = download.model, startDownloadIfNeeded(model) {
            keepOpenWarningBehindApple = true
            keepOpenWarningModel = model
        } else {
            advance()
        }
    }

    /// Today's route: the recommended model's download, and the keep-open popup while its
    /// bytes transfer.
    private func startTodaysRoute(_ model: String) {
        ParakeetHandoff.cancel(in: AppGroup.defaults)
        if startDownloadIfNeeded(model) {
            // The download is already running; the popup only asks the user to stay. Its
            // button moves on (`keepOpenWarning`), so the flow continues as before.
            keepOpenWarningModel = model
        } else {
            advance()
        }
    }

    /// The fallback when Apple's install fails (#1057): the recommended model's download,
    /// started where the user is, without the popup. The preparation step shows it.
    private func startRecommendedDownload() {
        PersistentLog.log(.diagnosticProbe(component: "AppleEngine", instanceID: "app", action: "onboardingFallback",
                                           details: "model=\(onboardingModel) step=\(step.rawValue)"))
        startDownloadIfNeeded(onboardingModel)
    }

    /// After a kill past the language step, the Apple route's install starts again if it
    /// had not finished (#1057). Nothing for today's route, or before the language step.
    private func resumeAppleRouteIfNeeded() {
        guard step.position > OnboardingStep.language.position else { return }
        appleSetup.resume(modelManager: modelManager, onFallback: startRecommendedDownload)
    }

    /// Starts the download of `identifier` unless it is already ready or already moving.
    ///
    /// WHY THE GUARD: this screen can be confirmed again after a relaunch, and by then the
    /// launch adoption (#449) may already be driving the transfer from this same manager.
    /// A second `downloadModel` would join the transfer but run its own compile after it.
    ///
    /// - Returns: whether bytes are now being transferred: false when nothing was started,
    ///   and false for a model whose files are already on disk (`.ready`), where only the
    ///   compile is left. That is the case the keep-open popup is about.
    @discardableResult
    private func startDownloadIfNeeded(_ identifier: String) -> Bool {
        guard !isReady(identifier) else { return false }
        let transfersBytes: Bool
        switch modelManager.modelStates[identifier] {
        case .downloading, .prewarming:
            return false
        case .ready:
            transfersBytes = false
        case .notDownloaded, .error, nil:
            transfersBytes = true
        }
        Task {
            // Failures are recorded on the model's state by `downloadModel` itself, and
            // the preparation page shows them with a retry. Nothing to do here.
            try? await modelManager.downloadModel(identifier)
        }
        return transfersBytes
    }

    // MARK: - Keep-open warning

    /// The popup raised when the language screen starts a download (decided 2026-10-09).
    ///
    /// WHY A POPUP AND WHY HERE: the background `URLSession` survives the user leaving
    /// (#449), but iOS throttles it hard. Measured on device: about 6.5 MB/s with Dictus in
    /// front, about 0.2 MB/s once it is in the background. Users start the download and go
    /// to another app; a line of text on a page is not read, a popup at the moment the
    /// download starts is. It does not block anything: the download is already running,
    /// and its one button continues the flow.
    ///
    /// WHY "EXCEPT TO TURN ON THE KEYBOARD": the very next step sends the user to Settings.
    /// The copy must not contradict it.
    private var keepOpenWarning: Binding<Bool> {
        Binding(
            get: { keepOpenWarningModel != nil },
            set: { isPresented in
                guard !isPresented, keepOpenWarningModel != nil else { return }
                keepOpenWarningModel = nil
                keepOpenWarningBehindApple = false
                advance()
            }
        )
    }

    /// The popup's title. Apple's route (#1057): the user dictates with Apple's model
    /// already, so the title says that rather than asking them to keep Dictus open.
    private var keepOpenWarningTitle: Text {
        if keepOpenWarningBehindApple {
            return Text("You can already dictate",
                        comment: "Onboarding popup title on Apple's route (#1057): Apple's model dictates now while Parakeet downloads.")
        }
        return Text("Keep Dictus open")
    }

    /// The popup's message, with the real size of the model being downloaded.
    private var keepOpenWarningMessage: Text {
        // Apple's route (#1057): Parakeet downloads behind Apple's model; staying in Dictus
        // still speeds it up, because iOS throttles a backgrounded transfer.
        if keepOpenWarningBehindApple, let identifier = keepOpenWarningModel,
           let size = ModelInfo.forIdentifier(identifier)?.sizeLabel {
            return Text("Dictus is downloading Parakeet (\(size)), more accurate, in the background. It goes faster if Dictus stays open.",
                        comment: "Onboarding popup message on Apple's route (#1057), under the title « You can already dictate ». The argument is Parakeet's size (~483 MB).")
        }
        if let identifier = keepOpenWarningModel, let size = ModelInfo.forIdentifier(identifier)?.sizeLabel {
            return Text("The model (\(size)) is downloading now. It continues if you leave the app, but iOS slows it down a lot. To have it ready sooner, stay in Dictus, except to turn on the keyboard in Settings.")
        }
        return Text("The model is downloading now. It continues if you leave the app, but iOS slows it down a lot. To have it ready sooner, stay in Dictus, except to turn on the keyboard in Settings.")
    }

    /// Leaves the first dictation, whether it succeeded or was skipped, for the next step:
    /// how to stop Dictus (#681), then the completion screen (#675).
    ///
    /// WHY reset the coordinator here:
    /// If the user dictated during the first dictation, the DictationCoordinator holds the
    /// last transcription in `lastResult`. Without clearing it, HomeView displays a "last
    /// transcription card" as soon as the user lands on the main screen, which is not the
    /// expected fresh Home state.
    private func leaveFirstDictation() {
        coordinator.lastResult = nil
        coordinator.resetStatus()
        advance()
    }

    private func finish() {
        // Reset to the first step on completion so a future onboarding reset starts
        // cleanly from the welcome screen instead of resuming here.
        OnboardingStep.save(.welcome)
        SmartModePick.endOnboardingRun()
        isComplete = true
    }
}
