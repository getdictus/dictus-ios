// DictusAppTests/HandoffIslandHoldLiveActivityTests.swift
// The real Live Activity keeps a refusal readable through an engine release, and a
// parked pill holds voice note alerts back (#532, third review).
import XCTest
import ActivityKit
import DictusCore
@testable import DictusApp

/// WHY a hosted test on the real `LiveActivityManager`: both defects were in how two
/// parts of the manager met. The warm engine's release ended the activity under the
/// refusal notice, and parking went through a standby that fires voice note alerts.
/// The rules are `HandoffIslandHold`'s, tested in DictusCore. These tests check the
/// manager applies them to a real activity.
///
/// They need ActivityKit to start an activity, which a simulator does with the app in
/// front, as hosted tests run. Where it cannot, they skip and say so.
@MainActor
final class HandoffIslandHoldLiveActivityTests: XCTestCase {

    private let preview = "Rendez-vous demain à 10 h."
    private var manager: LiveActivityManager { .shared }
    private var defaults: UserDefaults { AppGroup.defaults }
    private var savedLiveActivitySetting: Any?

    override func setUp() async throws {
        savedLiveActivitySetting = defaults.object(forKey: SharedKeys.liveActivityEnabled)
        defaults.set(true, forKey: SharedKeys.liveActivityEnabled)
        manager.endActivityForWarmStateRelease()
        // The app may have started its own standby activity at launch: end every one, so
        // the only active activity is the one this test starts.
        for activity in Activity<DictusLiveActivityAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
        guard manager.startStandbyActivity().activityAvailable else {
            throw XCTSkip("ActivityKit could not start a Live Activity on this simulator")
        }
        // The activity needs a moment before it accepts updates (see transitionToRecording).
        try await Task.sleep(for: .milliseconds(500))
    }

    override func tearDown() async throws {
        manager.updateVoiceNote(nil)
        manager.discardPendingVoiceNoteAlert()
        manager.endActivityForWarmStateRelease()
        for activity in Activity<DictusLiveActivityAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
        defaults.set(savedLiveActivitySetting, forKey: SharedKeys.liveActivityEnabled)
    }

    // MARK: - Immediately, a refusal, no voice notes

    /// The review's case. The hand-off's end releases the engine (inactivity timeout on
    /// Immediately, no voice note running) while the refusal is on screen. The
    /// notification is the one `UnifiedAudioEngine.releaseWarmState` posts. The activity
    /// stays up with the notice, then ends when its 4 s dwell is over.
    func testAnEngineReleaseKeepsTheRefusalUpThroughItsDwellThenEnds() async throws {
        try await driveToProcessing()
        manager.endWithResult(preview: preview, ending: .keptInDictus)
        NotificationCenter.default.post(name: .dictusWarmStateReleased, object: nil)

        try await Task.sleep(for: .seconds(1.5))
        let activity = try XCTUnwrap(liveActivity, "the release ended the activity under the notice")
        XCTAssertEqual(activity.content.state.phase, .ready)
        XCTAssertTrue(activity.content.state.isNotInserted)
        XCTAssertTrue(manager.hasLiveActivity)

        XCTAssertTrue(manager.holdsDwellBackgroundTask, "the audio is gone: suspension must not eat the dwell's end")

        try await Task.sleep(for: .seconds(LiveActivityReadyEnding.keptInDictus.displayDuration))
        XCTAssertNil(liveActivity, "the activity ends once the notice was read")
        XCTAssertFalse(manager.hasLiveActivity)
        XCTAssertFalse(manager.holdsDwellBackgroundTask)
    }

    /// The background task outlasts the ActivityKit end call, not only the dwell: the
    /// end runs `activity.end` in a task of its own, and the app must not be suspended
    /// before it returns. Calling the dwell's end directly leaves that call in flight
    /// at the assertion.
    func testTheBackgroundTaskIsHeldThroughTheActivityEndCall() async throws {
        try await driveToProcessing()
        manager.endWithResult(preview: preview, ending: .keptInDictus)
        NotificationCenter.default.post(name: .dictusWarmStateReleased, object: nil)
        try await Task.sleep(for: .milliseconds(500))
        XCTAssertTrue(manager.holdsDwellBackgroundTask)

        await manager.concludeReadyDwell()
        XCTAssertFalse(manager.hasLiveActivity, "the end was carried out")
        XCTAssertTrue(manager.holdsDwellBackgroundTask, "held while `activity.end` is in flight")

        try await waitUntil("the activity ends and the task is released") {
            self.liveActivity == nil && !self.manager.holdsDwellBackgroundTask
        }
    }

    /// Same on the cold interruption path, which ends the activity its own way.
    func testTheBackgroundTaskIsHeldThroughAColdInterruptionEnd() async throws {
        try await driveToProcessing()
        manager.parkAwaitingOutcome()
        manager.handleInterruptionBegan()
        manager.endWithResult(preview: preview, ending: .keptInDictus, afterParking: true)
        try await Task.sleep(for: .milliseconds(500))
        XCTAssertEqual(manager.settleAfterInterruption(engineWarm: false), "ended-after-dwell")

        await manager.concludeReadyDwell()
        XCTAssertFalse(manager.hasLiveActivity)
        XCTAssertTrue(manager.holdsDwellBackgroundTask, "held while `activity.end` is in flight")

        try await waitUntil("the activity ends and the task is released") {
            self.liveActivity == nil && !self.manager.holdsDwellBackgroundTask
        }
    }

    /// A voice note alert deferred while parked still fires when the release ends the
    /// activity after the notice: the ring and its alert come first, then the end.
    func testAnEngineReleaseFiresTheDeferredVoiceNoteAlertBeforeEnding() async throws {
        try await driveToProcessing()
        manager.parkAwaitingOutcome()
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready]), alert: true)
        manager.endWithResult(preview: preview, ending: .keptInDictus, afterParking: true)
        NotificationCenter.default.post(name: .dictusWarmStateReleased, object: nil)

        try await Task.sleep(for: .seconds(LiveActivityReadyEnding.keptInDictus.displayDuration + 1))
        let activity = try XCTUnwrap(liveActivity, "the alert needs the activity a moment longer")
        XCTAssertEqual(activity.content.state.phase, .standby)
        XCTAssertEqual(activity.content.state.voiceNote?.isAlerting, true, "the deferred alert fired")

        try await Task.sleep(for: .seconds(4.5))
        XCTAssertNil(liveActivity, "then the activity ends, as the release asked")
    }

    // MARK: - An interruption during a refusal

    /// Paused by an interruption while parked, then the refusal arrives. The audio comes
    /// back warm during the notice: the pause clears without standby over the notice.
    func testAWarmInterruptionEndKeepsTheRefusalOnScreen() async throws {
        try await driveToProcessing()
        manager.parkAwaitingOutcome()
        manager.handleInterruptionBegan()
        manager.endWithResult(preview: preview, ending: .keptInDictus, afterParking: true)
        try await Task.sleep(for: .milliseconds(500))

        XCTAssertEqual(manager.settleAfterInterruption(engineWarm: true), "resumed-under-ready")
        try await Task.sleep(for: .milliseconds(500))
        XCTAssertEqual(liveActivity?.content.state.phase, .ready)
        XCTAssertEqual(liveActivity?.content.state.isNotInserted, true)

        try await Task.sleep(for: .seconds(LiveActivityReadyEnding.keptInDictus.displayDuration))
        XCTAssertEqual(liveActivity?.content.state.phase, .standby)
        XCTAssertNil(liveActivity?.content.state.paused, "the return to standby is plain")
    }

    /// Same, but the engine comes back cold: the activity ends after the notice.
    func testAColdInterruptionEndWaitsForTheRefusalsDwell() async throws {
        try await driveToProcessing()
        manager.parkAwaitingOutcome()
        manager.handleInterruptionBegan()
        manager.endWithResult(preview: preview, ending: .keptInDictus, afterParking: true)
        try await Task.sleep(for: .milliseconds(500))

        XCTAssertEqual(manager.settleAfterInterruption(engineWarm: false), "ended-after-dwell")
        try await Task.sleep(for: .milliseconds(500))
        XCTAssertEqual(liveActivity?.content.state.phase, .ready)

        try await Task.sleep(for: .seconds(LiveActivityReadyEnding.keptInDictus.displayDuration))
        XCTAssertNil(liveActivity, "ended once the notice was read")
    }

    /// The ordinary result keeps what it had: the release ends the activity at once.
    func testAnEngineReleaseStillEndsAnOrdinaryResultAtOnce() async throws {
        try await driveToProcessing()
        manager.endWithResult(preview: preview, ending: .result)
        NotificationCenter.default.post(name: .dictusWarmStateReleased, object: nil)

        try await waitUntil("the activity ends") { self.liveActivity == nil }
        XCTAssertFalse(manager.hasLiveActivity)
    }

    // MARK: - Voice note alerts while parked

    /// Parked on standby, the pill counts as a dictation's for voice note alerts, so
    /// one that arrives waits instead of ringing mid-polish. The final ending keeps
    /// it waiting until its dwell is over, and the return to standby fires it.
    func testAParkedPillHoldsVoiceNoteAlertsUntilTheFinalEndingIsOver() async throws {
        try await driveToProcessing()

        manager.parkAwaitingOutcome()
        try await waitForPhase(.standby)
        XCTAssertTrue(manager.isDictationShowing, "a voice note alert would ring now")

        manager.endWithResult(preview: preview, ending: .keptInDictus, afterParking: true)
        try await waitForPhase(.ready)
        XCTAssertTrue(manager.isDictationShowing)

        try await Task.sleep(for: .seconds(LiveActivityReadyEnding.keptInDictus.displayDuration))
        try await waitForPhase(.standby)
        XCTAssertFalse(manager.isDictationShowing, "the alert fires on this return to standby")
    }

    /// A wait that ends with no ending to show (the watchdog) releases the alert.
    func testAWaitThatEndsWithoutAnEndingReleasesTheAlerts() async throws {
        try await driveToProcessing()
        manager.parkAwaitingOutcome()
        XCTAssertTrue(manager.isDictationShowing)

        manager.endParking(firePendingAlert: true)

        XCTAssertFalse(manager.isDictationShowing)
    }

    // MARK: - The deferred alert's window (#532, fourth review)

    /// A cold interruption end waited for the refusal's dwell. A voice note alert
    /// deferred while parked fires first, then the activity ends after its window.
    func testAColdInterruptionEndFiresTheDeferredVoiceNoteAlertFirst() async throws {
        try await driveToProcessing()
        manager.parkAwaitingOutcome()
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready]), alert: true)
        manager.handleInterruptionBegan()
        manager.endWithResult(preview: preview, ending: .keptInDictus, afterParking: true)
        try await Task.sleep(for: .milliseconds(500))
        XCTAssertEqual(manager.settleAfterInterruption(engineWarm: false), "ended-after-dwell")

        try await Task.sleep(for: .seconds(LiveActivityReadyEnding.keptInDictus.displayDuration))
        let activity = try XCTUnwrap(liveActivity, "the alert needs the activity a moment longer")
        XCTAssertEqual(activity.content.state.phase, .standby)
        XCTAssertEqual(activity.content.state.voiceNote?.isAlerting, true, "the deferred alert fired")

        try await Task.sleep(for: .seconds(4.5))
        XCTAssertNil(liveActivity, "then the interruption's end is carried out")
    }

    /// A ring update sent during the deferred alert's window is held, as for an alert
    /// fired at once (#620): sent right behind, it would take the expansion away.
    func testARingUpdateDuringTheDeferredAlertWindowIsHeld() async throws {
        try await driveToProcessing()
        manager.parkAwaitingOutcome()
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready]), alert: true)
        manager.endWithResult(preview: preview, ending: .keptInDictus, afterParking: true)
        NotificationCenter.default.post(name: .dictusWarmStateReleased, object: nil)
        try await Task.sleep(for: .seconds(LiveActivityReadyEnding.keptInDictus.displayDuration + 0.5))
        XCTAssertEqual(liveActivity?.content.state.voiceNote?.isAlerting, true)

        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready, .pending]))
        try await Task.sleep(for: .milliseconds(500))

        XCTAssertEqual(liveActivity?.content.state.voiceNote?.isAlerting, true, "the alerting update stays the last one sent")
        XCTAssertEqual(liveActivity?.content.state.voiceNote?.segments, [.ready])
    }

    /// The parked hand-off times out (or is cancelled) with a voice note alert waiting,
    /// and the inactivity timeout is Immediately: the alert fires, and the engine
    /// release that follows waits for its window instead of ending the activity under it.
    func testAnImmediatelyReleaseAfterTheWatchdogWaitsForTheAlertWindow() async throws {
        try await driveToProcessing()
        manager.parkAwaitingOutcome()
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready]), alert: true)

        manager.endParking(firePendingAlert: true)
        NotificationCenter.default.post(name: .dictusWarmStateReleased, object: nil)
        try await Task.sleep(for: .seconds(1))

        let activity = try XCTUnwrap(liveActivity, "the release ended the activity under the alert")
        XCTAssertEqual(activity.content.state.voiceNote?.isAlerting, true)
        XCTAssertTrue(manager.holdsDwellBackgroundTask)

        try await Task.sleep(for: .seconds(4))
        XCTAssertNil(liveActivity, "the release is carried out after the window")
        XCTAssertFalse(manager.holdsDwellBackgroundTask)
    }

    /// The user removes the activity (Live Activity off in Settings) while an end waits
    /// for the refusal's dwell: the hold is cleaned up and the background task released
    /// once that activity's end returned, not left until iOS expires it.
    func testStoppingTheActivityDuringADeferredEndReleasesTheBackgroundTask() async throws {
        try await driveToProcessing()
        manager.endWithResult(preview: preview, ending: .keptInDictus)
        NotificationCenter.default.post(name: .dictusWarmStateReleased, object: nil)
        try await Task.sleep(for: .milliseconds(500))
        XCTAssertTrue(manager.holdsDwellBackgroundTask)

        manager.stopStandbyActivity()
        try await waitUntil("the activity ends and the task is released") {
            self.liveActivity == nil && !self.manager.holdsDwellBackgroundTask
        }
    }

    // MARK: - CodeRabbit on cd318c68 (#532)

    /// Ring updates queued on the parked pill, each behind the previous one, are still
    /// in flight when the refusal arrives. They must not land over the notice.
    func testQueuedRingUpdatesDoNotLandOverTheRefusal() async throws {
        try await driveToProcessing()
        manager.parkAwaitingOutcome()
        try await Task.sleep(for: .milliseconds(300))
        for ready in 1...30 {
            manager.updateVoiceNote(VoiceNoteActivityContent(
                segments: Array(repeating: .ready, count: ready) + [.pending]
            ))
        }
        manager.endWithResult(preview: preview, ending: .keptInDictus, afterParking: true)

        try await Task.sleep(for: .seconds(2))
        XCTAssertEqual(liveActivity?.content.state.phase, .ready, "a queued standby update covered the notice")
        XCTAssertEqual(liveActivity?.content.state.isNotInserted, true)
    }

    /// An ordinary result, no hand-off: a voice note alert deferred during the dictation
    /// fires at the return to standby with its hold window, so a ring update right
    /// behind it is held instead of taking the expansion away (#620).
    func testTheAlertFiredAtAnOrdinaryReturnToStandbyKeepsItsWindow() async throws {
        try await driveToProcessing()
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready]), alert: true)
        manager.endWithResult(preview: preview, ending: .result)
        try await Task.sleep(for: .seconds(LiveActivityReadyEnding.result.displayDuration + 0.5))
        XCTAssertEqual(liveActivity?.content.state.phase, .standby)
        XCTAssertEqual(liveActivity?.content.state.voiceNote?.isAlerting, true)

        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready, .pending]))
        try await Task.sleep(for: .milliseconds(500))

        XCTAssertEqual(liveActivity?.content.state.voiceNote?.isAlerting, true, "the alerting update stays the last one sent")
        XCTAssertEqual(liveActivity?.content.state.voiceNote?.segments, [.ready])
    }

    /// An interruption begins during the refusal notice: the audio stops, and the
    /// activity ends once the notice was read, not under it.
    func testAnInterruptionBeginningDuringTheRefusalWaitsForItsDwell() async throws {
        try await driveToProcessing()
        manager.endWithResult(preview: preview, ending: .keptInDictus)
        try await Task.sleep(for: .milliseconds(300))

        manager.handleInterruptionBegan()
        try await Task.sleep(for: .seconds(1))
        let activity = try XCTUnwrap(liveActivity, "the interruption ended the activity under the notice")
        XCTAssertEqual(activity.content.state.phase, .ready)
        XCTAssertTrue(activity.content.state.isNotInserted)
        XCTAssertTrue(manager.holdsDwellBackgroundTask)

        try await Task.sleep(for: .seconds(LiveActivityReadyEnding.keptInDictus.displayDuration))
        XCTAssertNil(liveActivity, "ended once the notice was read")
        XCTAssertFalse(manager.holdsDwellBackgroundTask)
    }

    /// The ordinary result keeps what it had: an interruption ends it at once.
    func testAnInterruptionBeginningDuringAnOrdinaryResultEndsAtOnce() async throws {
        try await driveToProcessing()
        manager.endWithResult(preview: preview, ending: .result)
        try await Task.sleep(for: .milliseconds(300))

        manager.handleInterruptionBegan()
        try await Task.sleep(for: .milliseconds(500))
        XCTAssertNil(liveActivity)
    }

    /// The deferred alert is on screen (standby, its window open) when an interruption
    /// pauses the pill and settles cold: the end waits for the window.
    func testAColdSettlementDuringTheDeferredAlertWindowWaitsForIt() async throws {
        try await driveToProcessing()
        manager.parkAwaitingOutcome()
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready]), alert: true)
        manager.endParking(firePendingAlert: true)
        manager.handleInterruptionBegan()
        try await Task.sleep(for: .milliseconds(300))

        XCTAssertEqual(manager.settleAfterInterruption(engineWarm: false), "ended-after-dwell")
        try await Task.sleep(for: .milliseconds(500))
        XCTAssertNotNil(liveActivity, "the cold settlement ended the activity under the alert")
        XCTAssertTrue(manager.holdsDwellBackgroundTask)

        try await Task.sleep(for: .seconds(4))
        XCTAssertNil(liveActivity, "the end is carried out after the window")
        XCTAssertFalse(manager.holdsDwellBackgroundTask)
    }

    /// The parked activity goes away and a new standby one starts before the keyboard's
    /// final post: the previous dictation's notice does not land on the replacement.
    func testADeferredOutcomeDoesNotLandOnAReplacementActivity() async throws {
        try await driveToProcessing()
        manager.parkAwaitingOutcome()
        manager.stopStandbyActivity()
        try await Task.sleep(for: .milliseconds(500))
        guard manager.startStandbyActivity().activityAvailable else {
            throw XCTSkip("ActivityKit could not start the replacement activity")
        }
        try await Task.sleep(for: .milliseconds(500))

        manager.endWithResult(preview: preview, ending: .keptInDictus, afterParking: true)
        try await Task.sleep(for: .milliseconds(500))

        XCTAssertEqual(liveActivity?.content.state.phase, .standby)
        XCTAssertNotEqual(liveActivity?.content.state.isNotInserted, true)
    }

    // MARK: - CodeRabbit on 12d790f2 (#532)

    /// The system removes the parked activity (it leaves the system list), and the
    /// foreground recovery starts a new one: the parked outcome is not the new one's.
    func testARecoveredActivityDoesNotTakeTheParkedOutcome() async throws {
        try await driveToProcessing()
        manager.parkAwaitingOutcome()
        let parked = try XCTUnwrap(liveActivity)
        await parked.end(nil, dismissalPolicy: .immediate)
        try await waitUntil("the ended activity leaves the system list") {
            !Activity<DictusLiveActivityAttributes>.activities.contains { $0.id == parked.id }
        }

        manager.ensureActivityAlive()
        manager.ensureActivityAlive()
        try await waitUntil("the recovery started a new activity") { self.liveActivity != nil }
        try await Task.sleep(for: .milliseconds(500))

        manager.endWithResult(preview: preview, ending: .keptInDictus, afterParking: true)
        try await Task.sleep(for: .milliseconds(500))
        XCTAssertEqual(liveActivity?.content.state.phase, .standby)
        XCTAssertNotEqual(liveActivity?.content.state.isNotInserted, true)
    }

    /// An interruption pauses the pill while the deferred alert is on screen: the pause
    /// is taken at once, but its content waits for the alert's window (#620).
    func testAPauseDuringTheDeferredAlertWindowWaitsForIt() async throws {
        try await driveToProcessing()
        manager.parkAwaitingOutcome()
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready]), alert: true)
        manager.endParking(firePendingAlert: true)
        try await waitUntil("the deferred alert is sent") { self.liveActivity?.content.state.voiceNote?.isAlerting == true }

        manager.handleInterruptionBegan()
        try await Task.sleep(for: .milliseconds(500))
        XCTAssertNil(liveActivity?.content.state.paused, "the pause update was sent over the alert")

        try await waitUntil("the pause is shown once the window is over", timeout: 6) {
            self.liveActivity?.content.state.paused == true
        }
    }

    /// An alert fired at once schedules its layout reset 6 s later. A deferred alert
    /// presented before then keeps its alert layout past that older reset.
    func testAnOlderLayoutResetDoesNotClearALaterAlert() async throws {
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready]), alert: true)
        try await waitUntil("the first alert is sent") { self.liveActivity?.content.state.voiceNote?.isAlerting == true }
        let firstAlert = Date()
        try await Task.sleep(for: .seconds(4))

        try await driveToProcessing()
        manager.parkAwaitingOutcome()
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready, .ready]), alert: true)
        manager.endParking(firePendingAlert: true)
        // Past the first alert's reset (6 s), well before the second one's.
        try await Task.sleep(for: .seconds(max(7 - Date().timeIntervalSince(firstAlert), 0)))
        XCTAssertLessThan(Date().timeIntervalSince(firstAlert), 9)

        XCTAssertEqual(liveActivity?.content.state.voiceNote?.segments, [.ready, .ready])
        XCTAssertEqual(liveActivity?.content.state.voiceNote?.isAlerting, true, "the first alert's reset cleared the second one")
    }

    /// The deferred alert waits in the queue past 4 s (held 5 s, as a slow ActivityKit
    /// would). Its window, and the engine release that waits for it, count from when it
    /// is sent: counted from the queueing, the release would end the activity first.
    func testTheDeferredAlertWindowStartsWhenTheAlertIsSent() async throws {
        try await driveToProcessing()
        manager.parkAwaitingOutcome()
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready]), alert: true)
        manager.delayVoiceNoteQueueForTests(5)
        manager.endParking(firePendingAlert: true)
        NotificationCenter.default.post(name: .dictusWarmStateReleased, object: nil)
        let queued = Date()

        try await waitUntil("the queued alert is sent", timeout: 10) {
            self.liveActivity?.content.state.voiceNote?.isAlerting == true
        }
        XCTAssertGreaterThan(Date().timeIntervalSince(queued), 4, "the alert waited past a window counted from the queueing")
        try await Task.sleep(for: .seconds(2))
        XCTAssertNotNil(liveActivity, "the release ended the activity before the alert's window was over")

        try await waitUntil("then the release is carried out", timeout: 6) { self.liveActivity == nil }
    }

    /// The deferred alert waits in the queue longer than its 4 s window (the queue is
    /// held for 5 s, as a slow ActivityKit would). A ring update asked for meanwhile
    /// stays held until the window after the send is over, instead of going out right
    /// behind the alert and taking its expansion away (#620).
    func testAnUpdateStaysHeldThroughALongQueueWait() async throws {
        try await driveToProcessing()
        manager.parkAwaitingOutcome()
        let alerting: [VoiceNoteSegment] = [.ready, .ready]
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: alerting), alert: true)
        manager.delayVoiceNoteQueueForTests(5)
        manager.endParking(firePendingAlert: true)
        let queued = Date()
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready, .ready, .pending]))

        try await waitUntil("the queued alert is sent", timeout: 10) {
            self.liveActivity?.content.state.voiceNote?.isAlerting == true
        }
        XCTAssertGreaterThan(Date().timeIntervalSince(queued), 4, "the alert waited in the queue past its window")
        try await Task.sleep(for: .seconds(1))

        XCTAssertEqual(liveActivity?.content.state.voiceNote?.isAlerting, true, "the held update went out right behind the alert")
        XCTAssertEqual(liveActivity?.content.state.voiceNote?.segments, alerting)
    }

    /// A deferred alert queued on an activity that goes away is dropped. It must not
    /// release the hold of the replacement's deferred alert, still queued behind it: a
    /// ring update asked for meanwhile stays held until that alert's window is over.
    func testADroppedAlertLeavesTheReplacementsHoldAlone() async throws {
        manager.delayVoiceNoteQueueForTests(3)
        manager.parkAwaitingOutcome()
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready]), alert: true)
        manager.endParking(firePendingAlert: true)
        manager.stopStandbyActivity()
        try await waitUntil("the first activity ends") { self.liveActivity == nil }
        guard manager.startStandbyActivity().activityAvailable else {
            throw XCTSkip("ActivityKit could not start the replacement activity")
        }
        try await waitUntil("the replacement starts") { self.liveActivity != nil }

        manager.delayVoiceNoteQueueForTests(3)
        manager.parkAwaitingOutcome()
        let alerting: [VoiceNoteSegment] = [.ready, .ready]
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: alerting), alert: true)
        manager.endParking(firePendingAlert: true)
        try await Task.sleep(for: .seconds(3))
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready, .ready, .pending]))

        // The replacement starts with the first alert's ring, still flagged: wait for
        // the second alert's own content.
        try await waitUntil("the replacement's alert is sent", timeout: 6) {
            self.liveActivity?.content.state.voiceNote?.segments == alerting
                && self.liveActivity?.content.state.voiceNote?.isAlerting == true
        }
        try await Task.sleep(for: .seconds(1))
        XCTAssertEqual(liveActivity?.content.state.voiceNote?.isAlerting, true, "the ring update went out right behind the alert")
        XCTAssertEqual(liveActivity?.content.state.voiceNote?.segments, alerting)

        // The dropped alert did not re-arm the one the replacement already fired: the
        // next dictation's return to standby plays no second alert for that batch.
        try await waitUntil("the alert's layout resets", timeout: 8) {
            self.liveActivity?.content.state.voiceNote?.isAlerting == false
        }
        try await driveToProcessing()
        manager.endWithResult(preview: preview, ending: .result)
        try await waitForPhase(.ready)
        try await waitForPhase(.standby)
        try await Task.sleep(for: .milliseconds(500))
        XCTAssertNotEqual(liveActivity?.content.state.voiceNote?.isAlerting, true, "the same batch alerted twice")
    }

    // MARK: - GPT review on ac7049f7 (#532)

    /// The keyboard leaves the document just as the polish finishes: the parked standby
    /// write has landed, but its ActivityKit call is still suspended (it returns 4 s
    /// late) when the final refusal comes. The refusal is sent after it returns, never
    /// under it, and its 4 s dwell counts from its own write. The margins are wide on
    /// both sides: a CI runner sees a write land well before its call returns.
    func testTheRefusalWaitsForAParkedStandbyWriteInFlight() async throws {
        try await driveToProcessing()
        manager.slowNextVoiceNoteWriteForTests(4, context: "standby-awaitingOutcome")
        manager.parkAwaitingOutcome()
        try await waitForPhase(.standby)
        manager.endWithResult(preview: preview, ending: .keptInDictus, afterParking: true)
        let posted = Date()

        try await waitUntil("the refusal is shown", timeout: 8) {
            self.liveActivity?.content.state.isNotInserted == true
        }
        XCTAssertGreaterThan(Date().timeIntervalSince(posted), 2, "the refusal was sent while the parked write was in flight")
        try await Task.sleep(for: .seconds(LiveActivityReadyEnding.keptInDictus.displayDuration - 1.5))
        XCTAssertEqual(liveActivity?.content.state.phase, .ready, "the dwell ran before the refusal's write returned")
        XCTAssertEqual(liveActivity?.content.state.isNotInserted, true)

        try await waitForPhase(.standby)
    }

    /// An alert fired at once schedules its layout reset 6 s later. A deferred alert
    /// queued before then, and sent after, keeps its layout: the older reset does not
    /// run while it waits and land right behind it.
    func testAnOlderLayoutResetDoesNotRunWhileALaterAlertWaits() async throws {
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready]), alert: true)
        try await waitUntil("the first alert is sent") { self.liveActivity?.content.state.voiceNote?.isAlerting == true }
        let firstAlert = Date()
        try await Task.sleep(for: .seconds(4))

        manager.delayVoiceNoteQueueForTests(4)
        manager.parkAwaitingOutcome()
        let alerting: [VoiceNoteSegment] = [.ready, .ready]
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: alerting), alert: true)
        manager.endParking(firePendingAlert: true)

        try await waitUntil("the later alert is sent", timeout: 8) {
            self.liveActivity?.content.state.voiceNote?.segments == alerting
                && self.liveActivity?.content.state.voiceNote?.isAlerting == true
        }
        XCTAssertGreaterThan(Date().timeIntervalSince(firstAlert), 6, "sent after the first alert's reset was due")
        try await Task.sleep(for: .seconds(1))
        XCTAssertEqual(liveActivity?.content.state.voiceNote?.isAlerting, true, "the older reset cleared the later alert's layout")
    }

    /// An alert still in the queue when a hand-off parks waits for that hand-off's exit
    /// instead of ringing mid-polish. Parked straight from standby so the alert is still
    /// queued: a real dictation takes longer than the queue to drain here.
    func testAQueuedAlertWaitsWhileAHandoffIsParked() async throws {
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready]), alert: true)
        manager.parkAwaitingOutcome()
        try await Task.sleep(for: .seconds(1))
        XCTAssertNotEqual(liveActivity?.content.state.voiceNote?.isAlerting, true, "the alert rang while parked")

        manager.endParking(firePendingAlert: true)
        try await waitUntil("the alert fires when the wait ends") { self.liveActivity?.content.state.voiceNote?.isAlerting == true }
    }

    // MARK: - GPT review on d7901cb9 (#532)

    /// Dictation A's refusal waits in a held queue while dictation B records and is
    /// inserted on the same activity. When the queue drains, the phase and the activity
    /// match A's write again: it must still not be sent, since B was just inserted. The
    /// first result sent returns 2 s late, so one that lands is seen. B's own result is
    /// shown, then the pill goes back to standby.
    func testAnOlderRefusalIsNotSentOverTheNextDictationsResult() async throws {
        try await driveToProcessing()
        manager.delayVoiceNoteQueueForTests(3)
        manager.slowNextVoiceNoteWriteForTests(2, context: "ready")
        manager.endWithResult(preview: preview, ending: .keptInDictus)
        try await driveToProcessing()
        let inserted = "Inséré."
        manager.endWithResult(preview: inserted, ending: .result)

        let deadline = Date().addingTimeInterval(6)
        var refusalShown = false
        var resultShown = false
        while Date() < deadline {
            let state = liveActivity?.content.state
            if state?.isNotInserted == true { refusalShown = true }
            if state?.phase == .ready, state?.transcriptionPreview == inserted, state?.notInserted != true { resultShown = true }
            try await Task.sleep(for: .milliseconds(50))
        }
        XCTAssertFalse(refusalShown, "the first dictation's refusal was sent over the second one's result")
        XCTAssertTrue(resultShown, "the second dictation's result was not shown")
        try await waitForPhase(.standby)
    }

    /// The refusal's write lands at once but its ActivityKit call returns 5 s later.
    /// The 4 s dwell, and the end an engine release asked for meanwhile, count from that
    /// return: the activity must not end, or go back to standby, under the write.
    func testTheRefusalsDwellAndDeferredEndWaitForItsWrite() async throws {
        try await driveToProcessing()
        manager.slowNextVoiceNoteWriteForTests(5, context: "ready")
        manager.endWithResult(preview: preview, ending: .keptInDictus)
        try await waitUntil("the refusal lands") { self.liveActivity?.content.state.isNotInserted == true }
        NotificationCenter.default.post(name: .dictusWarmStateReleased, object: nil)

        try await Task.sleep(for: .seconds(5.5))
        XCTAssertNotNil(liveActivity, "the deferred end ran while the refusal's write was in flight")
        XCTAssertEqual(liveActivity?.content.state.isNotInserted, true)

        try await waitUntil("the activity ends once the dwell is over", timeout: 6) { self.liveActivity == nil }
    }

    /// Same for the alert a hand-off deferred: it lands at once, but its ActivityKit
    /// call returns 5 s later. Its window, and the engine release that waits for it,
    /// count from that return, not from before the write.
    func testTheDeferredAlertWindowAndItsEndWaitForItsWrite() async throws {
        try await driveToProcessing()
        manager.parkAwaitingOutcome()
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready]), alert: true)
        manager.slowNextVoiceNoteWriteForTests(5, context: "alert-after-handoff")
        manager.endParking(firePendingAlert: true)
        try await waitUntil("the alert lands") { self.liveActivity?.content.state.voiceNote?.isAlerting == true }
        NotificationCenter.default.post(name: .dictusWarmStateReleased, object: nil)

        try await Task.sleep(for: .seconds(5.5))
        XCTAssertNotNil(liveActivity, "the release ended the activity while the alert's write was in flight")

        try await waitUntil("then the release is carried out", timeout: 6) { self.liveActivity == nil }
    }

    // MARK: - CodeRabbit on 9dcf5c19 (#532)

    /// A deferred alert's ActivityKit call returns late (3 s), and meanwhile a newer
    /// dictation's hand-off fires its own deferred alert, whose call returns later still
    /// (8 s). The older alert's return must leave the newer alert's hold and layout
    /// alone: its layout reset, due 6 s after it, would clear the newer alert's layout.
    func testAnOlderDeferredAlertsReturnLeavesANewerAlertAlone() async throws {
        try await driveToProcessing()
        manager.parkAwaitingOutcome()
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready]), alert: true)
        manager.slowNextVoiceNoteWriteForTests(3, context: "alert-after-handoff")
        manager.slowNextVoiceNoteWriteForTests(8, context: "alert-after-handoff")
        manager.endParking(firePendingAlert: true)
        try await waitUntil("the first alert lands") { self.liveActivity?.content.state.voiceNote?.isAlerting == true }

        try await driveToProcessing()
        manager.parkAwaitingOutcome()
        let newer: [VoiceNoteSegment] = [.ready, .ready]
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: newer), alert: true)
        manager.endParking(firePendingAlert: true)
        try await waitUntil("the newer alert lands", timeout: 6) {
            self.liveActivity?.content.state.voiceNote?.segments == newer
                && self.liveActivity?.content.state.voiceNote?.isAlerting == true
        }
        // The newer alert's call returns about 8 s after it landed: the older alert's reset
        // would land then. Its own reset is due 6 s after that return: 11 s is 3 s from both.
        try await Task.sleep(for: .seconds(11))
        XCTAssertEqual(liveActivity?.content.state.voiceNote?.isAlerting, true, "the older alert's return cleared the newer alert's layout")
    }

    /// A batch's alert waits in the queue (held 2 s) when a new batch arrives, which
    /// discards it and pushes the new ring, as `VoiceNoteIslandDriver.arrived` does.
    /// The old alert must not be sent when the queue drains. The ring update waits 1 s
    /// behind it, so an alert sent would be seen.
    func testADiscardedBatchsQueuedAlertIsNotSent() async throws {
        try await driveToProcessing()
        manager.parkAwaitingOutcome()
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready]), alert: true)
        manager.delayVoiceNoteQueueForTests(2)
        manager.endParking(firePendingAlert: true)
        manager.discardPendingVoiceNoteAlert()
        manager.delayVoiceNoteQueueForTests(1)
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready, .pending]))

        let deadline = Date().addingTimeInterval(4.5)
        var alerted = false
        while Date() < deadline {
            if liveActivity?.content.state.voiceNote?.isAlerting == true { alerted = true }
            try await Task.sleep(for: .milliseconds(50))
        }
        XCTAssertFalse(alerted, "the discarded batch's alert was sent")
    }

    // MARK: - A media services reset (#1292)

    /// A media services reset during the refusal notice: the engine is rebuilt at once,
    /// and the activity ends once the notice was read, as for an interruption's `.began`.
    func testAMediaServicesResetDuringTheRefusalWaitsForItsDwell() async throws {
        try await driveToProcessing()
        manager.endWithResult(preview: preview, ending: .keptInDictus)
        try await Task.sleep(for: .milliseconds(300))

        postMediaServicesReset()
        try await Task.sleep(for: .seconds(1))
        let activity = try XCTUnwrap(liveActivity, "the reset ended the activity under the notice")
        XCTAssertEqual(activity.content.state.phase, .ready)
        XCTAssertTrue(activity.content.state.isNotInserted)
        XCTAssertTrue(manager.holdsDwellBackgroundTask, "the audio is gone: suspension must not eat the dwell's end")

        try await Task.sleep(for: .seconds(LiveActivityReadyEnding.keptInDictus.displayDuration))
        XCTAssertNil(liveActivity, "ended once the notice was read")
        XCTAssertFalse(manager.holdsDwellBackgroundTask)
    }

    /// A media services reset while the alert the hand-off deferred is on screen: the
    /// end waits for the alert's window.
    func testAMediaServicesResetDuringTheDeferredAlertWindowWaitsForIt() async throws {
        try await driveToProcessing()
        manager.parkAwaitingOutcome()
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready]), alert: true)
        manager.endParking(firePendingAlert: true)
        try await waitUntil("the deferred alert is sent") { self.liveActivity?.content.state.voiceNote?.isAlerting == true }

        postMediaServicesReset()
        try await Task.sleep(for: .seconds(1))
        XCTAssertNotNil(liveActivity, "the reset ended the activity under the alert")
        XCTAssertEqual(liveActivity?.content.state.voiceNote?.isAlerting, true)
        XCTAssertTrue(manager.holdsDwellBackgroundTask)

        // ActivityKit can drop the activity from its list before activity.end() returns.
        try await waitUntil("the alert ends and its background task is released", timeout: 5) {
            self.liveActivity == nil && !self.manager.holdsDwellBackgroundTask
        }
    }

    /// Nothing on screen to protect (the plain standby pill): the reset ends it at once.
    func testAMediaServicesResetOverThePlainStandbyEndsAtOnce() async throws {
        XCTAssertEqual(liveActivity?.content.state.phase, .standby)

        postMediaServicesReset()
        try await waitUntil("the activity ends", timeout: 1) { self.liveActivity == nil }
        XCTAssertFalse(manager.hasLiveActivity)
        XCTAssertFalse(manager.holdsDwellBackgroundTask)
    }

    /// The post `UnifiedAudioEngine.handleMediaServicesReset()` sends, with no
    /// `handleInterruptionBegan()` before it.
    private func postMediaServicesReset() {
        NotificationCenter.default.post(
            name: .dictusAudioSessionInterrupted, object: nil,
            userInfo: [UnifiedAudioEngine.interruptionCauseKey: DictationInterruptionCause.mediaServicesReset.rawValue]
        )
    }

    // MARK: - Helpers

    private var liveActivity: Activity<DictusLiveActivityAttributes>? {
        Activity<DictusLiveActivityAttributes>.activities.first { $0.activityState == .active }
    }

    /// Each transition sends its own update, and two sent back to back can land out of
    /// order: wait until ActivityKit shows each phase before the next.
    private func driveToProcessing() async throws {
        manager.transitionToRecording()
        try await waitForPhase(.recording)
        manager.transitionToTranscribing()
        try await waitForPhase(.transcribing)
        manager.transitionToProcessing()
        try await waitForPhase(.processing)
    }

    private func waitForPhase(_ phase: DictusLiveActivityAttributes.Phase) async throws {
        try await waitUntil("the activity shows \(phase)") { self.liveActivity?.content.state.phase == phase }
    }

    /// Poll a condition every 50 ms, failing the test after `timeout` seconds.
    private func waitUntil(_ what: String, timeout: TimeInterval = 3,
                           _ condition: () -> Bool) async throws {
        let deadline = Date().addingTimeInterval(timeout)
        while !condition() {
            guard Date() < deadline else { throw WaitTimeout(what: what) }
            try await Task.sleep(for: .milliseconds(50))
        }
    }

    private struct WaitTimeout: Error, CustomStringConvertible {
        let what: String
        var description: String { "timed out waiting: \(what)" }
    }
}
