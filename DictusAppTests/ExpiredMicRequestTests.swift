// DictusAppTests/ExpiredMicRequestTests.swift
// A keyboard mic request that is over must not be taken up again (#1393).
import Combine
import UIKit
import XCTest
@testable import DictusCore
@testable import DictusApp

/// WHY this target compiles the keyboard's own `KeyboardState`: the defect is in what the
/// keyboard does with a `requested` it finds in the App Group, and the extension has no test
/// target. DictusApp's side is the real `DictationCoordinator`.
///
/// Nothing here waits: a request is made as old as the test needs. The keyboard's 500 ms
/// callback is not run: it is a closure inside `startRecording`, and that method also posts a
/// real start to DictusApp. It opens Dictus only while `dictationStatus` is `requested`, which
/// is what these tests read. The refresh a `statusChanged` triggers is called by hand, because
/// Darwin notifications arrive later.
@MainActor
final class ExpiredMicRequestTests: XCTestCase {

    private let coordinator = DictationCoordinator.shared
    private let defaults = AppGroup.defaults
    private let keyboard = ExpiredMicRequestTests.quietKeyboard
    private var savedDefaults: [String: Any] = [:]
    private var openedURLs: [URL] = []
    private var releaseObserver: NSObjectProtocol?
    private var statusObserver: AnyCancellable?
    private let log = FileManager.default.temporaryDirectory
        .appendingPathComponent("ExpiredMicRequestTests-\(UUID().uuidString).log")

    /// The process-wide keyboard, without its Darwin observers: they would make it react to
    /// what every other test of this target publishes. DictusApp observes none of the three.
    private static let quietKeyboard: KeyboardState = {
        let keyboard = KeyboardState.shared
        DarwinNotificationCenter.removeObserver(for: DarwinNotificationName.statusChanged)
        DarwinNotificationCenter.removeObserver(for: DarwinNotificationName.transcriptionReady)
        DarwinNotificationCenter.removeObserver(for: DarwinNotificationName.waveformUpdate)
        return keyboard
    }()

    private static let touchedKeys = [
        SharedKeys.modelReady, SharedKeys.hasCompletedOnboarding, SharedKeys.coldStartActive,
        SharedKeys.warmEngineTimeout, SharedKeys.dictationStatus, SharedKeys.keyboardRequestID,
        SharedKeys.keyboardRequestedAt, SharedKeys.recordingHeartbeat, SharedKeys.speechEngineChoice,
        SharedKeys.cancelledRequestID, SharedKeys.cancelRequested,
        // What `handOffToKeyboard` writes, and the keyboard's answer.
        SharedKeys.lastTranscription, SharedKeys.lastTranscriptionTimestamp, SharedKeys.handoffToken,
        SharedKeys.lastTranscriptionPolicy, SharedKeys.lastTranscriptionEngineRaw,
        SharedKeys.lastTranscriptionDuration, SharedKeys.lastTranscriptionSmartMode,
        SharedKeys.lastTranscriptionSmartModeSkipped, SharedKeys.lastPolishedTranscription,
        SharedKeys.lastPolishedWasInserted, SharedKeys.lastPolishedHandoffToken
    ]

    override func setUp() async throws {
        for key in Self.touchedKeys { savedDefaults[key] = defaults.object(forKey: key) }
        defaults.set(false, forKey: SharedKeys.coldStartActive)
        defaults.removeObject(forKey: SharedKeys.cancelledRequestID)
        coordinator.clearHandOffKeys()
        keyboard.forceResetToIdle()
        keyboard.openURL = { [weak self] in self?.openedURLs.append($0) }
        PersistentLog.fileURLOverrideForTesting = log
    }

    override func tearDown() async throws {
        if let releaseObserver { NotificationCenter.default.removeObserver(releaseObserver) }
        statusObserver = nil
        keyboard.openURL = nil
        keyboard.registerControllerDisappearance(controllerID: "reopened")
        keyboard.forceResetToIdle()
        DictationCoordinator.applicationState = { UIApplication.shared.applicationState }
        coordinator.pendingColdStartDictation = nil
        coordinator.endMicrophonePreparation()
        coordinator.endPolishHandoff(abandonedAs: nil)
        coordinator.releaseWarmEngine(reason: "testEnded")
        coordinator.lastResult = nil
        coordinator.resetStatus()
        PolishedTextChannel.clear(in: defaults)
        coordinator.clearHandOffKeys()
        // The host app is the same one for every later test: give it its tabs back.
        if !Self.hostShowsItsTabs { try await openARefusedURL() }
        PersistentLog.flush()
        PersistentLog.fileURLOverrideForTesting = nil
        try? FileManager.default.removeItem(at: log)
        for key in Self.touchedKeys { defaults.set(savedDefaults[key], forKey: key) }
    }

    // MARK: - A keyboard closed before it opened Dictus

    /// What a mic tap made `age` seconds ago leaves behind when iOS ends the keyboard before its
    /// 500 ms callback: the App Group writes of `KeyboardState.markRequested`, and no callback.
    private func leaveRequestBehind(age: TimeInterval) {
        KeyboardDictationRequest.markRequested(
            in: defaults, requestID: "A1", now: Date().addingTimeInterval(-age))
    }

    func testAKeyboardReopenedAnHourLaterShowsTheKeys() {
        leaveRequestBehind(age: 3600)

        keyboard.registerControllerAppearance(controllerID: "reopened")

        XCTAssertEqual(keyboard.dictationStatus, .idle, "« Démarrage… » for a tap made an hour ago")
        XCTAssertEqual(keyboard.areaMode, .keys, "the overlay hides the keys")
        XCTAssertEqual(openedURLs, [], "nothing is opening Dictus")
    }

    /// Refusing a request writes nothing to the App Group, so it cannot end a newer request or
    /// the dictation DictusApp just started.
    func testRefusingARequestLeavesTheAppGroupAlone() {
        leaveRequestBehind(age: 31)
        keyboard.registerControllerAppearance(controllerID: "reopened")
        XCTAssertEqual(keyboard.dictationStatus, .idle)
        XCTAssertEqual(defaults.string(forKey: SharedKeys.dictationStatus), DictationStatus.requested.rawValue)

        // DictusApp got there first and records: the age of the request no longer matters.
        defaults.set(DictationStatus.recording.rawValue, forKey: SharedKeys.dictationStatus)
        keyboard.refreshFromDefaults()
        XCTAssertEqual(keyboard.dictationStatus, .recording)
    }

    /// The refused request stays in the App Group, so each reopened keyboard reads it again. The
    /// next tap must still start, for the keyboard and for DictusApp.
    func testARefusedRequestStaysRefusedAndTheNextTapStarts() {
        defaults.set(true, forKey: SharedKeys.hasCompletedOnboarding)
        DictationCoordinator.applicationState = { .inactive }
        leaveRequestBehind(age: 3600)
        for controllerID in ["reopened", "reopened again"] {
            keyboard.registerControllerAppearance(controllerID: controllerID)
            XCTAssertEqual(defaults.string(forKey: SharedKeys.dictationStatus), DictationStatus.requested.rawValue)
            XCTAssertEqual(keyboard.dictationStatus, .idle)
            XCTAssertEqual(keyboard.areaMode, .keys)
            keyboard.registerControllerDisappearance(controllerID: controllerID)
        }
        keyboard.registerControllerAppearance(controllerID: "reopened")
        let session = coordinator.dictationGeneration

        keyboard.markRequested()
        keyboard.refreshFromDefaults()
        coordinator.startKeyboardDictationUnlessBeforeOnboarding(appState: .inactive)

        XCTAssertEqual(keyboard.dictationStatus, .requested)
        XCTAssertEqual(keyboard.areaMode, .recording)
        XCTAssertNotEqual(KeyboardDictationRequest.latestRequestID(in: defaults), "A1")
        XCTAssertEqual(coordinator.dictationGeneration, session + 1)
    }

    func testANewTapRightAfterACancelStarts() {
        keyboard.markRequested()
        keyboard.requestCancel()
        keyboard.refreshFromDefaults()
        XCTAssertEqual(keyboard.dictationStatus, .idle)

        keyboard.markRequested()
        keyboard.refreshFromDefaults()

        XCTAssertEqual(keyboard.dictationStatus, .requested)
        XCTAssertEqual(keyboard.areaMode, .recording)
    }

    /// The request is still valid, so « Démarrage… » comes back. This is not a dictation that
    /// starts: the callback that opens Dictus died with the first keyboard, and nothing sends the
    /// URL again. With Dictus closed the watchdog ends it, and the user taps the mic again.
    func testAKeyboardBackBeforeTheDeadlineShowsTheWaitingScreenAgain() {
        leaveRequestBehind(age: 0.3)

        keyboard.registerControllerAppearance(controllerID: "reopened")

        XCTAssertEqual(keyboard.dictationStatus, .requested)
        XCTAssertEqual(keyboard.areaMode, .recording)
        XCTAssertEqual(defaults.string(forKey: SharedKeys.dictationStatus), DictationStatus.requested.rawValue)
        XCTAssertEqual(KeyboardDictationRequest.latestRequestID(in: defaults), "A1")
        XCTAssertEqual(openedURLs, [], "nothing opens Dictus for this request any more")
    }

    // MARK: - The watchdog's tick comes before the 500 ms callback

    /// A keyboard on « Démarrage… » that iOS suspended and just resumed: its real watchdog runs,
    /// and it has heard nothing for a minute. `heartbeatAge` is what an earlier dictation left.
    private func resumeWaitingKeyboard(requestAge: TimeInterval, heartbeatAge: TimeInterval? = nil) {
        keyboard.registerControllerAppearance(controllerID: "reopened")
        keyboard.markRequested()
        let now = Date().timeIntervalSince1970
        defaults.set(now - requestAge, forKey: SharedKeys.keyboardRequestedAt)
        defaults.set(heartbeatAge.map { now - $0 }, forKey: SharedKeys.recordingHeartbeat)
        keyboard.lastWaveformUpdate = Date().addingTimeInterval(-60)
        XCTAssertEqual(keyboard.dictationStatus, .requested)
    }

    /// The timer fires every second.
    private func waitForTheWatchdog() async throws {
        let deadline = Date().addingTimeInterval(4)
        while keyboard.dictationStatus == .requested, Date() < deadline {
            try await Task.sleep(for: .milliseconds(50))
        }
    }

    private func assertTheKeysAreBackInSilence(_ context: String) {
        XCTAssertEqual(keyboard.dictationStatus, .idle, context)
        XCTAssertEqual(keyboard.areaMode, .keys, context)
        XCTAssertNil(keyboard.statusMessage, context)
        XCTAssertEqual(defaults.string(forKey: SharedKeys.dictationStatus),
                       DictationStatus.requested.rawValue, "the App Group is left alone, \(context)")
    }

    func testTheWatchdogLeavesARequestThatIsTooOldInSilence() async throws {
        for heartbeatAge in [nil, 120] as [TimeInterval?] {
            resumeWaitingKeyboard(requestAge: 31, heartbeatAge: heartbeatAge)
            try await waitForTheWatchdog()
            assertTheKeysAreBackInSilence("heartbeat: \(String(describing: heartbeatAge))")
        }
    }

    func testTheWatchdogLeavesACancelledRequestInSilence() async throws {
        for heartbeatAge in [nil, 120] as [TimeInterval?] {
            resumeWaitingKeyboard(requestAge: 2, heartbeatAge: heartbeatAge)
            KeyboardDictationRequest.markCancelled(in: defaults)
            try await waitForTheWatchdog()
            assertTheKeysAreBackInSilence("heartbeat: \(String(describing: heartbeatAge))")
        }
    }

    /// DictusApp records and the suspended keyboard missed it: the age of the request is no
    /// reason to end that dictation.
    func testTheWatchdogJoinsADictationThatStartedMeanwhile() async throws {
        resumeWaitingKeyboard(requestAge: 45, heartbeatAge: 0)
        defaults.set(DictationStatus.recording.rawValue, forKey: SharedKeys.dictationStatus)
        try await waitForTheWatchdog()

        XCTAssertEqual(keyboard.dictationStatus, .recording)
        XCTAssertNil(keyboard.statusMessage)
        XCTAssertEqual(defaults.string(forKey: SharedKeys.dictationStatus), DictationStatus.recording.rawValue)
    }

    /// With no shared status to read, the refresh changes nothing and the usual reset ends it.
    func testTheWatchdogStillEndsARequestWithNoSharedStatus() async throws {
        resumeWaitingKeyboard(requestAge: 31)
        defaults.removeObject(forKey: SharedKeys.dictationStatus)
        try await waitForTheWatchdog()

        XCTAssertEqual(keyboard.dictationStatus, .idle)
        XCTAssertNotNil(keyboard.statusMessage)
    }

    /// A cold start that failed: 15 s without news, then the message, as before #1393.
    func testAFailedColdStartIsStillReportedAfterFifteenSeconds() async throws {
        resumeWaitingKeyboard(requestAge: 10)
        defaults.set(true, forKey: SharedKeys.coldStartActive)
        keyboard.refreshFromDefaults()
        keyboard.lastWaveformUpdate = Date().addingTimeInterval(-10)
        try await Task.sleep(for: .milliseconds(1500))
        XCTAssertEqual(keyboard.dictationStatus, .requested, "10 s is within the cold start's time")
        XCTAssertNil(keyboard.statusMessage)

        keyboard.lastWaveformUpdate = Date().addingTimeInterval(-15)
        try await waitForTheWatchdog()
        XCTAssertEqual(keyboard.dictationStatus, .idle)
        XCTAssertNotNil(keyboard.statusMessage)
        XCTAssertEqual(defaults.string(forKey: SharedKeys.dictationStatus), DictationStatus.idle.rawValue)
    }

    // MARK: - A ✕ just after DictusApp decided

    /// Dictation A1 is over, its microphone being released. The user taps the mic (A2) during the
    /// release, DictusApp decides to keep A2, and the user taps ✕ before DictusApp handles it.
    func testACancelledRequestIsNotTakenUpAgainByTheKeyboard() throws {
        let keyboard = keyboard
        try handOffA1 { keyboard.markRequested() }
        var afterTheCancel: DictationStatus?
        // `$status` fires after DictusApp's decision and before it posts `statusChanged`.
        statusObserver = coordinator.$status.dropFirst().first { $0 == .idle }.sink { _ in
            keyboard.requestCancel()
            afterTheCancel = keyboard.dictationStatus
        }

        coordinator.polishHandoffFinished()
        XCTAssertEqual(afterTheCancel, .idle, "the ✕ landed after the decision and closed the overlay")
        XCTAssertEqual(KeyboardDictationRequest.cancelledRequestID(in: defaults),
                       KeyboardDictationRequest.latestRequestID(in: defaults))

        // DictusApp's `statusChanged` reaches the keyboard before the ✕ reaches DictusApp.
        keyboard.refreshFromDefaults()

        XCTAssertEqual(keyboard.dictationStatus, .idle,
                       "back on « Démarrage… » for the cancelled tap: its 500 ms callback would open Dictus")
        XCTAssertEqual(keyboard.areaMode, .keys)

        coordinator.handleKeyboardCancel()
        keyboard.refreshFromDefaults()
        XCTAssertEqual(keyboard.dictationStatus, .idle, "DictusApp has handled the ✕")
    }

    /// Same setup as `MicTapDuringReleaseTests`: `duringRelease` runs inside the real release.
    private func handOffA1(duringRelease: @escaping () -> Void) throws {
        defaults.set(WarmEngineTimeoutOption.immediately.rawValue, forKey: SharedKeys.warmEngineTimeout)
        KeyboardDictationRequest.markRequested(in: defaults, requestID: "A1")
        coordinator.recordKeyboardRequest(for: .keyboard)
        try coordinator.configureAudioSessionForWarmUp()
        coordinator.handOffToKeyboard(
            transcript: .corrected("rendez-vous demain"), languagePolicy: .snapshot(),
            smartMode: SmartModeStore.resolveArmedMode(), audioDuration: 2,
            session: coordinator.dictationGeneration)
        // The keyboard typed the text: nothing is waiting for it any more.
        coordinator.clearHandOffKeys()
        defaults.set(coordinator.polishHandoffToken, forKey: SharedKeys.lastPolishedHandoffToken)
        PolishedTextChannel.record(.inserted("Rendez-vous demain."), in: defaults)
        releaseObserver = NotificationCenter.default.addObserver(
            forName: .dictusWarmStateReleased, object: nil, queue: nil) { _ in duringRelease() }
    }

    // MARK: - DictusApp

    /// The tap's URL opens DictusApp, which parks the start. It becomes active `age` seconds
    /// after the tap, and the keyboard iOS shows again meanwhile rereads the status.
    private func coldStart(age: TimeInterval) -> (starts: Int, releases: Int) {
        defaults.set(true, forKey: SharedKeys.modelReady)
        defaults.set(true, forKey: SharedKeys.hasCompletedOnboarding)
        coordinator.releaseWarmEngine(reason: "idleTimeout")
        var starts = 0
        var releases = 0

        keyboard.markRequested()
        DictationCoordinator.applicationState = { .inactive }
        coordinator.startDictation(fromURL: true, origin: .keyboard)
        XCTAssertEqual(coordinator.pendingColdStartDictation, coordinator.dictationGeneration)
        defaults.set(Date().timeIntervalSince1970 - age, forKey: SharedKeys.keyboardRequestedAt)
        keyboard.registerControllerAppearance(controllerID: "reopened")

        DictationCoordinator.applicationState = { .active }
        coordinator.runParkedStartOnActivation(release: { releases += 1 }, start: { starts += 1 })
        return (starts, releases)
    }

    func testAColdStartStillRunsAndTheKeyboardKeepsWaiting() {
        let result = coldStart(age: 0)
        XCTAssertEqual(result.starts, 1)
        XCTAssertEqual(result.releases, 0)
        XCTAssertEqual(keyboard.dictationStatus, .requested)
    }

    func testASlowColdStartStillRuns() {
        let result = coldStart(age: 25)
        XCTAssertEqual(result.starts, 1)
        XCTAssertEqual(result.releases, 0)
        XCTAssertEqual(keyboard.dictationStatus, .requested)
    }

    func testAStartWhoseRequestIsOverIsDroppedAndGivesTheAudioSessionBack() {
        let result = coldStart(age: 31)
        XCTAssertEqual(result.starts, 0)
        XCTAssertEqual(result.releases, 1)
        XCTAssertNil(coordinator.pendingColdStartDictation)
        XCTAssertEqual(keyboard.dictationStatus, .idle)
    }

    /// The tap's Darwin notification, held by iOS while DictusApp was suspended.
    func testANotificationDeliveredLongAfterTheTapStartsNothing() {
        defaults.set(true, forKey: SharedKeys.hasCompletedOnboarding)
        DictationCoordinator.applicationState = { .inactive }
        let session = coordinator.dictationGeneration

        leaveRequestBehind(age: 31)
        coordinator.startKeyboardDictationUnlessBeforeOnboarding(appState: .inactive)
        XCTAssertEqual(coordinator.dictationGeneration, session)

        leaveRequestBehind(age: 0)
        coordinator.startKeyboardDictationUnlessBeforeOnboarding(appState: .inactive)
        XCTAssertEqual(coordinator.dictationGeneration, session + 1)
    }

    // MARK: - The keyboard's URL

    /// The keyboard's real recording URL, through the two real handlers: `DictusApp` must start
    /// nothing, and `MainTabView` must not say « Dictée en cours ».
    func testARefusedRecordingURLOpensDictusOnItsTabs() async throws {
        defaults.set(true, forKey: SharedKeys.hasCompletedOnboarding)
        let url = try XCTUnwrap(KeyboardDictationURL.dictationURL(intent: .record))
        let session = coordinator.dictationGeneration

        for (index, name) in ["too old", "cancelled"].enumerated() {
            leaveRequestBehind(age: index == 0 ? 31 : 1)
            if index == 1 { KeyboardDictationRequest.markCancelled(in: defaults) }
            XCTAssertTrue(Self.hostShowsItsTabs, name)

            let opened = await UIApplication.shared.open(url)
            XCTAssertTrue(opened, name)
            let deadline = Date().addingTimeInterval(5)
            while refusals() <= index, Date() < deadline { try await Task.sleep(for: .milliseconds(50)) }
            XCTAssertEqual(refusals(), index + 1, name)
            // Time for SwiftUI to draw the overlay, if it was raised.
            try await Task.sleep(for: .milliseconds(500))

            XCTAssertTrue(Self.hostShowsItsTabs, "« Dictée en cours » for a request that is \(name)")
            XCTAssertEqual(coordinator.dictationGeneration, session, name)
            XCTAssertFalse(defaults.bool(forKey: SharedKeys.coldStartActive), name)
            XCTAssertEqual(defaults.string(forKey: SharedKeys.dictationStatus),
                           DictationStatus.requested.rawValue, name)
        }
    }

    // MARK: - « Dictée en cours » with no dictation behind it

    /// The keyboard's real recording URL, accepted by the two real handlers: « Dictée en cours »
    /// is up, and the start is parked because the app state stays inactive here.
    private func showTheOverlayWithAParkedStart() async throws {
        defaults.set(true, forKey: SharedKeys.modelReady)
        defaults.set(true, forKey: SharedKeys.hasCompletedOnboarding)
        DictationCoordinator.applicationState = { .inactive }
        coordinator.releaseWarmEngine(reason: "idleTimeout")
        leaveRequestBehind(age: 0)
        let opened = await UIApplication.shared.open(try XCTUnwrap(KeyboardDictationURL.dictationURL(intent: .record)))
        XCTAssertTrue(opened)
        let deadline = Date().addingTimeInterval(5)
        while Self.hostShowsItsTabs || coordinator.pendingColdStartDictation == nil, Date() < deadline {
            try await Task.sleep(for: .milliseconds(50))
        }
        XCTAssertFalse(Self.hostShowsItsTabs, "« Dictée en cours » is up")
        XCTAssertEqual(coordinator.pendingColdStartDictation, coordinator.dictationGeneration)
        XCTAssertTrue(defaults.bool(forKey: SharedKeys.coldStartActive))
    }

    /// The same URL once its request is over, and the time SwiftUI needs to draw the outcome.
    private func openARefusedURL() async throws {
        defaults.set(true, forKey: SharedKeys.hasCompletedOnboarding)
        leaveRequestBehind(age: 31)
        let before = refusals()
        let opened = await UIApplication.shared.open(try XCTUnwrap(KeyboardDictationURL.dictationURL(intent: .record)))
        XCTAssertTrue(opened)
        let deadline = Date().addingTimeInterval(5)
        while refusals() == before, Date() < deadline { try await Task.sleep(for: .milliseconds(50)) }
        XCTAssertEqual(refusals(), before + 1)
        try await Task.sleep(for: .milliseconds(500))
    }

    /// The launch showed the overlay for a request still valid, which ended before its URL came:
    /// the overlay is up and no dictation was ever started.
    func testARequestThatEndsBetweenTheOverlayAndItsURLTakesTheOverlayDown() async throws {
        try await showTheOverlayWithAParkedStart()
        coordinator.pendingColdStartDictation = nil
        coordinator.endMicrophonePreparation()

        try await openARefusedURL()

        XCTAssertTrue(Self.hostShowsItsTabs, "« Dictée en cours » with no dictation")
        XCTAssertFalse(defaults.bool(forKey: SharedKeys.coldStartActive))
    }

    func testARequestThatEndsWhileItsStartIsParkedTakesTheOverlayDown() async throws {
        try await showTheOverlayWithAParkedStart()
        defaults.set(Date().timeIntervalSince1970 - 31, forKey: SharedKeys.keyboardRequestedAt)

        coordinator.runParkedStartOnActivation(release: {}, start: { XCTFail("the request is over") })
        try await Task.sleep(for: .milliseconds(500))

        XCTAssertTrue(Self.hostShowsItsTabs, "« Dictée en cours » with no dictation")
        XCTAssertFalse(defaults.bool(forKey: SharedKeys.coldStartActive))
    }

    func testARefusedURLKeepsTheOverlayOfADictationThatRecords() async throws {
        try await showTheOverlayWithAParkedStart()
        coordinator.pendingColdStartDictation = nil
        coordinator.endMicrophonePreparation()
        coordinator.status = .recording
        defer { coordinator.status = .idle }

        try await openARefusedURL()

        XCTAssertFalse(Self.hostShowsItsTabs, "the dictation under way lost its screen")
        XCTAssertTrue(defaults.bool(forKey: SharedKeys.coldStartActive))
    }

    func testARefusedURLKeepsTheOverlayOfADictationPreparingItsMicrophone() async throws {
        try await showTheOverlayWithAParkedStart()
        coordinator.pendingColdStartDictation = nil
        XCTAssertEqual(coordinator.preparingMicrophoneFor, coordinator.dictationGeneration)

        try await openARefusedURL()

        XCTAssertFalse(Self.hostShowsItsTabs, "the dictation under way lost its screen")
        XCTAssertTrue(defaults.bool(forKey: SharedKeys.coldStartActive))
    }

    // MARK: - The widget's start has no keyboard request

    /// The widget's start waits for the app to become active while an old keyboard request is
    /// still stored.
    private func parkAWidgetStart() -> Int {
        defaults.set(true, forKey: SharedKeys.modelReady)
        defaults.set(true, forKey: SharedKeys.hasCompletedOnboarding)
        DictationCoordinator.applicationState = { .inactive }
        coordinator.releaseWarmEngine(reason: "idleTimeout")
        leaveRequestBehind(age: 3600)
        coordinator.startDictation(fromURL: true, origin: .app)
        XCTAssertEqual(coordinator.pendingColdStartDictation, coordinator.dictationGeneration)
        return coordinator.dictationGeneration
    }

    /// The retry is the real `startDictation`, which parks again because the app state stays
    /// inactive here: nothing asks for the microphone.
    func testAParkedWidgetStartRunsOnActivationDespiteAnOldKeyboardRequest() {
        let session = parkAWidgetStart()

        coordinator.runParkedStartOnActivation(release: { XCTFail("the widget's start was dropped") })

        XCTAssertEqual(coordinator.dictationGeneration, session + 1)
        XCTAssertEqual(coordinator.dictationOrigin, .app, "its text stays in Dictus")
    }

    /// Without a model the retry begins and stops there, before the microphone's prompt.
    func testAParkedWidgetStartRunsInTheBackgroundDespiteAnOldKeyboardRequest() {
        let session = parkAWidgetStart()
        defaults.set(false, forKey: SharedKeys.modelReady)
        defaults.removeObject(forKey: SharedKeys.speechEngineChoice)

        _ = coordinator.resolvePendingColdStartOnBackground()

        XCTAssertEqual(coordinator.dictationGeneration, session + 1)
        XCTAssertEqual(coordinator.dictationOrigin, .app, "its text stays in Dictus")
    }

    private func refusals() -> Int {
        PersistentLog.flush()
        return PersistentLog.read().components(separatedBy: "dictate URL refused").count - 1
    }

    /// Whether the app's own window draws the tabs, which the swipe-back overlay replaces.
    /// SwiftUI draws the `TabView` with a `UITabBarController`.
    private static var hostShowsItsTabs: Bool {
        func hasTabs(_ controller: UIViewController) -> Bool {
            controller is UITabBarController || controller.children.contains(where: hasTabs)
        }
        return UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows).compactMap(\.rootViewController).contains(where: hasTabs)
    }

    /// The answer `DictusApp.handleIncomingURL` acts on.
    func testARecordingURLDeliveredThirtySecondsLateIsRefused() {
        leaveRequestBehind(age: 31)
        XCTAssertTrue(coordinator.refusesDictateURL(intent: .record))
        XCTAssertEqual(defaults.string(forKey: SharedKeys.dictationStatus), DictationStatus.requested.rawValue)
    }

    func testARecordingURLDeliveredAfterTheCancelIsRefused() {
        leaveRequestBehind(age: 1)
        KeyboardDictationRequest.markCancelled(in: defaults)
        XCTAssertTrue(coordinator.refusesDictateURL(intent: .record))
    }

    func testARecordingURLDeliveredInTimeIsAccepted() {
        for age in [0.5, 25] {
            leaveRequestBehind(age: age)
            XCTAssertFalse(coordinator.refusesDictateURL(intent: .record), "\(age) s")
        }
    }

    func testAPreparationURLIsAcceptedWhateverTheRequest() {
        leaveRequestBehind(age: 3600)
        XCTAssertFalse(coordinator.refusesDictateURL(intent: .prepare))
    }

    /// The widget's real URL, through the real handler, with an old keyboard request stored. No
    /// model is recorded as installed, so the dictation begins and stops there.
    func testTheWidgetStillStartsWithAnOldRequestStored() async throws {
        defaults.set(true, forKey: SharedKeys.hasCompletedOnboarding)
        defaults.set(false, forKey: SharedKeys.modelReady)
        defaults.removeObject(forKey: SharedKeys.speechEngineChoice)
        leaveRequestBehind(age: 3600)
        let session = coordinator.dictationGeneration

        let opened = await UIApplication.shared.open(try XCTUnwrap(URL(string: "dictus://dictate")))
        XCTAssertTrue(opened)
        let deadline = Date().addingTimeInterval(5)
        while coordinator.dictationGeneration == session, Date() < deadline {
            try await Task.sleep(for: .milliseconds(50))
        }
        XCTAssertEqual(coordinator.dictationGeneration, session + 1)
    }
}

// MARK: - What the keyboard's sources need and this target does not compile

/// The real one reads UIKit's private keyboard arbiter, and its Objective-C half activates that
/// arbiter as soon as it is loaded. Only a mic tap with a controller asks, which no test does.
enum HostAppResolver {
    struct Resolution {
        let hostId: String?
        let reason: String
    }

    static func currentHost(for controller: UIInputViewController) -> Resolution {
        Resolution(hostId: nil, reason: "test")
    }
}

/// From `KeyboardLifecycleProbe.swift`, which also needs the whole `KeyboardViewController`.
extension UIInputViewController {
    var isAttachedToWindow: Bool { viewIfLoaded?.window != nil || inputView?.window != nil }
}
