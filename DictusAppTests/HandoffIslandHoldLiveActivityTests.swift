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
        guard manager.startStandbyActivity().activityAvailable else {
            throw XCTSkip("ActivityKit could not start a Live Activity on this simulator")
        }
        // The activity needs a moment before it accepts updates (see transitionToRecording).
        try await Task.sleep(for: .milliseconds(500))
    }

    override func tearDown() async throws {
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

        try await Task.sleep(for: .seconds(LiveActivityReadyEnding.keptInDictus.displayDuration))
        XCTAssertNil(liveActivity, "the activity ends once the notice was read")
        XCTAssertFalse(manager.hasLiveActivity)
    }

    /// The ordinary result keeps what it had: the release ends the activity at once.
    func testAnEngineReleaseStillEndsAnOrdinaryResultAtOnce() async throws {
        try await driveToProcessing()
        manager.endWithResult(preview: preview, ending: .result)
        NotificationCenter.default.post(name: .dictusWarmStateReleased, object: nil)

        try await Task.sleep(for: .milliseconds(500))
        XCTAssertFalse(manager.hasLiveActivity)
        XCTAssertNil(liveActivity)
    }

    // MARK: - Voice note alerts while parked

    /// Parked on standby, the pill counts as a dictation's for voice note alerts, so
    /// one that arrives waits instead of ringing mid-polish. The final ending keeps
    /// it waiting until its dwell is over, and the return to standby fires it.
    func testAParkedPillHoldsVoiceNoteAlertsUntilTheFinalEndingIsOver() async throws {
        try await driveToProcessing()

        manager.parkAwaitingOutcome()
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertEqual(liveActivity?.content.state.phase, .standby)
        XCTAssertTrue(manager.isDictationShowing, "a voice note alert would ring now")

        manager.endWithResult(preview: preview, ending: .keptInDictus, afterParking: true)
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertEqual(liveActivity?.content.state.phase, .ready)
        XCTAssertTrue(manager.isDictationShowing)

        try await Task.sleep(for: .seconds(LiveActivityReadyEnding.keptInDictus.displayDuration))
        XCTAssertEqual(liveActivity?.content.state.phase, .standby)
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

    // MARK: - Helpers

    private var liveActivity: Activity<DictusLiveActivityAttributes>? {
        Activity<DictusLiveActivityAttributes>.activities.first { $0.activityState == .active }
    }

    private func driveToProcessing() async throws {
        manager.transitionToRecording()
        try await Task.sleep(for: .milliseconds(300))
        manager.transitionToTranscribing()
        manager.transitionToProcessing()
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertEqual(liveActivity?.content.state.phase, .processing)
    }
}
