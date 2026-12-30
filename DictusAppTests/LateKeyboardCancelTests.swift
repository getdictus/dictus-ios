// DictusAppTests/LateKeyboardCancelTests.swift
// A late keyboard cancel ends its own dictation and never publishes `idle` over a newer tap (#899).
import XCTest
import DictusCore
@testable import DictusApp

/// WHY a hosted app test: the cancel runs on `DictationCoordinator`, which is DictusApp's, and
/// what matters is every value of the App Group status it publishes, since the keyboard reads
/// the shared status at each `statusChanged`. A DictusCore test can only model those writes
/// (CodeRabbit on PR #1325); this one runs `handleKeyboardCancel`, the Darwin observer's body,
/// and records each status `updateStatus` publishes (`sharedStatusPublished`).
@MainActor
final class LateKeyboardCancelTests: XCTestCase {

    private var published: [DictationStatus] = []
    private var savedDefaults: [String: Any] = [:]
    private static let touchedKeys = [
        SharedKeys.modelReady, SharedKeys.hasCompletedOnboarding, SharedKeys.dictationStatus,
        SharedKeys.keyboardRequestedAt, SharedKeys.modelLoadState
    ]

    override func setUp() async throws {
        for key in Self.touchedKeys { savedDefaults[key] = AppGroup.defaults.object(forKey: key) }
        DictationCoordinator.sharedStatusPublished = { [weak self] status in
            MainActor.assumeIsolated { self?.published.append(status) }
        }
    }

    override func tearDown() async throws {
        DictationCoordinator.sharedStatusPublished = nil
        DictationCoordinator.applicationState = { UIApplication.shared.applicationState }
        DictationCoordinator.shared.pendingColdStartDictation = nil
        DictationCoordinator.shared.endMicrophonePreparation()
        DictationCoordinator.shared.resetStatus()
        for key in Self.touchedKeys { AppGroup.defaults.set(savedDefaults[key], forKey: key) }
        for key in [SharedKeys.keyboardRequestID, SharedKeys.cancelledRequestID] {
            AppGroup.defaults.removeObject(forKey: key)
        }
        AppGroup.defaults.set(false, forKey: SharedKeys.cancelRequested)
    }

    /// Dictation A1 transcribing for keyboard request A1, then ✕ on A1 and a mic tap A2,
    /// all handled late: the stop first, the cancel after the new tap was written.
    private func transcribeA1ThenCancelAndTapA2() {
        let coordinator = DictationCoordinator.shared
        let defaults = AppGroup.defaults
        KeyboardDictationRequest.markRequested(in: defaults, requestID: "A1")
        coordinator.recordKeyboardRequest(for: .keyboard)
        coordinator.enterTranscription(audioSeconds: 5)
        KeyboardDictationRequest.markCancelled(in: defaults)
        KeyboardDictationRequest.markRequested(in: defaults, requestID: "A2")
        published = []
    }

    func testALateCancelEndsA1AndPublishesOnlyRequestedForA2() {
        transcribeA1ThenCancelAndTapA2()
        let coordinator = DictationCoordinator.shared

        coordinator.handleKeyboardCancel()

        XCTAssertEqual(coordinator.status, .idle, "A1's transcription is cancelled")
        XCTAssertEqual(published, [.requested],
                       "one publish, never idle: the keyboard could read idle and drop A2")
        XCTAssertEqual(AppGroup.defaults.string(forKey: SharedKeys.dictationStatus),
                       DictationStatus.requested.rawValue)
    }

    func testACancelOnTheLatestRequestPublishesIdle() {
        let coordinator = DictationCoordinator.shared
        let defaults = AppGroup.defaults
        KeyboardDictationRequest.markRequested(in: defaults, requestID: "A1")
        coordinator.recordKeyboardRequest(for: .keyboard)
        coordinator.enterTranscription(audioSeconds: 5)
        KeyboardDictationRequest.markCancelled(in: defaults)
        published = []

        coordinator.handleKeyboardCancel()

        XCTAssertEqual(coordinator.status, .idle)
        XCTAssertEqual(defaults.string(forKey: SharedKeys.dictationStatus), DictationStatus.idle.rawValue)
        XCTAssertEqual(published, [.idle])
    }

    // MARK: - A new tap behind a cancelled dictation, whatever comes first (#933)

    private enum Delivery: String { case start, cancel, url }

    /// What the app does with each of the three things the keyboard sent.
    private func deliver(_ delivery: Delivery) {
        let coordinator = DictationCoordinator.shared
        switch delivery {
        case .start: coordinator.startKeyboardDictationUnlessBeforeOnboarding(appState: .inactive)
        case .cancel: coordinator.handleKeyboardCancel()
        case .url:
            // `DictusApp.handleIncomingURL`
            guard !coordinator.refusesDictateURL(intent: .record) else { return }
            coordinator.startDictation(fromURL: true, origin: .keyboard)
        }
    }

    /// How the keyboard calls a dictation off: ✕, or giving up on a recording it believes dead.
    /// `unnamed` is a cancel with no request id: none was known, or a version of Dictus from before
    /// #1457 gave up and left it behind.
    private enum CallOff: String, CaseIterable { case cross, givenUp, unnamed }

    private func callOff(_ way: CallOff) {
        let defaults = AppGroup.defaults
        switch way {
        case .cross: KeyboardDictationRequest.markCancelled(in: defaults)
        case .givenUp:
            // What `KeyboardState.reconcileAbandonedDictation` calls, then `forceResetToIdle`.
            KeyboardDictationRequest.markGivenUp(in: defaults)
            defaults.set(DictationStatus.idle.rawValue, forKey: SharedKeys.dictationStatus)
        case .unnamed:
            KeyboardDictationRequest.markCancelled(in: defaults)
            defaults.removeObject(forKey: SharedKeys.cancelledRequestID)
        }
    }

    /// Dictation A1 under way in `status`, called off by the keyboard, then a mic tap A2.
    /// Returns the id of A2, a new one each time as in the keyboard: a refusal is remembered by id.
    private func callOffA1ThenTapA2(in status: DictationStatus, by way: CallOff) -> String {
        beginA1(in: status, origin: .keyboard)
        callOff(way)
        return tapA2()
    }

    /// - Parameter isTapped: `false` leaves the keyboard's latest request as it is, for a dictation
    ///   started in the app.
    private func beginA1(in status: DictationStatus, origin: DictationOrigin, isTapped: Bool = true) {
        let coordinator = DictationCoordinator.shared
        let defaults = AppGroup.defaults
        defaults.set(true, forKey: SharedKeys.modelReady)
        defaults.set(true, forKey: SharedKeys.hasCompletedOnboarding)
        defaults.removeObject(forKey: SharedKeys.modelLoadState)
        DictationCoordinator.applicationState = { .inactive }
        coordinator.pendingColdStartDictation = nil
        coordinator.endMicrophonePreparation()
        coordinator.resetStatus()
        coordinator.releaseWarmEngine(reason: "idleTimeout")
        if isTapped { KeyboardDictationRequest.markRequested(in: defaults, requestID: UUID().uuidString) }
        coordinator.recordKeyboardRequest(for: origin)
        if status == .recording { coordinator.updateStatus(.recording) } else { coordinator.enterTranscription(audioSeconds: 5) }
    }

    private func tapA2() -> String {
        let newTap = UUID().uuidString
        KeyboardDictationRequest.markRequested(in: AppGroup.defaults, requestID: newTap)
        return newTap
    }

    private let orders: [[Delivery]] = [
        [.cancel, .start, .url], [.start, .cancel, .url], [.start, .url, .cancel],
        [.cancel, .url, .start], [.url, .cancel, .start], [.url, .start, .cancel]
    ]

    func testTheNewTapStartsInEveryOrder() { assertTheNewTapStartsInEveryOrder(after: .cross) }

    /// The keyboard gave up on A1, then the user tapped the mic again (#1457).
    func testTheNewTapStartsInEveryOrderAfterTheKeyboardGaveUp() { assertTheNewTapStartsInEveryOrder(after: .givenUp) }

    private func assertTheNewTapStartsInEveryOrder(after way: CallOff) {
        for status in [DictationStatus.recording, .transcribing] {
            for order in orders {
                let context = "A1 \(status.rawValue), \(way.rawValue), \(order.map(\.rawValue))"
                let newTap = callOffA1ThenTapA2(in: status, by: way)

                order.forEach(deliver)

                assertStarts(newTap, context)
            }
        }
    }

    private func assertStarts(_ tap: String, _ context: String) {
        let coordinator = DictationCoordinator.shared
        XCTAssertEqual(coordinator.liveKeyboardRequestID, tap, context)
        XCTAssertEqual(coordinator.pendingColdStartDictation, coordinator.dictationGeneration, context)
        XCTAssertEqual(AppGroup.defaults.string(forKey: SharedKeys.dictationStatus),
                       DictationStatus.requested.rawValue, "the keyboard still waits, \(context)")
        var starts = 0
        coordinator.runParkedStartOnActivation(release: {}, start: { starts += 1 })
        XCTAssertEqual(starts, 1, "it records, \(context)")
    }

    /// The cancel of A1 names no request, so the rule from before #899 stays: it ends A2 too. What
    /// comes after the cancel must still be taken up, and the tap after A2 must start.
    func testAfterACancelWithNoRequestNothingIsRefusedForGood() {
        let coordinator = DictationCoordinator.shared
        for status in [DictationStatus.recording, .transcribing] {
            for order in orders {
                let context = "A1 \(status.rawValue), no request, \(order.map(\.rawValue))"
                _ = callOffA1ThenTapA2(in: status, by: .unnamed)
                var sessionAtCancel = 0
                for delivery in order {
                    deliver(delivery)
                    if delivery == .cancel { sessionAtCancel = coordinator.dictationGeneration }
                }
                if order.last != .cancel {
                    XCTAssertGreaterThan(coordinator.dictationGeneration, sessionAtCancel, context)
                }

                // The start of A2 is dropped, or never was: the keyboard is back to idle.
                coordinator.runParkedStartOnActivation(release: {}, start: { XCTFail("A2 records now, \(context)") })
                coordinator.endMicrophonePreparation()
                let nextTap = tapA2()
                deliver(.start)
                deliver(.url)
                assertStarts(nextTap, "the next tap, \(context)")
            }
        }
    }

    /// A1 was started in the app, so the keyboard's latest request is an older one. Called off from
    /// the keyboard, its recording must end whatever comes first, or Dictus would go on recording and
    /// refuse every tap (#1457).
    func testARecordingStartedInTheAppEndsInEveryOrder() {
        let coordinator = DictationCoordinator.shared
        for way in CallOff.allCases {
            // With no id, the rule from before #899 ends a transcription too.
            for status in way == .unnamed ? [DictationStatus.recording, .transcribing] : [.recording] {
                for order in orders {
                    let context = "in-app A1 \(status.rawValue), \(way.rawValue), \(order.map(\.rawValue))"
                    _ = tapA2()
                    beginA1(in: status, origin: .app, isTapped: false)
                    callOff(way)
                    let newTap = tapA2()

                    order.forEach(deliver)

                    XCTAssertEqual(coordinator.status, .idle, "A1 is over, \(context)")
                    // A2 is refused while A1 runs, so it starts only if its URL comes after the cancel.
                    if way != .unnamed, order.last == .url || order.first == .cancel { assertStarts(newTap, context) }
                    coordinator.runParkedStartOnActivation(release: {}, start: {})
                    coordinator.endMicrophonePreparation()
                    let nextTap = tapA2()
                    deliver(.start)
                    deliver(.url)
                    assertStarts(nextTap, "the next tap, \(context)")
                }
            }
        }
    }

    /// The cancel of A1 comes late, or twice, with A2 tapped since and its flag still raised. What runs
    /// now is a transcription started in the app, or a retry: its text must not be thrown away.
    func testAnOutOfDateCancelEndsNoTranscriptionOrRetryInTheApp() {
        let coordinator = DictationCoordinator.shared
        for way in [CallOff.cross, .givenUp] {
            for status in [DictationStatus.transcribing, .processing] {
                for isRetry in [false, true] {
                    let context = "\(way.rawValue), \(status.rawValue), retry \(isRetry)"
                    _ = callOffA1ThenTapA2(in: .recording, by: way)
                    beginA1(in: .transcribing, origin: .app, isTapped: false)
                    coordinator.dictationRun = isRetry ? DictationRun(retrying: "kept") : nil
                    if status == .processing { coordinator.updateStatus(.processing) }
                    // `beginA1` ends A1 through the live coordinator, which lowers the flag.
                    AppGroup.defaults.set(true, forKey: SharedKeys.cancelRequested)
                    let session = coordinator.dictationGeneration
                    XCTAssertEqual(coordinator.isRetryUnderWay, isRetry, context)

                    deliver(.cancel)
                    deliver(.cancel)

                    XCTAssertEqual(coordinator.status, status, context)
                    XCTAssertEqual(coordinator.dictationGeneration, session, context)
                    coordinator.dictationRun = nil
                }
            }
        }
    }

    /// A dictation started in the app, with no new tap behind the cancel.
    func testADictationStartedInTheAppEndsWithNoNewTap() {
        let coordinator = DictationCoordinator.shared
        for way in CallOff.allCases {
            for status in [DictationStatus.recording, .transcribing] {
                _ = tapA2()
                beginA1(in: status, origin: .app, isTapped: false)
                callOff(way)
                published = []

                deliver(.cancel)

                XCTAssertEqual(coordinator.status, .idle, "\(way.rawValue), \(status.rawValue)")
                XCTAssertEqual(published, [.idle], "\(way.rawValue), \(status.rawValue)")
            }
        }
    }

    /// A cancel whose flag reads false leaves a transcription alone, with or without a new tap.
    func testATranscriptionIsKeptWhenTheFlagReadsFalse() {
        let coordinator = DictationCoordinator.shared
        for origin in [DictationOrigin.keyboard, .app] {
            for isNewTap in [false, true] {
                let context = "\(origin), new tap \(isNewTap)"
                _ = tapA2()
                beginA1(in: .transcribing, origin: origin, isTapped: origin == .keyboard)
                callOff(.givenUp)
                AppGroup.defaults.set(false, forKey: SharedKeys.cancelRequested)
                if isNewTap { _ = tapA2() }
                let session = coordinator.dictationGeneration

                if isNewTap { deliver(.start) }
                deliver(.cancel)
                if isNewTap { deliver(.url) }

                XCTAssertEqual(coordinator.status, .transcribing, context)
                XCTAssertEqual(coordinator.dictationGeneration, session, context)
            }
        }
    }

    /// The keyboard gave up on A1, then ✕ on A2, before or after Dictus handled A2.
    func testACrossOnTheNewTapStopsIt() {
        let coordinator = DictationCoordinator.shared
        for status in [DictationStatus.recording, .transcribing] {
            for order in orders {
                for isHandledFirst in [true, false] {
                    let context = "A1 \(status.rawValue), \(order.map(\.rawValue)), A2 handled first \(isHandledFirst)"
                    _ = callOffA1ThenTapA2(in: status, by: .givenUp)
                    if isHandledFirst { order.forEach(deliver) }
                    callOff(.cross)
                    if isHandledFirst { deliver(.cancel) } else { order.forEach(deliver) }

                    XCTAssertEqual(coordinator.status, .idle, context)
                    XCTAssertNil(coordinator.liveKeyboardRequestID, context)
                    XCTAssertEqual(AppGroup.defaults.string(forKey: SharedKeys.dictationStatus),
                                   DictationStatus.idle.rawValue, context)
                    coordinator.runParkedStartOnActivation(release: {}, start: { XCTFail("A2 records, \(context)") })
                }
            }
        }
    }

    /// The keyboard gives up on A1, then on A2 once A2 records: A2 ends too.
    func testGivingUpOnTheNewDictationEndsIt() {
        let coordinator = DictationCoordinator.shared
        _ = callOffA1ThenTapA2(in: .recording, by: .givenUp)
        orders[0].forEach(deliver)
        coordinator.updateStatus(.recording)
        callOff(.givenUp)

        deliver(.cancel)

        XCTAssertEqual(coordinator.status, .idle)
        XCTAssertNil(coordinator.liveKeyboardRequestID)
    }

    /// Dictus was dead when the keyboard gave up: the flag stays raised and no notification comes.
    /// The next dictation, or a retry, which serves no request either, must not be ended by a tap.
    func testAGiveUpDictusWasDeadForEndsNothingLater() {
        let coordinator = DictationCoordinator.shared
        for status in [DictationStatus.recording, .transcribing] {
            for origin in [DictationOrigin.keyboard, .app] {
                for order in [[Delivery.start, .url], [.url, .start]] {
                    let context = "\(status.rawValue), \(origin), \(order.map(\.rawValue))"
                    beginA1(in: .recording, origin: .keyboard)
                    callOff(.givenUp)
                    // The app starts again: nothing is live, the App Group is as the keyboard left it.
                    beginA1(in: status, origin: origin, isTapped: origin == .keyboard)
                    // `beginA1` ends A1 through the live coordinator, which lowers the flag.
                    AppGroup.defaults.set(true, forKey: SharedKeys.cancelRequested)
                    _ = tapA2()
                    let session = coordinator.dictationGeneration

                    order.forEach(deliver)

                    XCTAssertTrue(AppGroup.defaults.bool(forKey: SharedKeys.cancelRequested), context)
                    XCTAssertEqual(coordinator.status, status, context)
                    XCTAssertEqual(coordinator.dictationGeneration, session, context)
                    XCTAssertNil(coordinator.pendingColdStartDictation, context)
                }
            }
        }
    }

    /// A2 is refused, then called off with ✕: the cancel lifts the refusal, and A2 must still not start.
    func testARefusedTapCalledOffStartsNothing() {
        let coordinator = DictationCoordinator.shared
        for status in [DictationStatus.recording, .transcribing] {
            for order in [[Delivery.cancel, .url], [.url, .cancel]] {
                let context = "A1 \(status.rawValue), \(order.map(\.rawValue))"
                beginA1(in: status, origin: .keyboard)
                _ = tapA2()
                deliver(.start)
                XCTAssertEqual(coordinator.status, status, "A2 is refused, \(context)")
                KeyboardDictationRequest.markCancelled(in: AppGroup.defaults)
                published = []

                order.forEach(deliver)

                XCTAssertNil(coordinator.liveKeyboardRequestID, context)
                XCTAssertNil(coordinator.pendingColdStartDictation, context)
                XCTAssertEqual(coordinator.status, .idle, context)
                XCTAssertEqual(published, [.idle], context)
            }
        }
    }

    /// A flag left raised with no id, and no notification to come, by a version of Dictus from before
    /// #1457, says nothing about the dictation under way. Nor is a cancel that names another dictation about this one. A
    /// refused tap must not end what runs now.
    func testATapHandlesNoCancelThatDoesNotNameTheDictationUnderWay() {
        for cancelled in [nil, "another dictation"] { assertATapDoesNotHandle(cancelOf: cancelled) }
    }

    private func assertATapDoesNotHandle(cancelOf cancelled: String?) {
        let coordinator = DictationCoordinator.shared
        for status in [DictationStatus.recording, .transcribing] {
            for origin in [DictationOrigin.keyboard, .app] {
                for order in [[Delivery.start, .url], [.url, .start]] {
                    let context = "\(cancelled ?? "no id"), \(status.rawValue), \(origin), \(order.map(\.rawValue))"
                    beginA1(in: status, origin: origin)
                    KeyboardDictationRequest.markCancelled(in: AppGroup.defaults)
                    AppGroup.defaults.set(cancelled, forKey: SharedKeys.cancelledRequestID)
                    _ = tapA2()
                    let session = coordinator.dictationGeneration

                    order.forEach(deliver)

                    XCTAssertEqual(coordinator.status, status, context)
                    XCTAssertEqual(coordinator.dictationGeneration, session, context)
                    XCTAssertNil(coordinator.pendingColdStartDictation, context)
                }
            }
        }
    }

    /// A2 has ended A1 before its cancel arrives, which iOS may deliver more than once.
    func testA1EndsOnceWhenItsCancelArrivesAfterwards() {
        assertA1EndsOnce(after: .cross)
        assertA1EndsOnce(after: .givenUp)
    }

    private func assertA1EndsOnce(after way: CallOff) {
        let coordinator = DictationCoordinator.shared
        for status in [DictationStatus.recording, .transcribing] {
            let newTap = callOffA1ThenTapA2(in: status, by: way)
            published = []
            deliver(.start)
            deliver(.url)
            let session = coordinator.dictationGeneration

            deliver(.cancel)
            deliver(.cancel)

            XCTAssertEqual(published, [.requested], "one end, \(status.rawValue)")
            XCTAssertEqual(coordinator.dictationGeneration, session, status.rawValue)
            assertStarts(newTap, status.rawValue)
        }
    }

    /// The cancel of A1 comes when A2 already records.
    func testTheCancelOfA1DoesNotEndA2() {
        let coordinator = DictationCoordinator.shared
        for way in [CallOff.cross, .givenUp] {
            let newTap = callOffA1ThenTapA2(in: .recording, by: way)
            deliver(.start)
            deliver(.url)
            coordinator.updateStatus(.recording)

            deliver(.cancel)

            XCTAssertEqual(coordinator.status, .recording, way.rawValue)
            XCTAssertEqual(coordinator.liveKeyboardRequestID, newTap, way.rawValue)
        }
    }
}
