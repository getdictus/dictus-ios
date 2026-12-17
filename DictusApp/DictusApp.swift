// DictusApp/DictusApp.swift
import SwiftUI
import StoreKit
import Combine
import DictusCore
import FluidAudio

// MARK: - AppDelegate (sourceApplication diagnostic)
// Temporary diagnostic: UIApplicationDelegateAdaptor captures sourceApplication
// from the legacy application(_:open:options:) callback, which SwiftUI's onOpenURL
// does not expose. This lets us empirically confirm that sourceApplication returns nil
// for cross-team apps (e.g., WhatsApp opening DictusApp via dictus:// URL).
class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ app: UIApplication, open url: URL,
                     options: [UIApplication.OpenURLOptionsKey: Any] = [:]) -> Bool {
        let source = options[.sourceApplication] as? String
        PersistentLog.log(.diagnosticProbe(
            component: "sourceApp", instanceID: "0",
            action: "delegateSourceApp",
            details: "source=\(source ?? "nil") url=\(url.absoluteString)"
        ))
        // Return false so SwiftUI onOpenURL still handles the URL
        return false
    }

    /// Reconnects the app to model transfers that outlived the previous process
    /// (issue #449).
    ///
    /// WHY HERE AND NOWHERE ELSE: recreating the background `URLSession` with its stable
    /// identifier is what makes the system hand back the tasks it kept running, and it
    /// has to happen before anything can ask for a download — otherwise a second copy of
    /// a live transfer is exactly what starts. This is also the earliest callback that
    /// exists on every launch, including the ones iOS makes in the background purely to
    /// deliver those transfers' events.
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        BackgroundModelDownloadService.shared.restore()
        // Each learned-words commit holds a file lock in the App Group for about a
        // millisecond, and iOS kills an app suspended while holding one (0xdead10cc). The
        // background task covers that millisecond; DictusCore cannot ask for it itself,
        // since the keyboard extension links it too (#1293).
        // No expiration handler: the task ends a millisecond later, with the commit, and an
        // `.invalid` answer (no background time left) keeps the change in memory instead.
        // Read here, on the main actor; both calls below are documented as safe off it.
        UserDictionary.shared.useBackgroundAssertion { [application] name in
            let task = application.beginBackgroundTask(withName: name, expirationHandler: nil)
            guard task != .invalid else { return nil }
            return { application.endBackgroundTask(task) }
        }
        // A hint at the launch kind, one main-loop turn from now (#707). `background` alone
        // does not settle it: see `appLaunchState`.
        DispatchQueue.main.async {
            PersistentLog.log(.appLaunchState(state: Self.applicationStateName))
        }
        return true
    }

    /// `UIApplication.applicationState` as the log spells it.
    private static var applicationStateName: String {
        switch UIApplication.shared.applicationState {
        case .active: return "active"
        case .inactive: return "inactive"
        case .background: return "background"
        @unknown default: return "unknown"
        }
    }

    /// iOS relaunched (or resumed) the app to deliver background transfer events.
    ///
    /// The handler must be called once the session says it has no more events, and on the
    /// main thread — that is what lets the system snapshot the UI and suspend the process
    /// again. `BackgroundModelDownloadService` holds it until
    /// `urlSessionDidFinishEvents(forBackgroundURLSession:)` fires.
    func application(
        _ application: UIApplication,
        handleEventsForBackgroundURLSession identifier: String,
        completionHandler: @escaping () -> Void
    ) {
        // First, and for any identifier: two launches in #707's second capture logged
        // `appLaunched` and never became active, and nothing in the log could say whether
        // iOS had made them to deliver this session's events or the user had.
        PersistentLog.log(.appBackgroundSessionEvents(identifier: identifier))
        guard identifier == BackgroundModelDownloadService.sessionIdentifier else {
            completionHandler()
            return
        }
        let box = BackgroundEventsHandlerBox(completionHandler)
        BackgroundModelDownloadService.shared.setBackgroundCompletionHandler { box.call() }
    }

    /// Installs `DictusSceneDelegate` so the launch URL can be read at scene connection.
    ///
    /// WHY here rather than in Info.plist: the app has no `UISceneConfigurations` entry,
    /// and UIKit asks the app delegate first. Returning a configuration with our delegate
    /// class is the least invasive way to get `UIScene.ConnectionOptions` — the only API
    /// that exposes the launch URL before SwiftUI evaluates its first body (issue #264).
    func application(
        _ application: UIApplication,
        configurationForConnecting connectingSceneSession: UISceneSession,
        options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(
            name: nil,
            sessionRole: connectingSceneSession.role
        )
        configuration.delegateClass = DictusSceneDelegate.self
        return configuration
    }
}

/// Carries UIKit's background-session completion handler across one queue hop.
///
/// WHY a box: `application(_:handleEventsForBackgroundURLSession:completionHandler:)`
/// hands over a plain, non-`Sendable` closure, and it has to reach the download
/// service's serial queue and come back to the main thread to be called.
/// `@unchecked` is honest here because exactly one place ever calls it —
/// `BackgroundModelDownloadService.drainBackgroundEventsIfNeeded`, on the main queue,
/// once, after the session reports it has no more events to deliver.
private final class BackgroundEventsHandlerBox: @unchecked Sendable {
    private let handler: () -> Void

    init(_ handler: @escaping () -> Void) {
        self.handler = handler
    }

    func call() {
        handler()
    }
}

@main
struct DictusApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var coordinator = DictationCoordinator.shared
    @StateObject private var proStatus: ProStatusManager
    @StateObject private var subscriptionManager: SubscriptionManager

    /// Raises the reverse trial's announcement and its end-of-trial paywall (#593).
    @StateObject private var trialCoordinator: ProTrialCoordinator

    /// The saved dictations (#70). A `StateObject` on the singleton, like the
    /// coordinator above: the object outlives every view, and this is what publishes
    /// it to the screens that read it.
    @StateObject private var history = TranscriptionHistoryStore.shared

    /// Onboarding completion flag, as last read from the App Group. Nil while it cannot be
    /// read: before the first unlock after a boot (#868).
    ///
    /// WHY NOT `@AppStorage`: it read the flag once, at launch, and a process iOS started
    /// before the first unlock read it empty, showed onboarding to a user who had finished
    /// it, and kept that for its whole life. This is read again when protected data becomes
    /// available, at every activation and before a `dictate` URL is routed
    /// (`refreshOnboardingFlag`), and written through `onboardingCompletedBinding`.
    @State private var hasCompletedOnboarding: Bool?

    /// Whether the App Group can be read, for every launch decision that depends on it.
    private static let protectedData = SystemProtectedData()

    /// The App Group writes and reads of the launch, run once the App Group reads can be
    /// trusted (#868): in `init` on an ordinary launch, later on a launch iOS made at boot,
    /// never in a process whose view stays stale.
    private static let appGroupLaunchWork = ProtectedDataLaunchWork(
        isReady: { DictusApp.appGroupRead().state == .trusted },
        work: { DictusApp.runAppGroupLaunchWork() }
    )

    /// The App Group preferences file, read directly, and what it says about this
    /// process's `UserDefaults` view (#868). Not read at all before first unlock.
    private static func appGroupRead() -> (state: AppGroupReadState, file: [String: Any]?) {
        let file = protectedData.isProtectedDataAvailable
            ? AppGroupReadCheck.fileValues(at: ProtectedDataProbe.appGroupPreferencesURL)
            : nil
        let state = AppGroupReadCheck.state(of: AppGroup.defaults, protectedData: protectedData, fileValues: file)
        return (state, file)
    }

    /// A stale view takes the user's settings from the file, as in-memory fallbacks, and
    /// says so in the log (#868). Writes nothing: see `AppGroupReadCheck.settingsFallback`.
    private static func adoptFileSettingsIfStale(_ read: (state: AppGroupReadState, file: [String: Any]?), trigger: String) {
        guard case .stale(let missingKeys) = read.state else { return }
        let fallback = AppGroupReadCheck.settingsFallback(from: read.file)
        AppGroup.defaults.register(defaults: fallback)
        PersistentLog.log(.diagnosticProbe(
            component: "AppGroup",
            instanceID: "0",
            action: "appGroupStale",
            details: "trigger=\(trigger) missing=\(missingKeys.joined(separator: ",")) adopted=\(fallback.count)"
        ))
    }

    init() {
        // FluidAudio never downloads on its own (#558). Before anything else in the
        // process can reach the SDK.
        //
        // WHY: its loaders fetch any file they find missing from HuggingFace, in the
        // middle of a load, with no progress and no cancellation, and on a failed load
        // they wipe the cache and download it again. That is the behaviour #252 removed
        // from the dictation path, and FluidAudio 0.15 made it reachable again: Parakeet
        // v3 now loads `JointDecisionv3.mlmodelc`, which no install made on 0.12 holds.
        // With this flag the SDK refuses instead, and downloading stays
        // `ModelRepoDownloader`'s job, where the model card shows progress. It is a
        // static on the SDK, so setting it once covers every engine and every load path.
        ModelHub.offlineMode = true

        PersistentLog.source = "APP"
        InFlightModelWork.shared.observeMemoryWarnings()
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        // Whether this launch happened before the first unlock after a boot (#868). Its
        // diagnostic writes a test key, so it waits for protected data like every other
        // App Group write of the launch; `catchUpOnProtectedData` runs it then.
        // A stale view (`AppGroupReadCheck`) reports `appGroup=stale` and runs no diagnostic.
        let protectedDataAvailable = Self.protectedData.isProtectedDataAvailable
        let activePrewarm = ProcessInfo.processInfo.environment["ActivePrewarm"] == "1"
        let launchRead = Self.appGroupRead()
        let diagnostic = launchRead.state == .trusted ? AppGroupDiagnostic.run() : nil
        let appGroup: String
        switch launchRead.state {
        case .protected: appGroup = "deferred"
        case .stale: appGroup = "stale"
        case .trusted: appGroup = diagnostic?.isHealthy == true ? "healthy" : "unhealthy"
        }
        PersistentLog.log(.appLaunched(
            version: version,
            protectedData: protectedDataAvailable,
            activePrewarm: activePrewarm,
            appGroup: appGroup
        ))
        PersistentLog.launchSummary.value =
            "protectedData=\(protectedDataAvailable) activePrewarm=\(activePrewarm) appGroup=\(appGroup)"
        DictusLogger.app.info("AppGroup diagnostic: \(appGroup, privacy: .public)")
        Self.adoptFileSettingsIfStale(launchRead, trigger: "appLaunch")

        // Complete a Parakeet cache the 0.15 loader cannot use, before the coordinator's
        // launch preload can reach it (#558): layer 0 moves a 0.12 cache into the folder 0.15
        // reads. A no-op on a complete cache and on a device that never downloaded Parakeet.
        // What is still missing (the new joint, on a pre-1.9.0 cache, since the app bundle no
        // longer carries it, #769) is fetched later by `ModelManager` (layer 1), with progress
        // on the card.
        ParakeetCacheRepair.restoreFromBundleIfNeeded(context: "appLaunch")

        // A process that has just started cannot have a model load in flight (#428).
        //
        // `modelLoadState` lives in the App Group and nothing ever cleared it, so a
        // compile interrupted by a force-quit or a jetsam left "loading" behind for
        // good. The keyboard reads that value and answers a mic tap by opening Dictus
        // with `intent=prepare`, which makes `MainTabView` replace the tab bar with the
        // preparation screen — no Settings, no model list, no way to pick something
        // else. One dead compile locked the app out of itself on every later launch.
        //
        // WHY here, above everything: this must run before any reader.
        //
        // The reader that could plausibly beat it is `DictationCoordinator.shared`, and
        // it cannot. `@StateObject`'s initializer takes its value as an
        // `@autoclosure @escaping` closure, so `DictationCoordinator.shared` is not
        // built when this struct is initialized at all — SwiftUI calls that closure the
        // first time it needs the object, which is during the first `body` evaluation,
        // after `init()` has returned. (An earlier version of this comment said it was
        // built as a stored-property default before the body ran. The conclusion was
        // right and the reason was wrong, which is worse than saying nothing: the next
        // person checks the reason.)
        //
        // The coordinator's own preload then writes "loading" from a main-actor `Task`,
        // later still, and that write is the honest one — that load really is in flight.
        if ModelLoadState.clearStaleLoadingState(in: AppGroup.defaults) {
            // Two lines on purpose, and neither is redundant.
            //
            // The transition line keeps the `modelLoadStateChanged` grep complete: a
            // reader following the state across a session must not find a gap where a
            // correction happened. The probe carries the model identifier, which the
            // transition event has no field for and which is the first thing anyone
            // debugging this will want.
            //
            // WHY it matters that this logs at all: a stuck load is otherwise INVISIBLE
            // across relaunches. `setModelLoadState` returns without logging when the
            // persisted value already matches what it is being asked to write, so a
            // process that starts on a stale "loading" and writes "loading" again says
            // nothing. Measured on the maintainer's device: six consecutive launches
            // with an `appLaunched` line and not one `modelLoadStateChanged` after it.
            // From this build on, the correction is on the record, and the `.loading`
            // that follows it is a real transition that logs like any other.
            let stuckModel = AppGroup.defaults.string(forKey: SharedKeys.activeModel) ?? "unknown"
            PersistentLog.log(.modelLoadStateChanged(
                from: ModelLoadState.loading.rawValue,
                to: ModelLoadState.idle.rawValue,
                reason: "stale-loading-cleared-at-launch"
            ))
            PersistentLog.log(.diagnosticProbe(
                component: "ModelPreload",
                instanceID: stuckModel,
                action: "staleLoadingCleared",
                details: "from=loading to=idle trigger=appLaunch"
            ))
        }

        // Clean up any Live Activities left over from a previous app session.
        // WHY in init: If the app crashed or was force-quit, the Dynamic Island
        // keeps showing stale data for up to 8 hours. Cleaning up here ensures
        // a fresh start.
        LiveActivityManager.shared.cleanupStaleActivities()

        // On an ordinary launch the App Group work runs here, in `init`, as it always did.
        // Before the first unlock it waits for `catchUpOnProtectedData` (#868).
        Self.appGroupLaunchWork.runIfAvailable()
        _hasCompletedOnboarding = State(initialValue: AppLaunchDefaults.onboardingCompleted(
            in: AppGroup.defaults,
            protectedData: Self.protectedData,
            fileValues: launchRead.file
        ))

        // Initialize Pro subscription management.
        // WHY explicit _proStatus / _subscriptionManager initialization:
        // SubscriptionManager depends on ProStatusManager (it writes Pro status
        // to App Group). We need to create proStatus first, pass it to
        // SubscriptionManager, then wrap both in StateObject.
        let proStatus = ProStatusManager()
        // The Keychain decides whether a trial was ever granted, and the App Group only
        // mirrors it (#593). Reconciled here, before any view can ask whether a trial
        // may start, so a reinstall finds its old trial instead of a fresh one.
        proStatus.reconcileTrial()
        _proStatus = StateObject(wrappedValue: proStatus)
        // No StoreKit call at launch under the unit-test host: see `isUnitTestHost`.
        _subscriptionManager = StateObject(wrappedValue: SubscriptionManager(
            proStatus: proStatus,
            listensForUpdates: !Self.isUnitTestHost,
            scansAtLaunch: !Self.isUnitTestHost
        ))
        _trialCoordinator = StateObject(wrappedValue: ProTrialCoordinator(proStatus: proStatus))

        // Warm up the polish engine for the current target language (#141).
        // No-op when the toggle is off or when the engine has nothing to warm.
        PolishCoordinator.shared.prewarm()

        // Listen for voice notes shared to Dictus (#620), and pick up any the share
        // extension dropped while this process was not running.
        VoiceNoteProcessor.shared.start()
    }

    /// The launch's App Group reads and writes, which an empty read before the first
    /// unlock would turn into defaults written over the user's settings (#868). Runs once
    /// per process, through `appGroupLaunchWork`.
    private static func runAppGroupLaunchWork() {
        // A model load or decode the previous process never finished (#1247). Before any
        // model is loaded here, and once the log can be written.
        InFlightModelWork.shared.reportInterrupted()

        // What's new's key (#685, #974), before `MainTabView` asks whether it is due. A
        // launch that has not completed onboarding is a new install: recorded as up to date
        // now, so its onboarding is never followed by What's new. An existing user's first
        // launch of an update is left due, and recorded once the notes are on screen. A
        // version without release notes has nothing to show, and is recorded now.
        WhatsNew.recordLaunch(hasNotes: ReleaseNotes.current() != nil)

        // Retire App Group keys nothing reads any more (#361 removed the #357 probe's
        // arming flag, #888 the « open on 123 » setting). A device where one was set
        // carries a value for a key that no longer exists in code, and this is the
        // only process that owns hygiene over shared state.
        SharedKeys.clearRetiredKeys()

        // Read n-gram diagnostic written by keyboard extension
        if let ngramDiag = AppGroup.defaults.string(forKey: "ngramDiagnostic") {
            DictusLogger.app.info("ngramDiagnostic: \(ngramDiag, privacy: .public)")
        }

        // `language = "fr"` and `liveActivityEnabled = true` when missing, so the
        // transcription service and the Live Activity read a stored value.
        AppLaunchDefaults.writeMissingDefaults(
            to: AppGroup.defaults,
            protectedData: protectedData,
            fileValues: appGroupRead().file
        )

        // Freeze the layout an updating install is already typing on, before anything can
        // change the active language (#272). The migration is idempotent and also runs from
        // the first layout read in either process — the keyboard extension can run before
        // this app is ever launched again — so this call is only about doing it as early as
        // possible on the app side.
        KeyboardLayoutPreference.migrateToPerLanguageLayoutsIfNeeded()
    }

    /// Run the launch work a boot launch deferred, and read the onboarding flag again
    /// (#868). Called when protected data becomes available and at every activation.
    private func catchUpOnProtectedData(trigger: String) {
        Self.adoptFileSettingsIfStale(Self.appGroupRead(), trigger: trigger)
        if Self.appGroupLaunchWork.runIfAvailable() {
            let result = AppGroupDiagnostic.run()
            PersistentLog.log(.diagnosticProbe(
                component: "AppGroupDiagnostic",
                instanceID: "0",
                action: "deferredLaunchWorkRan",
                details: "trigger=\(trigger) healthy=\(result.isHealthy)"
            ))
        }
        refreshOnboardingFlag()
        Self.recordDistribution()
        #if DEBUG
        Self.applyKeyboardDebugArgument("DictusDebugSpatialAutocorrect") { KeyboardFeatureSettings().spatialAutocorrect = $0 }
        Self.applyKeyboardDebugArgument("DictusDebugBilingualAutocorrect") { KeyboardFeatureSettings().bilingualAutocorrect = $0 }
        Self.applyKeyboardDebugArgument("DictusDebugPasteTranscription") { KeyboardFeatureSettings().pasteTranscription = $0 }
        Self.applyKeyboardDebugArgument("DictusDebugSpokenNumbers") { KeyboardFeatureSettings().spokenNumbersToDigits = $0 }
        Self.applyKeyboardDebugArgument("DictusDebugAppleDictionary") { KeyboardFeatureSettings().appleDictionary = $0 }
        Self.applyKeyboardDebugArgument("DictusDebugEnglishCapitalI") { KeyboardFeatureSettings().englishCapitalI = $0 }
        Self.applyKeyboardDebugArgument("DictusDebugEnglishContractions") { KeyboardFeatureSettings().englishContractions = $0 }
        Self.applyKeyboardDebugArgument("DictusDebugRetroactiveCorrection") { KeyboardFeatureSettings().retroactiveCorrection = $0 }
        Self.applyKeyboardDebugArgument("DictusDebugTrackpadOwnFinger") { KeyboardFeatureSettings().trackpadOwnFinger = $0 }
        Self.applyKeyboardDebugArgument("DictusDebugSimultaneousTaps") { KeyboardFeatureSettings().simultaneousTaps = $0 }
        Self.applyKeyboardDebugArgument("DictusDebugFrenchEverydayWords") { KeyboardFeatureSettings().frenchEverydayWords = $0 }
        Self.applyKeyboardDebugArgument("DictusDebugIPadLayout") { KeyboardFeatureSettings().iPadLayout = $0 }
        Self.applyKeyboardDebugArgument("DictusDebugDuoKeyPlane") { KeyboardFeatureSettings().duoKeyPlane = $0 }
        Self.applyKeyboardDebugArgument("DictusDebugDuoGridHeights") { KeyboardFeatureSettings().duoGridHeights = $0 }
        Self.applyKeyboardDebugArgument("DictusDebugDictationStats") { KeyboardFeatureSettings().dictationStats = $0 }
        Self.applyKeyboardDebugArgument("DictusDebugForcePro") { PremiumFlags.debugProEntitlementForced = $0 }
        Self.applyKeyboardDebugArgument("DictusDebugSeedDictationStats") { if $0 { Self.dictationStatsSeedWork.runIfAvailable() } }
        Self.applyAdaptiveTouchArguments()
        DictationCoordinator.shared.applyInjectedFailureArgument()
        #endif
    }

    /// Tells the keyboard where this app was installed from (#948). The keyboard cannot
    /// read it itself (`AppDistribution`), and it decides whether an Experiments switch acts
    /// there. A constant write, skipped when the value is already stored, and only once
    /// protected data is available: a write into a store that reads empty before the first
    /// unlock is what #868 is about.
    private static func recordDistribution() {
        guard protectedData.isProtectedDataAvailable else { return }
        AppDistribution.record()
    }

    #if DEBUG
    /// `-<argument> YES` (or `NO`) on the launch line turns one of the keyboard's
    /// Experiments on or off, for a scripted test of a Debug build:
    /// `xcrun devicectl device process launch --device <id> com.pivi.dictus -DictusDebugSpatialAutocorrect YES`
    /// (`xcrun simctl launch <udid> com.pivi.dictus -DictusDebugSpatialAutocorrect YES` on a simulator).
    ///
    /// - `DictusDebugSpatialAutocorrect`: the spatial decoder (#1011);
    /// - `DictusDebugBilingualAutocorrect`: the bilingual check (#1015);
    /// - `DictusDebugPasteTranscription`: the paste pill (#881);
    /// - `DictusDebugAppleDictionary`: Apple's dictionary in English (#1102).
    /// - `DictusDebugEnglishCapitalI`: the English pronoun's capital (#1103).
    /// - `DictusDebugEnglishContractions`: English contractions from the word pairs (#1104).
    /// - `DictusDebugRetroactiveCorrection`: the next word corrects the word before it (#980).
    /// - `DictusDebugTrackpadOwnFinger`: the trackpad follows only its own finger (#950).
    /// - `DictusDebugSimultaneousTaps`: fingers landing together each type their letter (#1089).
    /// - `DictusDebugIPadLayout`: the « iPad keyboard » switch (#1178), acting on an iPad only.
    /// - `DictusDebugSpokenNumbers`: dictated numbers in digits (#1068), read by this app.
    /// - `DictusDebugDuoKeyPlane`: the iPhone Duo's key plane (#1157).
    /// - `DictusDebugDuoGridHeights`: the iPhone Duo's grid heights (#1158).
    /// - `DictusDebugDictationStats`: the dictation stats on Home (#728);
    /// - `DictusDebugForcePro`: Settings' forced Pro entitlement (#460), for the stats screen;
    /// - `DictusDebugSeedDictationStats`: `YES` replaces the dictation tally with 21 made-up
    ///   days and, when the History is entitled and empty, adds a few dictations to it
    ///   (`seedDictationStats`). Overwrites the real counts: Debug only, for screenshots.
    ///
    /// It writes the Experiments page's own switch (`KeyboardFeatureSettings`), so the page
    /// shows what the argument set and the keyboard reads it at its next appearance, like a
    /// tap on the switch. WHY keep an argument at all: a script reaches the switch without
    /// driving the Experiments page. Written with the launch's other App Group writes, once
    /// protected data is available.
    /// The seed below, once per process: the arguments are applied again at every activation,
    /// and a second replacement would drop what was dictated since the launch.
    private static let dictationStatsSeedWork = ProtectedDataLaunchWork(
        isReady: { DictusApp.appGroupRead().state == .trusted },
        work: { DictusApp.seedDictationStats() }
    )

    /// The seeded history behind #728's screenshots. The tally is replaced whole; the
    /// History only filled when it is empty, so relaunching with the argument does not
    /// stack copies, and only when entitled, since `append` refuses otherwise. Saved as
    /// automatic detection and unmeasured, like a record from before #728's measure: the
    /// stats screen must find French and English in the texts, and leave the last one out
    /// as too short to classify.
    ///
    /// Run through `dictationStatsSeedWork`, never directly.
    private static func seedDictationStats() {
        let now = Date()
        DictationTally.replaceForDebug(DictationStats.debugSeedDays(now: now, calendar: .current))
        let history = TranscriptionHistoryStore.shared
        guard history.isEmpty, HistoryAvailability.isEntitled else { return }
        let samples = [
            "Bonjour à tous, la réunion de demain est décalée à quinze heures, pensez à apporter vos notes.",
            "Penser à acheter du pain, des tomates et du fromage en rentrant ce soir.",
            "Thanks for the update, I will review the draft tonight and send my comments tomorrow morning.",
            "Je serai en retard de dix minutes, commencez sans moi.",
            "Can we move our call to Thursday afternoon?",
            "Oui, merci !"
        ]
        for (index, sample) in samples.enumerated() {
            history.append(TranscriptionRecord(text: sample, language: TranscriptionRecord.autoDetectedCode,
                                               durationSeconds: 6,
                                               createdAt: now.addingTimeInterval(-Double(index) * 3_600),
                                               sttProvider: SpeechEngine.parakeet.rawValue))
        }
    }

    private static func applyKeyboardDebugArgument(_ argument: String, write: (Bool) -> Void) {
        guard ProcessInfo.processInfo.arguments.contains("-\(argument)") else { return }
        write(UserDefaults.standard.bool(forKey: argument))
    }

    /// `-DictusDebugAdaptiveTouch YES` (or `NO`) turns Adaptive touch on or off (#1014): the
    /// keyboard learns where this user lands on each key, for the spatial decoder, which
    /// must be on too. It writes the Experiments page's own switch
    /// (`SharedKeys.keyboardAdaptiveTouch`), like the decoder's argument.
    /// `-DictusDebugAdaptiveTouchReset YES` forgets what it learned, as the page's reset
    /// and Reset learned words do.
    private static func applyAdaptiveTouchArguments() {
        let arguments = ProcessInfo.processInfo.arguments
        let toggle = "DictusDebugAdaptiveTouch"
        if arguments.contains("-\(toggle)") {
            KeyboardFeatureSettings().adaptiveTouch = UserDefaults.standard.bool(forKey: toggle)
        }
        let reset = "DictusDebugAdaptiveTouchReset"
        if arguments.contains("-\(reset)"), UserDefaults.standard.bool(forKey: reset) {
            AdaptiveTouchStore.requestReset()
        }
    }
    #endif

    /// Read the onboarding flag from the App Group again: from the file when this
    /// process's view of it is stale (#868).
    ///
    /// - Returns: whether onboarding is done, as far as this process can tell.
    @discardableResult
    private func refreshOnboardingFlag() -> Bool {
        let stored = AppLaunchDefaults.onboardingCompleted(
            in: AppGroup.defaults,
            protectedData: Self.protectedData,
            fileValues: Self.appGroupRead().file
        )
        if let stored, stored != hasCompletedOnboarding {
            hasCompletedOnboarding = stored
        }
        return stored ?? hasCompletedOnboarding ?? false
    }

    /// What `OnboardingView` sets once onboarding is done: the App Group first, so the
    /// keyboard and the next read agree, then this process's copy.
    private var onboardingCompletedBinding: Binding<Bool> {
        Binding(
            get: { hasCompletedOnboarding == true },
            set: { completed in
                AppGroup.defaults.set(completed, forKey: SharedKeys.hasCompletedOnboarding)
                hasCompletedOnboarding = completed
            }
        )
    }

    /// Whether XCTest launched this process to host the unit tests. XCTest sets this
    /// variable only in a process it hosts, so it is never set in Debug, TestFlight or
    /// App Store launches.
    ///
    /// WHY the app's own subscription manager makes no StoreKit call then: StoreKit binds
    /// a process to its environment at its first call. Made at launch, before the test's
    /// `SKTestSession` exists, that call binds the process to Sandbox on a freshly erased
    /// simulator, for the life of the process, and the StoreKit test then reads nothing.
    static let isUnitTestHost = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil

    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            MainTabView()
                .environmentObject(coordinator)
                .environmentObject(proStatus)
                .environmentObject(subscriptionManager)
                .environmentObject(history)
                .environmentObject(trialCoordinator)
                .onOpenURL { url in
                    handleIncomingURL(url)
                }
                // Every entitlement refresh (StoreKit's launch scan, the return to the
                // foreground, a purchase, an expiry, the debug override) re-checks the
                // Home Screen icon, so Pro ending brings Dictus blue back (#1239).
                // `@Published` emits on each assignment, equal or not, and the switcher
                // calls iOS only when the icon has to change.
                .onReceive(proStatus.$isProActive.combineLatest(proStatus.$hasResolvedEntitlements)) { _, resolved in
                    AppIconSwitcher.entitlementRefreshed(entitlementsResolved: resolved)
                }
                .onReceive(NotificationCenter.default.publisher(
                    for: UIApplication.protectedDataDidBecomeAvailableNotification
                )) { _ in
                    PersistentLog.log(.diagnosticProbe(
                        component: "ProtectedData",
                        instanceID: "0",
                        action: "becameAvailable",
                        details: ""
                    ))
                    catchUpOnProtectedData(trigger: "protectedDataDidBecomeAvailable")
                }
                .onChange(of: scenePhase) { phase in
                    // #281 probe: publish the phase before anything else in this
                    // closure, so the keyboard extension reads a value that is at
                    // worst microseconds behind the transition it describes. It is
                    // written from the same callback that logs the lifecycle line
                    // below, which is what lets the two be compared at all.
                    AppScenePhaseProbe.record(phase.sceneMarker)

                    switch phase {
                    case .active:
                        PersistentLog.log(.appDidBecomeActive)
                        // #1056: another process may have written History while this
                        // app was closed or suspended; this copy is from before that.
                        TranscriptionHistoryStore.shared.reloadFromDisk()
                        catchUpOnProtectedData(trigger: "didBecomeActive")
                        // A purchase made outside the app while it was in the
                        // background unlocks Pro on return (#900).
                        if !Self.isUnitTestHost {
                            Task { await subscriptionManager.refreshEntitlements() }
                        }
                        // #620's cold path: a voice note shared while the app was not
                        // running starts now, with the list on screen.
                        VoiceNoteProcessor.shared.appBecameActive()
                        // Drop polish journal entries past 7 days (#946). The keyboard
                        // writes most of them and only ever appends, so without this they
                        // stay until the app happens to record a polish event itself.
                        // Off the main actor: the file coordinator blocks its thread.
                        Task.detached(priority: .utility) { PolishEventStore.pruneOldEntries() }
                    case .inactive:
                        PersistentLog.log(.appWillResignActive)
                    case .background:
                        PersistentLog.log(.appDidEnterBackground)
                        // The voice note screen lasts one activation (#620).
                        VoiceNoteProcessor.shared.appWentToBackground()

                        // A cold start parked waiting for `.active` gets its last
                        // chance here (#311), because `.active` is not coming — the
                        // user swiped back before the app settled. Called from this
                        // handler rather than from a `didEnterBackground` observer of
                        // its own so the recovery and the `appDidEnterBackground` line
                        // the regression grep pivots on come from one event and cannot
                        // drift apart.
                        let resumedColdStart = coordinator.resolvePendingColdStartOnBackground()

                        // Exhaustive by construction (#267): a status added later
                        // cannot be left out of this list and silently clear the
                        // cold-start flag mid-dictation.
                        //
                        // A cold start resumed one line above counts as recording even
                        // though `status` has not moved yet — it starts inside a Task.
                        // Without the first clause, the two decisions below would clear
                        // `coldStartActive` out from under it (killing the keyboard's
                        // 15 s watchdog grace) and race a standby activity against the
                        // recording one, both of which the comments below already warn
                        // against for the healthy cold start.
                        let isRecordingActive = resumedColdStart
                            || DictationSessionLivenessPolicy.isActive(coordinator.status)

                        // Only clear cold start state if NOT recording.
                        // During cold start, the app transitions to background while recording
                        // continues. Clearing the flag here kills the keyboard's watchdog grace period
                        // and freezes the keyboard UI. The flag is cleared later in
                        // DictationCoordinator.cleanupRecordingKeys() when the recording finishes.
                        if !isRecordingActive {
                            AppGroup.defaults.set(false, forKey: SharedKeys.coldStartActive)
                            AppGroup.defaults.synchronize()
                            PersistentLog.log(.coldStartFlagSet(active: false, context: "background-cleanup"))
                        }

                        // Only start standby activity if NOT recording.
                        // During cold start recording, transitionToRecording() already manages
                        // the Live Activity. Calling startStandbyActivity() here creates a race:
                        // it detects the recording activity as "stale" and replaces it with a new
                        // standby activity, losing all waveform updates to the Dynamic Island.
                        if !isRecordingActive {
                            LiveActivityManager.shared.startStandbyActivity()
                        }
                    @unknown default:
                        break
                    }
                }
                .onChange(of: hasCompletedOnboarding) { previous, current in
                    // Only the user finishing onboarding, `false` to `true`. A boot launch
                    // that reads the flag once protected data is available goes from nil
                    // to `true` (#868): that user finished long ago, and must not get the
                    // new user's trial announcement.
                    guard previous == false, current == true else { return }
                    // WHY this notification:
                    // MainTabView's HomeView mounts BEHIND the fullScreenCover before
                    // onboarding completes. Its onAppear fires early with stale state.
                    // When onboarding finishes and the cover dismisses, onAppear does NOT
                    // re-fire. This notification tells HomeView to refresh model state.
                    NotificationCenter.default.post(
                        name: Notification.Name("DictusOnboardingCompleted"),
                        object: nil
                    )
                    // A new user's trial is announced, and started, at the end of
                    // onboarding (#593): after the first successful dictation, not
                    // at install, because the model download can take minutes.
                    trialCoordinator.onboardingCompleted()
                }
                // Shown only for a flag READ as false: nil (not readable yet) is not a
                // reason to show onboarding (#868).
                .fullScreenCover(isPresented: .constant(hasCompletedOnboarding == false)) {
                    OnboardingView(isComplete: onboardingCompletedBinding)
                        .environmentObject(coordinator)
                        .environmentObject(proStatus)
                        .environmentObject(subscriptionManager)
                }
        }
    }

    /// In-memory flag: true after the app has handled its first URL or become active.
    /// Resets naturally when iOS terminates the process (true cold start).
    /// WHY static: @State/@StateObject reset on view recreation, but a static var persists
    /// for the entire process lifetime — exactly matching "app was killed vs still in memory".
    private static var hasBeenActive = false

    /// Reopens the app the keyboard was serving, if it can be named and has a way back.
    ///
    /// Runs inside the ~300 ms window in which a freshly foregrounded app is still
    /// allowed to call `open()`. Past it, iOS refuses with "Application is neither
    /// visible nor entitled" — which is why the 200 ms wait is a wait and not a retry
    /// loop: there is no second chance to schedule.
    ///
    /// WHY 200 ms at all: the recording needs to have actually started before the
    /// foreground changes hands. It is the same figure VivaDicta settled on, and it sits
    /// comfortably inside the window.
    ///
    /// WHY it waits for the recording rather than a fixed delay. `startDictation` returns
    /// before its recording task has run, so the previous fixed 200 ms was a bet that the
    /// task wins the race. A device capture settled it: `recState=idle`, 7 times out of 7
    /// — the bet was lost every time, and the user lost the head of the dictation while
    /// the engine started underneath a backgrounding app.
    ///
    /// So this now waits for `.recording` and opens anyway at `recordingWaitCeilingMs`.
    /// **The property that matters is that it can only gain, never lose**: if the engine
    /// is ready early the user arrives already recording, and if it is not, the open
    /// happens exactly as it did before. Waiting *without* a ceiling would have been the
    /// obvious reading of the review and is the one thing that must not be done — it
    /// trades a partial loss for a total one.
    ///
    /// `recState=` stays on the line, with `waitedMs=`, because they are what will say
    /// whether the ceiling is calibrated and whether a later change to the audio pipeline
    /// has pushed the start out again.
    ///
    /// Every branch that does not open something logs why, at `notice`. The app is
    /// usually terminated moments after this runs, so an `info` line would not survive
    /// to explain itself, and `no-scheme` is this project's only report channel for a
    /// host nobody has mapped — there is no analytics, the debug log is it (#255).
    /// How long the return may wait for recording to have actually started. The value and
    /// why it must not be raised live with `ForegroundAudioRecoveryPolicy`, next to the one
    /// case that holds past it (#853), so a test can pin the common path to it.
    ///
    /// Note the ceiling is not the elapsed time: `asyncAfter` is a floor, not a deadline,
    /// and a simulator under load turned 250 into a measured `waitedMs=305`. The return
    /// still succeeded at 305 ms, which is mild evidence the foreground window is more
    /// forgiving than the ~300 ms figure — but not evidence to spend, and `waitedMs=` is
    /// on the line precisely so the real distribution can be read instead of assumed.
    private static let recordingWaitCeilingMs = ForegroundAudioRecoveryPolicy.recordingWaitCeilingMilliseconds

    private func returnToHostApp(hostId: String?, coordinator: DictationCoordinator) {
        guard let hostId else {
            PersistentLog.log(.hostReturn(hostId: "unknown", outcome: "table-miss"))
            return
        }
        guard let target = KnownAppSchemes.returnURL(forHostId: hostId) else {
            // `isWorthReporting` keeps the system pseudo-hosts — the in-app browser, the
            // share-sheet composer, Spotlight — out of the log. They are dead ends, not
            // gaps in the catalogue, and reporting them at every triage pass costs
            // attention forever.
            let outcome = KnownAppSchemes.isWorthReporting(hostId) ? "no-scheme" : "no-scheme-known"
            PersistentLog.log(.hostReturn(hostId: hostId, outcome: outcome))
            return
        }

        let startedAt = Date()
        var readyCancellable: AnyCancellable?
        var observedCancellable: AnyCancellable?
        var failedCancellable: AnyCancellable?
        var hasOpened = false

        // Both paths funnel here, and the first one to arrive wins. Whichever it is, the
        // subscription is torn down — which is also what breaks the reference cycle that
        // keeps it alive in the meantime, since nothing else holds it.
        func openNow(trigger: String) {
            guard !hasOpened else { return }
            hasOpened = true
            readyCancellable?.cancel()
            readyCancellable = nil
            failedCancellable?.cancel()
            failedCancellable = nil

            // Emitted **before** the open, not in its completion handler, and that
            // matters for reading a log. The outcome line below can only be written once
            // iOS calls back — after the open, after the app has begun backgrounding —
            // so a `statusChanged to=recording` landing in between appears *earlier* in
            // the file than a `recState=idle` that was sampled before it. That ordering
            // read as a contradiction in a device capture and cost a round of diagnosis.
            // Sampling and reporting in the same breath removes the illusion.
            let waitedMs = Int(Date().timeIntervalSince(startedAt) * 1000)
            PersistentLog.log(.hostReturn(
                hostId: hostId,
                outcome: "opening via=\(trigger) recState=\(coordinator.status.rawValue) waitedMs=\(waitedMs)"
            ))
            UIApplication.shared.open(target, options: [:]) { opened in
                PersistentLog.log(.hostReturn(hostId: hostId, outcome: opened ? "returned" : "open-failed"))
            }
        }

        // The coordinator already publishes its status, so the wait rides that rather
        // than a timer. Deliberate: a run-loop `Timer` with `target: self` outlives what
        // scheduled it and goes on firing, which is how #390 deleted text after the
        // finger had left the key and what #416 still does. `@Published` replays its
        // current value on subscribe, so a recording that is already running opens
        // immediately instead of waiting for a transition that has been and gone.
        readyCancellable = coordinator.$status
            .first { $0 == .recording }
            .receive(on: DispatchQueue.main)
            .sink { _ in openNow(trigger: "recording") }

        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(Self.recordingWaitCeilingMs)) {
            guard !hasOpened else { return }
            // #853: a cold start whose audio session is recovering (its activation refused
            // with `'msrv'`, the audio server resetting) cannot record inside 250 ms. The
            // reset took ~2.8 s on device, and opening the host app at the ceiling sent the
            // start to the background, where iOS refused it. So that one start holds the
            // foreground until it records or fails, under a ceiling of its own. Sampled here
            // rather than at the hand-off so a loss posted in between still counts; every
            // other start opens exactly as before.
            let decision = ForegroundAudioRecoveryPolicy.returnAtCeiling(
                sessionNeedsRecovery: coordinator.isRecoveringAudioSession)
            guard case .hold(let holdCeilingMs) = decision else {
                openNow(trigger: "ceiling")
                return
            }
            let waitedMs = Int(Date().timeIntervalSince(startedAt) * 1000)
            PersistentLog.log(.hostReturn(
                hostId: hostId,
                outcome: "holding reason=audioSessionRecovering waitedMs=\(waitedMs) holdCeilingMs=\(holdCeilingMs)"
            ))
            // `.recording` is already covered by `readyCancellable`. A failure opens too:
            // the keyboard is where its "tap again" is read. `dropFirst` skips the replayed
            // current value, which can be a previous dictation's `.failed` on a process that
            // outlived it (the engine-dead restart).
            failedCancellable = coordinator.$status
                .dropFirst()
                .first { $0 == .failed }
                .receive(on: DispatchQueue.main)
                .sink { _ in openNow(trigger: "failed") }
            DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(max(0, holdCeilingMs - waitedMs))) {
                openNow(trigger: "holdCeiling")
            }
        }

        // Independently of who opens, record *when* recording actually begins. This is
        // the number the ceiling has to be judged against, and nothing else in the log
        // carries it: the coordinator's own `statusChanged` line has one-second
        // resolution and no origin to measure from. `via=ceiling` with a
        // `recordingObserved` that never appears means the engine did not start at all;
        // `via=ceiling` followed by `recordingObserved waitedMs=800` means it started,
        // far too late for any ceiling that fits inside the foreground window — and that
        // is the measurement that says to delete the wait rather than tune it.
        observedCancellable = coordinator.$status
            .first { $0 == .recording }
            .receive(on: DispatchQueue.main)
            .sink { _ in
                let waitedMs = Int(Date().timeIntervalSince(startedAt) * 1000)
                PersistentLog.log(.hostReturn(hostId: hostId, outcome: "recordingObserved waitedMs=\(waitedMs)"))
                // Reading it before clearing is what keeps the subscription alive until
                // it fires: nothing else holds this cancellable, so the closure's own
                // capture of it is the retain, and the compiler only sees that as a use
                // if it is read rather than merely assigned.
                observedCancellable?.cancel()
                observedCancellable = nil
            }
    }

    private func handleIncomingURL(_ url: URL) {
        guard url.scheme == "dictus" else { return }

        // Before anything this URL raises: the island's link opens the voice note
        // cards, and `onOpenURL` may run before the `.active` transition that also
        // reconciles. A note already read in the keyboard must not come up as unread
        // (#639).
        VoiceNoteProcessor.shared.reconcileKeyboardDeliveries(reason: "url")

        // Temporary diagnostic: log all URL components for cold start investigation.
        // This captures what information IS available from the URL itself (host, query params).
        // Combined with AppDelegate.sourceApplication logging, this lets us confirm empirically
        // that iOS provides no way to identify the keyboard's host app from a URL open.
        let diagComponents = URLComponents(url: url, resolvingAgainstBaseURL: false)
        PersistentLog.log(.diagnosticProbe(
            component: "sourceApp", instanceID: "0",
            action: "urlComponents",
            details: "host=\(url.host ?? "nil") query=\(diagComponents?.queryItems?.map { "\($0.name)=\($0.value ?? "nil")" }.joined(separator: ",") ?? "none")"
        ))

        switch url.host {
        case "dictate":
            // Single source of truth for what the keyboard is asking (issue #264).
            let keyboardIntent = KeyboardDictationURL.intent(from: url)
            let isFromKeyboard = keyboardIntent != nil

            // The flag is read again here rather than trusted from launch (#868), and a
            // `prepare` is routed before the #827 rule, which has nothing to refuse in it.
            switch KeyboardOnboardingGate.dictateURLRoute(
                intent: keyboardIntent,
                hostId: KeyboardDictationURL.hostId(from: url),
                onboardingCompleted: refreshOnboardingFlag()
            ) {
            case .prepare:
                DictusLogger.app.info("Keyboard requested model preparation without recording")
                PersistentLog.log(.dictationDeferred(reason: "keyboard prepare-only URL"))
                NotificationCenter.default.post(
                    name: .dictusKeyboardPreparationRequested,
                    object: nil
                )
                return
            case .stayOnOnboarding:
                // #827: before onboarding is done, the app only comes forward. No
                // cold-start flag, no dictation (there is no model yet), no return to the
                // host app: the user stays on onboarding. Safety net for a keyboard built
                // before the gate.
                PersistentLog.log(.dictationDeferred(reason: "dictate URL before onboarding, staying on onboarding"))
                Self.hasBeenActive = true
                return
            case .dictate:
                break
            }

            // Did this dictation take the foreground away from the app the user was
            // typing in? Two shapes do — a true cold start, where the URL launched the
            // process, and an engine-dead restart, where the process was alive but its
            // audio engine was not (the ten-minute idle release of #106, or the Dynamic
            // Island's Power button). iOS will not start an audio engine from the
            // background, so both arrive over the URL fallback and both cost the user
            // their host app.
            //
            // One value, asked twice below: once for the swipe-back overlay and once for
            // the auto-return. They used to be two expressions that happened to agree,
            // and #567 is what that cost — see `HostForegroundDebt` for the whole story.
            // Keep both gates reading `owesReturnToHost`; do not re-derive either.
            let foregroundDebt = HostForegroundDebt.resolve(
                isFromKeyboard: isFromKeyboard,
                hasBeenActive: Self.hasBeenActive,
                isEngineRunning: DictationCoordinator.shared.isEngineRunning
            )

            PersistentLog.log(.coldStartURLReceived(
                isColdStart: foregroundDebt == .coldStart,
                isEngineDead: foregroundDebt == .engineDead,
                hasBeenActive: Self.hasBeenActive
            ))

            if foregroundDebt.owesReturnToHost {
                let reason = foregroundDebt.logContext
                DictusLogger.app.info("Cold/engine-dead start from keyboard (\(reason, privacy: .public)) — showing swipe-back overlay")
                AppGroup.defaults.set(true, forKey: SharedKeys.coldStartActive)
                AppGroup.defaults.synchronize()
                PersistentLog.log(.coldStartFlagSet(active: true, context: reason))
            } else if isFromKeyboard {
                DictusLogger.app.info("Warm start dictation from keyboard — skipping overlay")
            }

            Self.hasBeenActive = true
            // `dictate` is not only the keyboard's URL. `KeyboardDictationURL.intent`
            // returns nil for the widget's `dictus://dictate`, which carries no
            // `source=keyboard`, and that dictation completes in the app like any
            // other. Handing it off would write a hand-off record no keyboard is there
            // to claim, and the result would wait out the watchdog unpolished.
            coordinator.startDictation(
                fromURL: true,
                origin: isFromKeyboard ? .keyboard : .app
            )

            // #23: send the user back to the app they were typing in.
            //
            // Whenever the foreground was taken, and only then — the same condition the
            // overlay above is raised on, read from the same value. A cold start and an
            // engine-dead restart both teleported the user here and both owe the trip
            // back; a genuinely warm start never took the foreground away, so there is
            // nothing to give back and opening the host app would yank a user who is
            // deliberately looking at Dictus.
            //
            // Returning on an engine-dead restart does not strand a dead engine in the
            // background: `returnToHostApp` waits for `.recording` before it opens, under
            // a 250 ms ceiling, and a cold start restarts the engine from zero in exactly
            // the same way (#567).
            //
            // Ordered after `startDictation` on purpose: recording has to be running
            // before the foreground goes away, because the user arrives back in the host
            // app expecting to already be recording, and `open()` only reports failure
            // once it has already tried. Waiting for its answer would cost the head of
            // the recording for no information.
            //
            // Every failure below falls through to `SwipeBackOverlayView`, which is
            // already on screen at this point and stays the floor: unresolved host, host
            // with no known scheme, and `open()` returning false all land there.
            if foregroundDebt.owesReturnToHost {
                returnToHostApp(hostId: KeyboardDictationURL.hostId(from: url), coordinator: coordinator)
            } else if isFromKeyboard {
                // A hand-off that is deliberately not attempted still says so. #567 was
                // diagnosed from an *absent* `hostReturn` line, which cannot be told from
                // a line that never ran, so the silent branch gets a voice: a capture can
                // now read "attempted and refused" against "not attempted, and why".
                PersistentLog.log(.hostReturn(
                    hostId: KeyboardDictationURL.hostId(from: url) ?? "unknown",
                    outcome: "skipped-warm"
                ))
            }
        case "stop":
            // Stop recording from Dynamic Island expanded view button.
            coordinator.stopDictation()
        case VoiceNoteURL.host:
            // A tap on the Live Activity's voice note (#620): its result, or the list.
            if case .some(let target) = VoiceNoteURL.target(of: url) {
                VoiceNoteProcessor.shared.open(target)
            }
        default:
            break
        }
    }
}

/// Whether protected data is available, behind the DictusCore seam (#868). Main thread
/// only, like every `UIApplication` property.
///
/// The file probe is what answers in `App.init`, where `isProtectedDataAvailable` still
/// reads false on an ordinary launch (`ProtectedDataProbe`).
struct SystemProtectedData: ProtectedDataAvailability {
    var isProtectedDataAvailable: Bool {
        UIApplication.shared.isProtectedDataAvailable
            || ProtectedDataProbe.canOpen(ProtectedDataProbe.appGroupPreferencesURL)
    }
}

extension ScenePhase {
    /// This phase as the App Group marker the keyboard extension reads (#281).
    ///
    /// `ScenePhase` is a SwiftUI type and the keyboard has no business linking SwiftUI
    /// for a log field, so the crossing happens here, on the app side, and only the
    /// `String` raw value travels between the processes.
    var sceneMarker: AppScenePhaseMarker {
        switch self {
        case .active: return .active
        case .inactive: return .inactive
        case .background: return .background
        // A phase SwiftUI adds after this was written is reported honestly rather
        // than guessed at: the probe's value comes from being trustworthy.
        @unknown default: return .unknown
        }
    }
}

extension Notification.Name {
    /// Posted by `DictationCoordinator.setModelLoadState` whenever the persisted
    /// `SharedKeys.modelLoadState` changes. UI overlays observe this to dismiss
    /// themselves once the model is `.ready` (issue #144).
    static let dictusModelLoadStateChanged = Notification.Name("DictusModelLoadStateChanged")

    /// Posted when the keyboard opens Dictus only to prepare a model before a
    /// later, explicit microphone tap (issue #262).
    static let dictusKeyboardPreparationRequested = Notification.Name(
        "DictusKeyboardPreparationRequested"
    )

    /// Posted by a `ModelManager` whenever a model's preparation state or download
    /// progress changes, so the other instance in this process draws the same thing
    /// (issue #449). Process-local: `MainTabView` builds one `ModelManager` and
    /// `OnboardingView` builds another (#649), and after a relaunch the
    /// download is resumed by whichever of them was created first.
    static let dictusModelPreparationChanged = Notification.Name(
        "DictusModelPreparationChanged"
    )
}
