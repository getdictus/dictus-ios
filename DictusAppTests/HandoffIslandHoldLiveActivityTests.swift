// DictusAppTests/HandoffIslandHoldLiveActivityTests.swift
// The real Live Activity keeps a refusal readable through an engine release, and a
// parked pill holds voice note alerts back (#532, third review).
import XCTest
import ActivityKit
import DictusCore
import os
@testable import DictusApp

/// WHY a hosted test on the real `LiveActivityManager`: both defects were in how two
/// parts of the manager met. The warm engine's release ended the activity under the
/// refusal notice, and parking went through a standby that fires voice note alerts.
/// The rules are `HandoffIslandHold`'s, tested in DictusCore. These tests check the
/// manager applies them to a real activity.
///
/// They need ActivityKit to start an activity, which a simulator does with the app in
/// front, as hosted tests run. Where it cannot, they skip and say so.
///
/// WHY no sleep before an assertion: the manager starts a dwell or an alert window once
/// ActivityKit has *returned* from the write, and how long that takes is the host's.
/// A fixed sleep sized on a fast Mac reads the activity too early on a loaded CI
/// simulator (develop, run 50367005156: « ready » where « standby » was due). So:
/// - what must happen is waited for, with `slack` as a ceiling, never as a delay. The
///   ceiling counts looks, not seconds: a stalled main thread looks at nothing;
/// - a notice or an alert stays up for 4 s only, and a stalled main thread can look
///   again once it is gone (#1391). So whether it was shown is read in what the activity
///   showed (`ShownContent`), never by catching it on screen, and an action that must
///   fall inside its window is made right behind the call that opens the window, with no
///   wait for the screen between them: `LiveActivityManager` protects the notice from
///   that call on, not from the moment ActivityKit shows it;
/// - minimum elapsed time is measured from the request, adding consecutive waits (queue,
///   dwell, alert window), to when the app sent what came next (`Entry.sent`), never to
///   when the test saw it: ActivityKit delivers a content up to 4 s late on a loaded host;
/// - what must not happen is checked in what the activity showed too, or, on a state
///   nothing legitimate changes, all through a window (`assertHolds`).
/// The few fixed delays left place an action at a moment a timer race needs (each says
/// so); none of them precedes an assertion that something has happened.
@MainActor
final class HandoffIslandHoldLiveActivityTests: XCTestCase {

    private let preview = "Rendez-vous demain à 10 h."
    private var manager: LiveActivityManager { .shared }
    private var defaults: UserDefaults { AppGroup.defaults }
    private var savedLiveActivitySetting: Any?
    /// What the activity showed since `setUp()`, or the last `driveToProcessing()`.
    private var shown: ShownContent?
    private lazy var wait = ScreenWait()

    /// A refusal's dwell, counted from the return of its write.
    private let dwell = LiveActivityReadyEnding.keptInDictus.displayDuration
    /// A deferred alert's window, counted from the return of its write
    /// (`LiveActivityManager.alertHoldInterval`).
    private let alertWindow: TimeInterval = 4
    /// How long an alert keeps its layout (`LiveActivityManager.scheduleAlertLayoutReset`).
    private let layoutReset: TimeInterval = 6
    /// How late a write may show on a loaded CI simulator: added to a wait's ceiling.
    private let slack: TimeInterval = 6
    /// Polling step and clock slop allowed on a lower bound.
    private let tolerance: TimeInterval = 0.25

    override func setUp() async throws {
        savedLiveActivitySetting = defaults.object(forKey: SharedKeys.liveActivityEnabled)
        defaults.set(true, forKey: SharedKeys.liveActivityEnabled)
        manager.endActivityForWarmStateRelease()
        // The app may have started its own standby activity at launch: end every one, so
        // the only active activity is the one this test starts.
        for activity in Activity<DictusLiveActivityAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
        let asked = Date()
        let outcome = manager.startStandbyActivity()
        guard outcome.activityAvailable else {
            throw XCTSkip("ActivityKit could not start a Live Activity on this simulator")
        }
        let started = Date()
        // The activity needs a moment before it accepts updates (see transitionToRecording).
        try await waitForPhase(.standby)
        let activity = try XCTUnwrap(liveActivity)
        // `Entry.sent` is read off the stale date: it holds only while the app sets it this
        // long after the content.
        if case .created = outcome {
            let sent = try XCTUnwrap(activity.content.staleDate).addingTimeInterval(-ShownContent.staleInterval)
            XCTAssertGreaterThanOrEqual(sent.timeIntervalSince(asked), -0.01, "the app's stale interval changed")
            XCTAssertLessThanOrEqual(sent.timeIntervalSince(started), 0.01, "the app's stale interval changed")
        }
        shown = ShownContent(of: activity)
    }

    override func tearDown() async throws {
        shown = nil
        LiveActivityManager.beforeVoiceNoteWriteForTests = nil
        LiveActivityManager.voiceNoteUpdateQueuedForTests = nil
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
        let requested = Date()
        manager.endWithResult(preview: preview, ending: .keptInDictus)
        await postEngineRelease()
        XCTAssertTrue(manager.hasLiveActivity)
        XCTAssertTrue(manager.holdsDwellBackgroundTask, "the audio is gone: suspension must not eat the dwell's end")

        try await waitForRefusal()

        let ended = try await waitForEnd("the activity ends once the notice was read", timeout: dwell + slack)
        XCTAssertGreaterThanOrEqual(ended.timeIntervalSince(requested), dwell - tolerance, "the release ended the activity under the notice")
        XCTAssertFalse(manager.hasLiveActivity)
        try await waitUntil("the background task is released") { !self.manager.holdsDwellBackgroundTask }
    }

    /// The background task outlasts the ActivityKit end call, not only the dwell: the
    /// end runs `activity.end` in a task of its own, and the app must not be suspended
    /// before it returns. Calling the dwell's end directly leaves that call in flight
    /// at the assertion.
    func testTheBackgroundTaskIsHeldThroughTheActivityEndCall() async throws {
        try await driveToProcessing()
        manager.endWithResult(preview: preview, ending: .keptInDictus)
        await postEngineRelease()
        XCTAssertTrue(manager.holdsDwellBackgroundTask, "the release is deferred under a background task")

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
        let requested = Date()
        manager.endWithResult(preview: preview, ending: .keptInDictus, afterParking: true)
        NotificationCenter.default.post(name: .dictusWarmStateReleased, object: nil)

        try await waitForRefusal()
        // The activity ending first times this wait out: the alert needs it a moment longer.
        let alerted = try await waitForDeferredAlert(timeout: dwell + slack)
        XCTAssertGreaterThanOrEqual(alerted.sent.timeIntervalSince(requested), dwell - tolerance, "the alert rang over the notice")

        let ended = try await waitForEnd("then the activity ends, as the release asked", timeout: alertWindow + slack)
        XCTAssertGreaterThanOrEqual(ended.timeIntervalSince(requested), dwell + alertWindow - tolerance, "the release ended the activity under the alert")
        assertStayed(alerted, until: ended, for: alertWindow, "the alert")
    }

    // MARK: - An interruption during a refusal

    /// Paused by an interruption while parked, then the refusal arrives. The audio comes
    /// back warm during the notice: the pause clears without standby over the notice.
    func testAWarmInterruptionEndKeepsTheRefusalOnScreen() async throws {
        try await driveToProcessing()
        manager.parkAwaitingOutcome()
        manager.handleInterruptionBegan()
        let requested = Date()
        manager.endWithResult(preview: preview, ending: .keptInDictus, afterParking: true)
        XCTAssertEqual(manager.settleAfterInterruption(engineWarm: true), "resumed-under-ready")

        let refusal = try await waitForRefusal()
        let standby = try await waitForNext(after: refusal, "the pill goes back to standby", timeout: dwell + slack)
        XCTAssertEqual(standby.state.phase, .standby)
        XCTAssertGreaterThanOrEqual(standby.sent.timeIntervalSince(requested), dwell - tolerance, "standby came back before the notice was read")
        XCTAssertNil(standby.state.paused, "the return to standby is plain")
    }

    /// The pause of a parked pill waits its turn in the update queue, so it cannot land
    /// over the refusal queued behind it and erase the notice, as when it was sent on
    /// its own (the likely cause of the CI timeout in run 51528856539). The queue is held
    /// here to make the order visible: a pause that skips it shows while it is held.
    func testAPauseWhileParkedDoesNotSkipTheUpdateQueue() async throws {
        try await driveToProcessing()
        manager.delayVoiceNoteQueueForTests(2)
        manager.parkAwaitingOutcome()
        manager.handleInterruptionBegan()
        try await assertHolds("the pause skipped the queue", for: 1) {
            self.liveActivity?.content.state.phase == .processing
        }

        manager.endWithResult(preview: preview, ending: .keptInDictus, afterParking: true)
        try await waitForRefusal(timeout: 2 + slack)
        try await assertHolds("the pause landed over the notice", for: 1) {
            self.liveActivity?.content.state.isNotInserted == true
        }
    }

    /// The order seen in CI (run 51828508275): the pause is still being written when the
    /// refusal is asked for. Its write is held until the test lets it go, so the order does
    /// not depend on the host. The refusal waits behind it, and the pause cannot land over
    /// the notice.
    func testAPauseStillBeingWrittenDoesNotLandOverTheRefusal() async throws {
        try await driveToProcessing()
        let (gate, opener) = AsyncStream<Void>.makeStream()
        defer { opener.finish() }
        var pauseIsHeld = false
        LiveActivityManager.beforeVoiceNoteWriteForTests = { context in
            guard context == "paused" else { return }
            pauseIsHeld = true
            for await _ in gate {}
        }
        manager.parkAwaitingOutcome()
        manager.handleInterruptionBegan()
        try await waitUntil("the pause is about to be written") { pauseIsHeld }

        manager.endWithResult(preview: preview, ending: .keptInDictus, afterParking: true)
        XCTAssertEqual(manager.settleAfterInterruption(engineWarm: true), "resumed-under-ready")
        try await assertHolds("the refusal was sent past the pause", for: 1) {
            self.liveActivity?.content.state.isNotInserted != true
        }
        opener.finish()

        let refusal = try await waitForRefusal()
        let next = try await waitForNext(after: refusal, "the pill goes back to standby", timeout: dwell + slack)
        XCTAssertNil(next.state.paused, "the pause landed over the notice")
        assertStayed(refusal, until: next.sent, for: dwell, "the notice")
    }

    /// A pause still queued when a new dictation starts is dropped: the dictation proved
    /// the audio is back, so its cancel must not bring « paused » back (review of #1427).
    func testAQueuedPauseIsDroppedByANewDictation() async throws {
        try await checkNoPauseComesBackAfterACancelledDictation {}
    }

    /// Same for a ring update asked for during the pause: its content says paused too.
    func testARingUpdateQueuedDuringAPauseDoesNotBringItBack() async throws {
        try await checkNoPauseComesBackAfterACancelledDictation {
            self.manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready, .pending]))
        }
    }

    /// An earlier write is held, so that the pause and `whilePaused` wait behind it while a
    /// recording starts and is cancelled on the same activity. Then the queue is let go.
    private func checkNoPauseComesBackAfterACancelledDictation(_ whilePaused: () -> Void) async throws {
        // So that the first write held below is this test's own.
        try await letTheEarlierWritesThrough()
        let (gate, opener) = AsyncStream<Void>.makeStream()
        defer { opener.finish() }
        // Read in what the queue wrote: two contents sent close together can show as one.
        var writes: [String] = []
        LiveActivityManager.beforeVoiceNoteWriteForTests = { context in
            writes.append(context)
            if writes.count == 1 { for await _ in gate {} }
        }
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.pending]))
        try await waitUntil("the earlier write is held") { !writes.isEmpty }
        manager.handleInterruptionBegan()
        whilePaused()

        manager.transitionToRecording()
        try await waitForPhase(.recording)
        await manager.returnToStandby()
        try await waitForPhase(.standby)
        opener.finish()

        // Queued last: once it shows, everything before it was sent or dropped.
        let last: [VoiceNoteSegment] = [.ready, .ready]
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: last))
        let final = try await waitForContent("the queue is empty") { $0.voiceNote?.segments == last }
        XCTAssertNil(final.state.paused)
        XCTAssertEqual(writes, ["content", "content"], "more than the earlier write and the last one was sent")
        XCTAssertFalse(try XCTUnwrap(shown).entries.contains { $0.state.paused == true }, "the old pause came back after the cancel")
    }

    /// The pause is already being written when the audio comes back, then a recording starts
    /// and is cancelled. The pause lands last on the Island: the resume queued behind it
    /// must still be sent, although a newer dictation came meanwhile. The ring ran out during
    /// that recording: the resume shows the ring as it is then, not as it was when queued.
    func testAQueuedResumeIsStillSentAfterANewDictation() async throws {
        try await letTheEarlierWritesThrough()
        let ring: [VoiceNoteSegment] = [.ready]
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: ring))
        _ = try await waitForContent("the ring shows") { $0.voiceNote?.segments == ring }
        let (gate, opener) = AsyncStream<Void>.makeStream()
        let (resumeGate, resumeOpener) = AsyncStream<Void>.makeStream()
        defer {
            opener.finish()
            resumeOpener.finish()
        }
        var pauseIsHeld = false
        LiveActivityManager.beforeVoiceNoteWriteForTests = { context in
            if context == "paused" {
                pauseIsHeld = true
                for await _ in gate {}
            } else if context == "resumed" {
                for await _ in resumeGate {}
            }
        }
        manager.handleInterruptionBegan()
        try await waitUntil("the pause is about to be written") { pauseIsHeld }
        XCTAssertEqual(manager.settleAfterInterruption(engineWarm: true), "resumed")

        manager.transitionToRecording()
        try await waitForPhase(.recording)
        manager.updateVoiceNote(nil)
        await manager.returnToStandby()
        try await waitForPhase(.standby)
        opener.finish()

        let paused = try await waitForContent("the pause lands late") { $0.paused == true }
        resumeOpener.finish()
        let resumed = try await waitForNext(after: paused, "the resume follows it")
        XCTAssertEqual(resumed.state.phase, .standby)
        XCTAssertNil(resumed.state.paused, "the Island stayed paused")
        XCTAssertNil(resumed.state.voiceNote, "the resume brought back the ring that ran out")
    }

    // MARK: - A ring update queued behind a slow write (#1428)

    /// A ring update waits behind a slow write while a recording starts, the ring runs out
    /// and the recording is cancelled. The slow write lands last, with an older ring: the
    /// update behind it must still be sent, to correct it, and must not bring back the ring
    /// it was queued with.
    func testAQueuedRingUpdateDoesNotBringBackARingThatRanOut() async throws {
        try await letTheEarlierWritesThrough()
        let slow: [VoiceNoteSegment] = [.pending], ranOut: [VoiceNoteSegment] = [.ready]
        let writes = HeldWrites()
        defer { writes.releaseAll() }
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: slow))
        try await waitUntil("the slow write is held") { writes.contexts.count == 1 }
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: ranOut))

        manager.transitionToRecording()
        try await waitForPhase(.recording)
        manager.updateVoiceNote(nil)
        await manager.returnToStandby()
        try await waitForPhase(.standby)
        XCTAssertEqual(writes.contexts, ["content"], "the ring update did not wait behind the slow write")

        writes.release(0)
        let late = try await waitForContent("the slow write lands late") { $0.voiceNote?.segments == slow }
        writes.release(1)
        let next = try await waitForNext(after: late, "the update queued behind it is sent")
        XCTAssertEqual(next.state.phase, .standby)
        XCTAssertNil(next.state.voiceNote, "the ring that ran out came back after the cancel")
    }

    /// A ring update still queued when an alert is asked for is sent before it, without the
    /// alert's layout: that belongs to the alert alone. Nothing newer is asked for here: it
    /// would clear the layout this looks for.
    func testARingUpdateQueuedBeforeAnAlertDoesNotTakeItsLayout() async throws {
        try await letTheEarlierWritesThrough()
        let slow: [VoiceNoteSegment] = [.pending]
        let writes = HeldWrites()
        defer { writes.releaseAll() }
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: slow))
        try await waitUntil("the slow write is held") { writes.contexts.count == 1 }
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready, .pending]))
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready, .ready]), alert: true)

        writes.release(0)
        let first = try await waitForContent("the slow write lands") { $0.voiceNote?.segments == slow }
        writes.release(1)
        let update = try await waitForNext(after: first, "the ring update is sent")
        XCTAssertEqual(update.state.voiceNote?.isAlerting, false, "the ring update took the alert's layout")
        writes.release(2)
        let alerted = try await waitForNext(after: update, "the alert is sent")
        XCTAssertEqual(alerted.state.voiceNote?.isAlerting, true)
    }

    /// An update asked for right after an alert is held until the alert's window is over. It
    /// is asked for while an earlier write is still held, with no wait since the alert, so
    /// its window is open however slow the host is.
    func testAnUpdateAskedForRightAfterAnAlertWaitsForItsWindow() async throws {
        try await letTheEarlierWritesThrough()
        let writes = HeldWrites()
        defer { writes.releaseAll() }
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.pending]))
        try await waitUntil("the slow write is held") { writes.contexts.count == 1 }
        let newest: [VoiceNoteSegment] = [.ready, .pending]
        let requested = Date()
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready]), alert: true)
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: newest))
        writes.releaseAll()

        let alerted = try await waitForContent("the alert is sent") { $0.voiceNote?.isAlerting == true }
        let after = try await waitForNext(after: alerted, "the update asked for in the window", timeout: alertWindow + slack)
        XCTAssertEqual(writes.contexts, ["content", "alert", "held"], "the update did not wait for the alert's window")
        XCTAssertEqual(after.state.voiceNote?.segments, newest)
        XCTAssertGreaterThanOrEqual(after.sent.timeIntervalSince(requested), alertWindow - tolerance, "the alert was cut short")
    }

    // MARK: - An alert sent at once, behind a slow write (#1414)

    /// The alert waits 5 s in the queue, longer than its 4 s window. An update asked for
    /// meanwhile is sent once the alert had its window, counted from the alert's write.
    func testAnAlertSentAtOnceKeepsItsWindowAfterALongQueueWait() async throws {
        try await checkAnAlertSentAtOnceKeepsItsWindow { self.manager.delayVoiceNoteQueueForTests(5) }
    }

    /// Same when the alert's own ActivityKit call returns 5 s late.
    func testAnAlertSentAtOnceKeepsItsWindowAfterItsSlowWrite() async throws {
        try await checkAnAlertSentAtOnceKeepsItsWindow { self.manager.slowNextVoiceNoteWriteForTests(5, context: "alert") }
    }

    private func checkAnAlertSentAtOnceKeepsItsWindow(_ slowDownBy5Seconds: () -> Void) async throws {
        try await letTheEarlierWritesThrough()
        let newest: [VoiceNoteSegment] = [.ready, .pending]
        let requested = Date()
        slowDownBy5Seconds()
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready]), alert: true)
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: newest))

        let alerted = try await waitForContent("the alert is sent", timeout: 5 + slack) { $0.voiceNote?.isAlerting == true }
        let after = try await waitForNext(after: alerted, "the update asked for meanwhile", timeout: 5 + alertWindow + slack)
        XCTAssertEqual(after.state.voiceNote?.segments, newest)
        XCTAssertGreaterThanOrEqual(after.sent.timeIntervalSince(requested), 5 + alertWindow - tolerance, "the update went out right behind the alert")
    }

    /// The alert's expanded layout is cleared 6 s after its write returned, not after it was
    /// queued: 5 s in the queue leave it whole.
    func testAnAlertSentAtOnceKeepsItsLayoutAfterALongQueueWait() async throws {
        try await letTheEarlierWritesThrough()
        let requested = Date()
        manager.delayVoiceNoteQueueForTests(5)
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready]), alert: true)

        let alerted = try await waitForContent("the alert is sent", timeout: 5 + slack) { $0.voiceNote?.isAlerting == true }
        let reset = try await waitForNext(after: alerted, "the layout reset", timeout: 5 + layoutReset + slack)
        XCTAssertEqual(reset.state.voiceNote?.isAlerting, false)
        XCTAssertGreaterThanOrEqual(reset.sent.timeIntervalSince(requested), 5 + layoutReset - tolerance, "the layout was cleared early")
    }

    /// An update asked for more than 4 s after the alert was queued, while the alert still
    /// waits, is held too: a window counted from the queueing would be over.
    func testAnUpdateAskedForLateInTheQueueWaitIsHeld() async throws {
        let writes = try await holdASlowWrite()
        defer { writes.releaseAll() }
        let newest: [VoiceNoteSegment] = [.ready, .pending]
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready]), alert: true)
        // Longer than the window: a slower host only waits more.
        try await Task.sleep(for: .seconds(alertWindow + 0.5))
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: newest))
        let released = Date()
        writes.releaseAll()

        let alerted = try await waitForContent("the alert is sent") { $0.voiceNote?.isAlerting == true }
        let after = try await waitForNext(after: alerted, "the update asked for meanwhile", timeout: alertWindow + slack)
        XCTAssertEqual(writes.contexts, ["content", "alert", "held"])
        XCTAssertEqual(after.state.voiceNote?.segments, newest)
        XCTAssertGreaterThanOrEqual(after.sent.timeIntervalSince(released), alertWindow - tolerance, "the update went out right behind the alert")
    }

    /// A new batch discards the alert still in the queue. The alert is not sent, the ring
    /// update that waited behind it is, and the next one finds no window open.
    func testADiscardedAlertLeavesNoWindowOpen() async throws {
        let writes = try await holdASlowWrite()
        defer { writes.releaseAll() }
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready]), alert: true)
        manager.discardPendingVoiceNoteAlert()
        let newBatch: [VoiceNoteSegment] = [.ready, .pending], last: [VoiceNoteSegment] = [.ready, .ready]
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: newBatch))
        writes.releaseAll()

        _ = try await waitForContent("the new batch's ring is sent") { $0.voiceNote?.segments == newBatch }
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: last))
        _ = try await waitForContent("the next update is sent") { $0.voiceNote?.segments == last }
        XCTAssertEqual(writes.contexts, ["content", "held", "content"], "a window stayed open")
    }

    /// A second alert is queued behind the first. The first one's return must not open a
    /// window that runs out while the second still waits: an update asked for then is sent
    /// once the second alert had its own window, and nothing stays held after it.
    func testAReplacedAlertLeavesTheWindowToTheNewerOne() async throws {
        let writes = try await holdASlowWrite()
        defer { writes.releaseAll() }
        let second: [VoiceNoteSegment] = [.ready, .ready]
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready]), alert: true)
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: second), alert: true)
        writes.release(0)
        writes.release(1)
        try await waitUntil("the first alert returned") { writes.contexts.count == 3 }
        // Longer than a window the first alert's return would have opened.
        try await Task.sleep(for: .seconds(alertWindow + 0.5))
        let newest = second + [.pending], last = second + [.ready]
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: newest))
        let released = Date()
        writes.releaseAll()

        let alerted = try await waitForContent("the second alert is sent") {
            $0.voiceNote?.segments == second && $0.voiceNote?.isAlerting == true
        }
        let after = try await waitForNext(after: alerted, "the update asked for meanwhile", timeout: alertWindow + slack)
        XCTAssertEqual(after.state.voiceNote?.segments, newest)
        XCTAssertGreaterThanOrEqual(after.sent.timeIntervalSince(released), alertWindow - tolerance, "the update went out right behind the second alert")
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: last))
        _ = try await waitForContent("the next update is sent") { $0.voiceNote?.segments == last }
        XCTAssertEqual(writes.contexts, ["content", "alert", "alert", "held", "content"], "a window stayed open")
    }

    /// A second alert, queued while the first is being written, is discarded. The first one
    /// was sent: it keeps its window.
    func testADiscardedAlertDoesNotCutTheOneBeforeItShort() async throws {
        try await letTheEarlierWritesThrough()
        let writes = HeldWrites()
        defer { writes.releaseAll() }
        let newest: [VoiceNoteSegment] = [.ready, .pending]
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready]), alert: true)
        try await waitUntil("the first alert is about to be written") { writes.contexts == ["alert"] }
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready, .ready]), alert: true)
        manager.discardPendingVoiceNoteAlert()
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: newest))
        let released = Date()
        writes.releaseAll()

        let after = try await waitForContent("the new batch's ring is sent", timeout: alertWindow + slack) { $0.voiceNote?.segments == newest }
        XCTAssertEqual(writes.contexts, ["alert", "held"])
        XCTAssertGreaterThanOrEqual(after.sent.timeIntervalSince(released), alertWindow - tolerance, "the first alert was cut short")
    }

    /// The activity goes away with an alert in the queue, and its replacement starts with
    /// the ring in the alert's layout. The alert is dropped: the layout goes with it.
    func testADroppedAlertDoesNotLeaveItsLayoutOnTheReplacement() async throws {
        let writes = try await holdASlowWrite()
        defer { writes.releaseAll() }
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready]), alert: true)
        manager.stopStandbyActivity()
        try await waitUntil("the first activity ends") { self.liveActivity == nil }
        guard manager.startStandbyActivity().activityAvailable else {
            throw XCTSkip("ActivityKit could not start the replacement activity")
        }
        try await waitForPhase(.standby)
        shown = try ShownContent(of: XCTUnwrap(liveActivity))
        XCTAssertEqual(liveActivity?.content.state.voiceNote?.isAlerting, true)
        writes.releaseAll()

        let plain = try await waitForContent("the alert's layout goes") { $0.voiceNote?.isAlerting == false }
        XCTAssertEqual(plain.state.voiceNote?.segments, [.ready])
    }

    /// An alert waits behind a slow write while a recording starts, the ring runs out and
    /// the recording is cancelled. The alert must not bring that ring back. The pause is
    /// asked for last: once it shows, the alert was sent or dropped.
    func testAQueuedAlertDoesNotBringBackARingThatRanOut() async throws {
        let writes = try await holdASlowWrite()
        defer { writes.releaseAll() }
        let ranOut: [VoiceNoteSegment] = [.ready]
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: ranOut), alert: true)
        manager.transitionToRecording()
        try await waitForPhase(.recording)
        manager.updateVoiceNote(nil)
        await manager.returnToStandby()
        try await waitForPhase(.standby)
        manager.handleInterruptionBegan()
        writes.releaseAll()

        let last = try await waitForContent("the queue is empty", timeout: alertWindow + slack) { $0.paused == true }
        XCTAssertNil(last.state.voiceNote)
        XCTAssertFalse(try XCTUnwrap(shown).entries.contains { $0.state.voiceNote?.segments == ranOut }, "the alert brought back the ring that ran out")
    }

    // MARK: - The ring as it is when an update leaves the queue (#1428)

    /// The update held during an alert's window joins the queue behind a slow write, and the
    /// ring changes before it leaves: it shows the newest ring, not the one of its queueing.
    /// The slow write is an abandoned dictation's return to standby, which no window holds.
    ///
    /// The dictation's phases are shown before the alert is let go: each is sent from its own task,
    /// outside the queue, and ActivityKit drops a content that reaches it after a newer one
    /// (« Event is obsolete »). Sent with them, the alert was dropped in CI run 53130952601 (#1413).
    func testTheHeldUpdateShowsTheRingOfItsSend() async throws {
        try await letTheEarlierWritesThrough()
        let writes = HeldWrites()
        defer { writes.releaseAll() }
        let alerting: [VoiceNoteSegment] = [.ready], newest: [VoiceNoteSegment] = [.ready, .ready]
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: alerting), alert: true)
        try await waitUntil("the alert is about to be written") { writes.contexts == ["alert"] }
        manager.transitionToRecording()
        try await waitForPhase(.recording)
        manager.transitionToTranscribing()
        try await waitForPhase(.transcribing)
        manager.recoverFromAbandonedStage()
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready, .pending]))
        writes.release(0)
        let alerted = try await waitForContent("the alert is sent") { $0.voiceNote?.isAlerting == true }
        try await waitUntil("the held update joins the queue", timeout: alertWindow + slack) { writes.queued.last == "held" }
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: newest))

        writes.release(1)
        writes.release(2)
        try await waitUntil("the held update returned") { writes.contexts.count == 4 }
        XCTAssertEqual(writes.contexts, ["alert", "standby-abandoned", "held", "content"])
        // The update asked for last is still held back: only « held » can show its ring.
        let held = try await waitForNext(after: alerted, "the held update is sent") {
            $0.phase == .standby && $0.voiceNote?.segments != alerting
        }
        XCTAssertEqual(held.state.voiceNote?.segments, newest, "the held update showed an older ring")
    }

    /// Same for the alert's layout reset, behind the pause that waited for the window.
    func testTheLayoutResetShowsTheRingOfItsSend() async throws {
        try await letTheEarlierWritesThrough()
        let writes = HeldWrites()
        defer { writes.releaseAll() }
        let alerting: [VoiceNoteSegment] = [.ready], newest: [VoiceNoteSegment] = [.ready, .ready]
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: alerting), alert: true)
        manager.handleInterruptionBegan()
        writes.release(0)
        try await waitUntil("the layout reset joins the queue", timeout: layoutReset + slack) { writes.queued.last == "layoutReset" }
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: newest))

        writes.release(1)
        let paused = try await waitForContent("the pause is sent") { $0.paused == true }
        XCTAssertEqual(paused.state.voiceNote?.segments, alerting)
        writes.release(2)
        // The update asked for last is still held back: only the reset can show its ring.
        let reset = try await waitForNext(after: paused, "the layout reset is sent")
        XCTAssertEqual(writes.contexts.prefix(3), ["alert", "held", "layoutReset"])
        XCTAssertEqual(reset.state.voiceNote?.segments, newest, "the layout reset showed an older ring")
        XCTAssertEqual(reset.state.voiceNote?.isAlerting, false)
    }

    /// A ring update whose write is held, so that what is asked for next waits behind it.
    private func holdASlowWrite() async throws -> HeldWrites {
        try await letTheEarlierWritesThrough()
        let writes = HeldWrites()
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.pending]))
        try await waitUntil("the slow write is held") { writes.contexts.count == 1 }
        return writes
    }

    /// The test before may leave an alert's window open (4 s): an update asked for in it is
    /// sent when it closes. Let one through, so the queue is empty and the window closed.
    /// The ceiling is 30 s because the queue outlives a test, so a write of the test before
    /// that returns late holds this one back too (timed out at 10 s in CI run 52470587031).
    private func letTheEarlierWritesThrough() async throws {
        let drained: [VoiceNoteSegment] = [.pending, .pending]
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: drained))
        _ = try await waitForContent("the earlier writes are sent", timeout: 30) { $0.voiceNote?.segments == drained }
    }

    /// Holds each write sent from the update queue until the test releases it, by its
    /// place in the order, so the order does not depend on the host.
    @MainActor
    private final class HeldWrites {
        private(set) var contexts: [String] = []
        /// The updates that joined the queue since, written or not.
        private(set) var queued: [String] = []
        private var released: Set<Int> = []
        private var releasesAll = false

        init() {
            LiveActivityManager.voiceNoteUpdateQueuedForTests = { [self] in queued.append($0) }
            LiveActivityManager.beforeVoiceNoteWriteForTests = { [self] context in
                let place = contexts.count
                contexts.append(context)
                while !releasesAll && !released.contains(place) {
                    try? await Task.sleep(for: .milliseconds(10))
                }
            }
        }

        func release(_ place: Int) { released.insert(place) }
        func releaseAll() { releasesAll = true }
    }

    /// Same, but the engine comes back cold: the activity ends after the notice.
    func testAColdInterruptionEndWaitsForTheRefusalsDwell() async throws {
        try await driveToProcessing()
        manager.parkAwaitingOutcome()
        manager.handleInterruptionBegan()
        let requested = Date()
        manager.endWithResult(preview: preview, ending: .keptInDictus, afterParking: true)
        XCTAssertEqual(manager.settleAfterInterruption(engineWarm: false), "ended-after-dwell")

        try await waitForRefusal()
        let ended = try await waitForEnd("ended once the notice was read", timeout: dwell + slack)
        XCTAssertGreaterThanOrEqual(ended.timeIntervalSince(requested), dwell - tolerance, "the cold end ran under the notice")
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

        let requested = Date()
        manager.endWithResult(preview: preview, ending: .keptInDictus, afterParking: true)
        XCTAssertTrue(manager.isDictationShowing)

        let refusal = try await waitForRefusal()
        let standby = try await waitForNext(after: refusal, "the pill goes back to standby", timeout: dwell + slack)
        XCTAssertEqual(standby.state.phase, .standby)
        XCTAssertGreaterThanOrEqual(standby.sent.timeIntervalSince(requested), dwell - tolerance, "standby came back before the notice was read")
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
        let requested = Date()
        manager.endWithResult(preview: preview, ending: .keptInDictus, afterParking: true)
        XCTAssertEqual(manager.settleAfterInterruption(engineWarm: false), "ended-after-dwell")
        try await waitForRefusal()

        // The activity ending first times this wait out: the alert needs it a moment longer.
        let alerted = try await waitForDeferredAlert(timeout: dwell + slack)
        XCTAssertGreaterThanOrEqual(alerted.sent.timeIntervalSince(requested), dwell - tolerance, "the alert rang over the notice")

        let ended = try await waitForEnd("then the interruption's end is carried out", timeout: alertWindow + slack)
        XCTAssertGreaterThanOrEqual(ended.timeIntervalSince(requested), dwell + alertWindow - tolerance, "the end ran under the alert")
        assertStayed(alerted, until: ended, for: alertWindow, "the alert")
    }

    /// A ring update sent during the deferred alert's window is held, as for an alert
    /// fired at once (#620): sent right behind, it would take the expansion away.
    func testARingUpdateDuringTheDeferredAlertWindowIsHeld() async throws {
        try await driveToProcessing()
        manager.parkAwaitingOutcome()
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready]), alert: true)
        manager.endWithResult(preview: preview, ending: .keptInDictus, afterParking: true)
        await postEngineRelease()
        try await waitForTheDwellToEnd(timeout: dwell + slack)
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready, .pending]))

        let alert = try await waitForDeferredAlert(timeout: slack)
        XCTAssertEqual(alert.state.voiceNote?.segments, [.ready])
        // The held ring, or the end the release asked for: whichever the window lets out.
        let ended = try await waitForEnd("the release is carried out", timeout: alertWindow + slack)
        let next = try XCTUnwrap(shown).entries.first { $0.index > alert.index }
        assertStayed(alert, until: min(next?.sent ?? ended, ended), for: alertWindow, "the alerting update")
    }

    /// The parked hand-off times out (or is cancelled) with a voice note alert waiting,
    /// and the inactivity timeout is Immediately: the alert fires, and the engine
    /// release that follows waits for its window instead of ending the activity under it.
    func testAnImmediatelyReleaseAfterTheWatchdogWaitsForTheAlertWindow() async throws {
        try await driveToProcessing()
        manager.parkAwaitingOutcome()
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready]), alert: true)

        let requested = Date()
        manager.endParking(firePendingAlert: true)
        await postEngineRelease()
        XCTAssertTrue(manager.holdsDwellBackgroundTask, "the release is deferred under a background task")

        try await waitForDeferredAlert(timeout: slack)

        let ended = try await waitForEnd("the release is carried out after the window", timeout: alertWindow + slack)
        XCTAssertGreaterThanOrEqual(ended.timeIntervalSince(requested), alertWindow - tolerance, "the release ended the activity under the alert")
        try await waitUntil("the background task is released") { !self.manager.holdsDwellBackgroundTask }
    }

    /// The user removes the activity (Live Activity off in Settings) while an end waits
    /// for the refusal's dwell: the hold is cleaned up and the background task released
    /// once that activity's end returned, not left until iOS expires it.
    func testStoppingTheActivityDuringADeferredEndReleasesTheBackgroundTask() async throws {
        try await driveToProcessing()
        manager.endWithResult(preview: preview, ending: .keptInDictus)
        NotificationCenter.default.post(name: .dictusWarmStateReleased, object: nil)
        try await waitUntil("the release is deferred under a background task") { self.manager.holdsDwellBackgroundTask }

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
        try await waitForPhase(.standby)
        for ready in 1...30 {
            manager.updateVoiceNote(VoiceNoteActivityContent(
                segments: Array(repeating: .ready, count: ready) + [.pending]
            ))
        }
        manager.endWithResult(preview: preview, ending: .keptInDictus, afterParking: true)

        let refusal = try await waitForRefusal(timeout: slack)
        let next = try await waitForNext(after: refusal, "the pill goes back to standby", timeout: dwell + slack)
        XCTAssertEqual(next.state.phase, .standby)
        // By the dates the app sent them at: a ring update queued before the notice and
        // landing over it, however late, was sent before it.
        assertStayed(refusal, until: next.sent, for: dwell, "the notice")
    }

    /// An ordinary result, no hand-off: a voice note alert deferred during the dictation
    /// fires at the return to standby with its hold window, so a ring update right
    /// behind it is held instead of taking the expansion away (#620).
    func testTheAlertFiredAtAnOrdinaryReturnToStandbyKeepsItsWindow() async throws {
        try await driveToProcessing()
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready]), alert: true)
        let requested = Date()
        manager.endWithResult(preview: preview, ending: .result)
        try await waitForTheDwellToEnd(timeout: LiveActivityReadyEnding.result.displayDuration + slack)
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready, .pending]))

        let result = try await waitForContent("the result is shown") { $0.phase == .ready }
        XCTAssertFalse(result.state.isNotInserted)
        let alert = try await waitForNext(after: result, "the deferred alert follows the result")
        XCTAssertEqual(alert.state.phase, .standby)
        XCTAssertEqual(alert.state.voiceNote?.isAlerting, true)
        XCTAssertEqual(alert.state.voiceNote?.segments, [.ready])
        XCTAssertGreaterThanOrEqual(
            alert.sent.timeIntervalSince(requested), LiveActivityReadyEnding.result.displayDuration - tolerance,
            "the alert rang over the result"
        )
        let next = try await waitForNext(after: alert, "the window ends", timeout: alertWindow + slack)
        assertStayed(alert, until: next.sent, for: alertWindow, "the alerting update")
        try await waitForContent("the held update is sent") { $0.voiceNote?.segments == [.ready, .pending] }
    }

    /// An interruption begins during the refusal notice: the audio stops, and the
    /// activity ends once the notice was read, not under it.
    func testAnInterruptionBeginningDuringTheRefusalWaitsForItsDwell() async throws {
        try await driveToProcessing()
        let requested = Date()
        manager.endWithResult(preview: preview, ending: .keptInDictus)
        manager.handleInterruptionBegan()
        XCTAssertTrue(manager.hasLiveActivity, "the interruption ended the activity under the notice")
        XCTAssertTrue(manager.holdsDwellBackgroundTask, "the end is deferred under a background task")

        try await waitForRefusal()

        let ended = try await waitForEnd("ended once the notice was read", timeout: dwell + slack)
        XCTAssertGreaterThanOrEqual(ended.timeIntervalSince(requested), dwell - tolerance, "the interruption ended the activity under the notice")
        try await waitUntil("the background task is released") { !self.manager.holdsDwellBackgroundTask }
    }

    /// The ordinary result keeps what it had: an interruption ends it at once.
    func testAnInterruptionBeginningDuringAnOrdinaryResultEndsAtOnce() async throws {
        try await driveToProcessing()
        manager.endWithResult(preview: preview, ending: .result)
        manager.handleInterruptionBegan()
        XCTAssertFalse(manager.hasLiveActivity, "the end waited for the result")
        try await waitUntil("the interruption ends the activity") { self.liveActivity == nil }
    }

    /// The deferred alert is on screen (standby, its window open) when an interruption
    /// pauses the pill and settles cold: the end waits for the window.
    func testAColdSettlementDuringTheDeferredAlertWindowWaitsForIt() async throws {
        try await driveToProcessing()
        manager.parkAwaitingOutcome()
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready]), alert: true)
        let requested = Date()
        manager.endParking(firePendingAlert: true)
        manager.handleInterruptionBegan()
        XCTAssertEqual(manager.settleAfterInterruption(engineWarm: false), "ended-after-dwell")
        XCTAssertTrue(manager.holdsDwellBackgroundTask, "the end is deferred under a background task")
        XCTAssertTrue(manager.hasLiveActivity, "the cold settlement ended the activity under the alert")

        try await waitForDeferredAlert(timeout: slack)

        let ended = try await waitForEnd("the end is carried out after the window", timeout: alertWindow + slack)
        XCTAssertGreaterThanOrEqual(ended.timeIntervalSince(requested), alertWindow - tolerance, "the cold settlement ended the activity under the alert")
        try await waitUntil("the background task is released") { !self.manager.holdsDwellBackgroundTask }
    }

    /// The parked activity goes away and a new standby one starts before the keyboard's
    /// final post: the previous dictation's notice does not land on the replacement.
    func testADeferredOutcomeDoesNotLandOnAReplacementActivity() async throws {
        try await driveToProcessing()
        manager.parkAwaitingOutcome()
        manager.stopStandbyActivity()
        try await waitUntil("the parked activity ends") { self.liveActivity == nil }
        guard manager.startStandbyActivity().activityAvailable else {
            throw XCTSkip("ActivityKit could not start the replacement activity")
        }
        try await waitForPhase(.standby)

        manager.endWithResult(preview: preview, ending: .keptInDictus, afterParking: true)

        try await assertHolds("the parked notice landed on the replacement", for: 1) {
            self.liveActivity?.content.state.phase == .standby && self.liveActivity?.content.state.isNotInserted != true
        }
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
        try await waitForPhase(.standby)

        manager.endWithResult(preview: preview, ending: .keptInDictus, afterParking: true)
        try await assertHolds("the parked outcome landed on the recovered activity", for: 1) {
            self.liveActivity?.content.state.phase == .standby && self.liveActivity?.content.state.isNotInserted != true
        }
    }

    /// An interruption pauses the pill while the deferred alert is on screen: the pause
    /// is taken at once, but its content waits for the alert's window (#620).
    func testAPauseDuringTheDeferredAlertWindowWaitsForIt() async throws {
        try await driveToProcessing()
        manager.parkAwaitingOutcome()
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready]), alert: true)
        let requested = Date()
        manager.endParking(firePendingAlert: true)
        // Once the alert is shown: sent beside the alert's own write, a pause that did not
        // wait could land just before it and be covered, unseen. A stall here delays the
        // pause, which only makes the alert's time longer.
        try await waitForDeferredAlert(timeout: slack)
        manager.handleInterruptionBegan()

        let paused = try await waitForContent("the pause is shown once the window is over", timeout: alertWindow + slack) {
            $0.paused == true
        }
        XCTAssertGreaterThanOrEqual(paused.sent.timeIntervalSince(requested), alertWindow - tolerance, "the pause update was sent over the alert")
    }

    /// An alert fired at once schedules its layout reset 6 s later. A deferred alert
    /// sent before then (held 3 s in the queue) keeps its alert layout past that older
    /// reset, until its own, due 6 s after its write.
    func testAnOlderLayoutResetDoesNotClearALaterAlert() async throws {
        let requested = Date()
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready]), alert: true)
        manager.delayVoiceNoteQueueForTests(3)
        manager.parkAwaitingOutcome()
        let alerting: [VoiceNoteSegment] = [.ready, .ready]
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: alerting), alert: true)
        manager.endParking(firePendingAlert: true)

        let later = try await waitForContent("the later alert is sent", timeout: 3 + slack) {
            $0.voiceNote?.segments == alerting && $0.voiceNote?.isAlerting == true
        }
        let reset = try await waitForNext(after: later, "the later alert's own reset", timeout: layoutReset + slack) {
            $0.voiceNote?.isAlerting != true
        }
        XCTAssertGreaterThanOrEqual(reset.sent.timeIntervalSince(requested), 3 + layoutReset - tolerance, "the first alert's reset cleared the second one")
    }

    /// The deferred alert waits in the queue past 4 s (held 5 s, as a slow ActivityKit
    /// would). Its window, and the engine release that waits for it, count from when it
    /// is sent: counted from the queueing, the release would end the activity first.
    func testTheDeferredAlertWindowStartsWhenTheAlertIsSent() async throws {
        try await driveToProcessing()
        manager.parkAwaitingOutcome()
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready]), alert: true)
        let queued = Date()
        manager.delayVoiceNoteQueueForTests(5)
        manager.endParking(firePendingAlert: true)
        NotificationCenter.default.post(name: .dictusWarmStateReleased, object: nil)

        let alerted = try await waitForDeferredAlert(timeout: 5 + slack)
        XCTAssertGreaterThan(alerted.date.timeIntervalSince(queued), 4, "the alert waited past a window counted from the queueing")

        let ended = try await waitForEnd("then the release is carried out", timeout: alertWindow + slack)
        XCTAssertGreaterThanOrEqual(ended.timeIntervalSince(queued), 5 + alertWindow - tolerance, "the release ended the activity before the alert's window was over")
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
        let queued = Date()
        manager.endParking(firePendingAlert: true)
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready, .ready, .pending]))

        let alerted = try await waitForDeferredAlert(timeout: 5 + slack)
        XCTAssertGreaterThan(alerted.date.timeIntervalSince(queued), 4, "the alert waited in the queue past its window")

        XCTAssertEqual(alerted.state.voiceNote?.segments, alerting)
        let held = try await waitForNext(after: alerted, "the held update is sent", timeout: alertWindow + slack)
        XCTAssertGreaterThanOrEqual(held.sent.timeIntervalSince(queued), 5 + alertWindow - tolerance, "the held update went out right behind the alert")
    }

    /// A deferred alert queued on an activity that goes away is dropped. It must not
    /// release the hold of the replacement's deferred alert, still queued behind it: a
    /// ring update asked for meanwhile stays held until that alert's window is over.
    func testADroppedAlertLeavesTheReplacementsHoldAlone() async throws {
        let firstQueueHeld = Date()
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
        // Timer race: the ring update must be asked for after the first alert was
        // dropped (3 s into the queue) and while the replacement's alert still waits
        // behind its own 3 s, so halfway between the two.
        try await Task.sleep(for: .seconds(max(4.5 - Date().timeIntervalSince(firstQueueHeld), 0)))
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready, .ready, .pending]))

        // The replacement starts with the first alert's ring, still flagged: wait for
        // the second alert's own content.
        try await waitUntil("the replacement's alert is sent", timeout: 3 + slack) {
            self.liveActivity?.content.state.voiceNote?.segments == alerting
                && self.liveActivity?.content.state.voiceNote?.isAlerting == true
        }
        try await assertHolds("the ring update went out right behind the alert", for: 1.5) {
            self.liveActivity?.content.state.voiceNote?.isAlerting == true
                && self.liveActivity?.content.state.voiceNote?.segments == alerting
        }

        // The dropped alert did not re-arm the one the replacement already fired: the
        // next dictation's return to standby plays no second alert for that batch.
        try await waitUntil("the alert's layout resets", timeout: 6 + slack) {
            self.liveActivity?.content.state.voiceNote?.isAlerting == false
        }
        try await driveToProcessing()
        manager.endWithResult(preview: preview, ending: .result)
        let result = try await waitForContent("the result is shown") { $0.phase == .ready }
        let standby = try await waitForNext(after: result, "the pill goes back to standby")
        XCTAssertEqual(standby.state.phase, .standby)
        XCTAssertNotEqual(standby.state.voiceNote?.isAlerting, true, "the same batch alerted twice")
        try await assertHolds("the same batch alerted twice", for: 1) {
            self.liveActivity?.content.state.voiceNote?.isAlerting != true
        }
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
        let parked = Date()
        manager.parkAwaitingOutcome()
        try await waitForPhase(.standby)
        manager.endWithResult(preview: preview, ending: .keptInDictus, afterParking: true)
        let posted = Date()

        let shown = try await waitForRefusal(timeout: 4 + slack)
        XCTAssertGreaterThan(shown.date.timeIntervalSince(posted), 2, "the refusal was sent while the parked write was in flight")

        let standby = try await waitForNext(after: shown, "the pill goes back to standby", timeout: dwell + slack)
        XCTAssertEqual(standby.state.phase, .standby)
        XCTAssertGreaterThanOrEqual(standby.sent.timeIntervalSince(parked), 4 + dwell - tolerance, "the dwell ran before the refusal's write returned")
    }

    /// An alert fired at once schedules its layout reset 6 s later. A deferred alert
    /// queued before then, and sent after, keeps its layout: the older reset does not
    /// run while it waits and land right behind it.
    func testAnOlderLayoutResetDoesNotRunWhileALaterAlertWaits() async throws {
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready]), alert: true)
        // The later alert is queued before the first one's reset is due (6 s) and held in
        // the queue past it.
        let queued = Date()
        manager.delayVoiceNoteQueueForTests(8)
        manager.parkAwaitingOutcome()
        let alerting: [VoiceNoteSegment] = [.ready, .ready]
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: alerting), alert: true)
        manager.endParking(firePendingAlert: true)

        let later = try await waitForContent("the later alert is sent", timeout: 8 + slack) {
            $0.voiceNote?.segments == alerting && $0.voiceNote?.isAlerting == true
        }
        XCTAssertGreaterThan(later.date.timeIntervalSince(queued), layoutReset, "sent after the first alert's reset was due")
        let reset = try await waitForNext(after: later, "the later alert's own reset", timeout: layoutReset + slack) {
            $0.voiceNote?.isAlerting != true
        }
        XCTAssertGreaterThanOrEqual(reset.sent.timeIntervalSince(queued), 8 + layoutReset - tolerance, "the older reset cleared the later alert's layout")
    }

    /// An alert still in the queue when a hand-off parks waits for that hand-off's exit
    /// instead of ringing mid-polish. Parked straight from standby so the alert is still
    /// queued: a real dictation takes longer than the queue to drain here.
    func testAQueuedAlertWaitsWhileAHandoffIsParked() async throws {
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready]), alert: true)
        manager.parkAwaitingOutcome()
        try await assertHolds("the alert rang while parked", for: 1) {
            self.liveActivity?.content.state.voiceNote?.isAlerting != true
        }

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
        let requested = Date()
        manager.endWithResult(preview: preview, ending: .keptInDictus)
        try await waitForRefusal()
        NotificationCenter.default.post(name: .dictusWarmStateReleased, object: nil)

        let ended = try await waitForEnd("the activity ends once the dwell is over", timeout: 5 + dwell + slack)
        XCTAssertGreaterThanOrEqual(ended.timeIntervalSince(requested), 5 + dwell - tolerance, "the deferred end ran while the refusal's write was in flight")
    }

    /// Same for the alert a hand-off deferred: it lands at once, but its ActivityKit
    /// call returns 5 s later. Its window, and the engine release that waits for it,
    /// count from that return, not from before the write.
    func testTheDeferredAlertWindowAndItsEndWaitForItsWrite() async throws {
        try await driveToProcessing()
        manager.parkAwaitingOutcome()
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready]), alert: true)
        manager.slowNextVoiceNoteWriteForTests(5, context: "alert-after-handoff")
        let requested = Date()
        manager.endParking(firePendingAlert: true)
        NotificationCenter.default.post(name: .dictusWarmStateReleased, object: nil)
        try await waitForDeferredAlert(timeout: slack)

        let ended = try await waitForEnd("then the release is carried out", timeout: 5 + alertWindow + slack)
        XCTAssertGreaterThanOrEqual(ended.timeIntervalSince(requested), 5 + alertWindow - tolerance, "the release ended the activity while the alert's write was in flight")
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
        try await waitForDeferredAlert(timeout: slack)

        try await driveToProcessing()
        manager.parkAwaitingOutcome()
        let newer: [VoiceNoteSegment] = [.ready, .ready]
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: newer), alert: true)
        let requested = Date()
        manager.endParking(firePendingAlert: true)
        let alert = try await waitForContent("the newer alert lands", timeout: 3 + slack) {
            $0.voiceNote?.segments == newer && $0.voiceNote?.isAlerting == true
        }
        // The newer alert's call returns 8 s after it landed, and its own reset is due 6 s
        // after that: until then it keeps its layout, whatever the older alert's return
        // and reset do meanwhile.
        let reset = try await waitForNext(after: alert, "the newer alert's own reset", timeout: 8 + layoutReset + slack) {
            $0.voiceNote?.isAlerting != true
        }
        XCTAssertGreaterThanOrEqual(reset.sent.timeIntervalSince(requested), 8 + layoutReset - tolerance, "the older alert's return cleared the newer alert's layout")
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

        try await assertHolds("the discarded batch's alert was sent", for: 4.5) {
            self.liveActivity?.content.state.voiceNote?.isAlerting != true
        }
    }

    // MARK: - A media services reset (#1292)

    /// A media services reset during the refusal notice: the engine is rebuilt at once,
    /// and the activity ends once the notice was read, as for an interruption's `.began`.
    func testAMediaServicesResetDuringTheRefusalWaitsForItsDwell() async throws {
        try await driveToProcessing()
        let requested = Date()
        manager.endWithResult(preview: preview, ending: .keptInDictus)
        await postMediaServicesReset()
        XCTAssertTrue(manager.holdsDwellBackgroundTask, "the reset protects the notice")

        try await waitForRefusal()
        let ended = try await waitForEnd("the notice ends", timeout: dwell + slack)
        XCTAssertGreaterThanOrEqual(ended.timeIntervalSince(requested), dwell - tolerance)
        try await waitUntil("the background task is released") { !self.manager.holdsDwellBackgroundTask }
    }

    func testAMediaServicesResetDuringTheDeferredAlertWindowWaitsForIt() async throws {
        try await checkResetDuringAlert(releaseFirst: false)
    }

    func testAMediaServicesResetOverridesAWarmReleaseWaitingForTheAlert() async throws {
        try await checkResetDuringAlert(releaseFirst: true)
    }

    private func checkResetDuringAlert(releaseFirst: Bool) async throws {
        try await driveToProcessing()
        manager.parkAwaitingOutcome()
        manager.updateVoiceNote(VoiceNoteActivityContent(segments: [.ready]), alert: true)
        let requested = Date()
        let activity = try XCTUnwrap(liveActivity)
        manager.endParking(firePendingAlert: true)
        if releaseFirst {
            // Handled before the reset is posted: the other way round, the release would
            // not be the end already waiting that the reset must replace.
            await postEngineRelease()
            XCTAssertTrue(manager.holdsDwellBackgroundTask, "the release is deferred first")
        }
        await postMediaServicesReset()
        XCTAssertTrue(manager.holdsDwellBackgroundTask, "the alert is protected")

        try await waitForDeferredAlert(timeout: slack)
        let ended = try await waitForEnd("the alert ends", timeout: alertWindow + slack)
        XCTAssertGreaterThanOrEqual(ended.timeIntervalSince(requested), alertWindow - tolerance)
        try await waitUntil("the background task is released") { !self.manager.holdsDwellBackgroundTask }
        // An ended activity can still show the voice note ring on the Lock Screen.
        try await waitUntil("the reset dismisses the ring") { activity.activityState == .dismissed }
    }

    /// Nothing on screen to protect (the plain standby pill): the reset ends it at once.
    func testAMediaServicesResetOverThePlainStandbyEndsAtOnce() async throws {
        XCTAssertEqual(liveActivity?.content.state.phase, .standby)

        await postMediaServicesReset()
        try await waitUntil("the activity ends", timeout: 1) { self.liveActivity == nil }
        XCTAssertFalse(manager.hasLiveActivity)
        XCTAssertFalse(manager.holdsDwellBackgroundTask)
    }

    /// The post `UnifiedAudioEngine.handleMediaServicesReset()` sends, with no
    /// `handleInterruptionBegan()` before it.
    private func postMediaServicesReset() async {
        NotificationCenter.default.post(
            name: .dictusAudioSessionInterrupted, object: nil,
            userInfo: [UnifiedAudioEngine.interruptionCauseKey: DictationInterruptionCause.mediaServicesReset.rawValue]
        )
        await letTheObserversRun()
    }

    // MARK: - Helpers

    /// The post `UnifiedAudioEngine.releaseWarmState` sends, once the manager took it.
    private func postEngineRelease() async {
        NotificationCenter.default.post(name: .dictusWarmStateReleased, object: nil)
        await letTheObserversRun()
    }

    /// The manager's observers hop through a main-actor `Task`: give them their turn. The
    /// caller asserts what the handler did, so an order that did not hold fails the test.
    private func letTheObserversRun() async {
        await Task { @MainActor in }.value
    }

    private var liveActivity: Activity<DictusLiveActivityAttributes>? {
        Activity<DictusLiveActivityAttributes>.activities.first { $0.activityState == .active }
    }

    /// Each transition sends its own update, and two sent back to back can land out of
    /// order: wait until ActivityKit shows each phase before the next.
    private func driveToProcessing() async throws {
        shown = try ShownContent(of: XCTUnwrap(liveActivity))
        manager.transitionToRecording()
        try await waitForPhase(.recording)
        manager.transitionToTranscribing()
        try await waitForPhase(.transcribing)
        manager.transitionToProcessing()
        try await waitForPhase(.processing)
    }

    @discardableResult
    private func waitForPhase(_ phase: DictusLiveActivityAttributes.Phase,
                              timeout: TimeInterval? = nil) async throws -> Date {
        try await waitUntil("the activity shows \(phase)", timeout: timeout ?? slack) {
            self.liveActivity?.content.state.phase == phase
        }
    }

    /// The notice was shown, whether or not it still is.
    @discardableResult
    private func waitForRefusal(timeout: TimeInterval? = nil) async throws -> ShownContent.Entry {
        try await waitForContent("the refusal is shown", timeout: timeout) { $0.isNotInserted }
    }

    /// The deferred voice note alert rang on the return to standby, whether or not its
    /// window is still open.
    @discardableResult
    private func waitForDeferredAlert(timeout: TimeInterval) async throws -> ShownContent.Entry {
        try await waitForContent("the deferred alert fired on standby", timeout: timeout) {
            $0.phase == .standby && $0.voiceNote?.isAlerting == true
        }
    }

    /// The first content in the record that matches.
    @discardableResult
    private func waitForContent(_ what: String, timeout: TimeInterval? = nil,
                                _ matches: (DictusLiveActivityAttributes.ContentState) -> Bool) async throws -> ShownContent.Entry {
        let shown = try XCTUnwrap(shown)
        try await waitUntil(what, timeout: timeout) { shown.entries.contains { matches($0.state) } }
        return try XCTUnwrap(shown.entries.first { matches($0.state) })
    }

    /// The first content shown after `entry` that matches (any, by default): how long a
    /// notice or an alert stayed up.
    @discardableResult
    private func waitForNext(after entry: ShownContent.Entry, _ what: String,
                             timeout: TimeInterval? = nil,
                             _ matches: (DictusLiveActivityAttributes.ContentState) -> Bool = { _ in true }) async throws -> ShownContent.Entry {
        let shown = try XCTUnwrap(shown)
        func next() -> ShownContent.Entry? { shown.entries.first { $0.index > entry.index && matches($0.state) } }
        try await waitUntil(what, timeout: timeout) { next() != nil }
        return try XCTUnwrap(next())
    }

    /// When the activity ended, as the record dated it. The date is not that of the look
    /// that finds it: a stalled main thread looks late, and an activity ended at once
    /// would then seem to have lasted.
    private func waitForEnd(_ what: String, timeout: TimeInterval) async throws -> Date {
        let shown = try XCTUnwrap(shown)
        try await waitUntil(what, timeout: timeout) { shown.endDate != nil && self.liveActivity == nil }
        return try XCTUnwrap(shown.endDate)
    }

    /// The ready ending's own timer ran out: the pill is back on standby and the deferred
    /// alert is sent, or queued to be. Both change in one turn of the main actor.
    private func waitForTheDwellToEnd(timeout: TimeInterval) async throws {
        try await waitUntil("the dwell ends by itself", timeout: timeout) { !self.manager.isDictationShowing }
    }

    /// `end`, when the app sent what replaced `entry` or ended the activity, came `minimum`
    /// after it sent `entry`. The app counts from when that write returned, which is later.
    private func assertStayed(_ entry: ShownContent.Entry, until end: Date, for minimum: TimeInterval, _ what: String,
                              file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertGreaterThanOrEqual(end.timeIntervalSince(entry.sent), minimum - tolerance,
                                    "\(what) was cut short", file: file, line: line)
    }

    /// Poll a condition every 50 ms, failing the test after `timeout` seconds' worth of
    /// looks. Returns when the condition was observed, which can be later than the
    /// transition.
    ///
    /// WHY looks and not a deadline (#1391, #1402): a main thread stalled past a deadline
    /// fails a condition it was never given a turn to reach. On an idle Mac the ceiling
    /// is the same. All the waits of a test also share `ScreenWait`'s limit in time.
    @discardableResult
    private func waitUntil(_ what: String, timeout: TimeInterval? = nil,
                           _ condition: () -> Bool) async throws -> Date {
        // One look before the first pause, then one after each.
        try await wait.until(what, looks: Int((timeout ?? slack) / 0.05) + 1, condition)
        return Date()
    }

    /// Check a condition every 50 ms for `seconds`, failing at the first miss: for what
    /// must not happen. Each window starts at an observed state and ends before the
    /// next legitimate change, so a slower host checks less, never fails falsely.
    private func assertHolds(_ what: String, for seconds: TimeInterval, _ condition: () -> Bool,
                             file: StaticString = #filePath, line: UInt = #line) async throws {
        let deadline = Date().addingTimeInterval(seconds)
        repeat {
            guard condition() else {
                XCTFail(what, file: file, line: line)
                return
            }
            try await Task.sleep(for: .milliseconds(50))
        } while Date() < deadline
    }
}

/// Every content an activity showed, in order, with when it came, and when the activity
/// ended. Written off the main actor, so nothing is missed or dated late while the main
/// thread is stalled.
private final class ShownContent: Sendable {
    struct Entry: Sendable {
        let index: Int
        /// When it reached the test.
        let date: Date
        /// When the app sent it, or queued it to be. Exact on any host: the app writes it in
        /// the content, as its stale date.
        let sent: Date
        let state: DictusLiveActivityAttributes.ContentState
    }

    /// `LiveActivityManager.staleInterval`, checked in `setUp()`.
    static let staleInterval: TimeInterval = 30

    private struct Record {
        var entries: [Entry] = []
        var endDate: Date?
    }

    private let recorded: OSAllocatedUnfairLock<Record>
    private let recordings: [Task<Void, Never>]

    init(of activity: Activity<DictusLiveActivityAttributes>) {
        let recorded = OSAllocatedUnfairLock(initialState: Record())
        self.recorded = recorded
        recordings = [
            Task.detached(priority: .high) {
                for await content in activity.contentUpdates {
                    let date = Date()
                    // Only an activity's final content has no stale date.
                    let sent = content.staleDate?.addingTimeInterval(-Self.staleInterval) ?? date
                    recorded.withLock {
                        $0.entries.append(Entry(index: $0.entries.count, date: date, sent: sent, state: content.state))
                    }
                }
            },
            Task.detached(priority: .high) {
                for await state in activity.activityStateUpdates where state == .ended || state == .dismissed {
                    let date = Date()
                    recorded.withLock { $0.endDate = $0.endDate ?? date }
                }
            }
        ]
    }

    deinit { recordings.forEach { $0.cancel() } }

    var entries: [Entry] { recorded.withLock { $0.entries } }
    /// The first end seen, nil while the activity is up.
    var endDate: Date? { recorded.withLock { $0.endDate } }
}
