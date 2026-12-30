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

    /// Dictation A1 under way in `status`, called off by the keyboard, then a mic tap A2. ✕ names
    /// A1; the keyboard giving up on a recording it believes dead names none.
    /// Returns the id of A2, a new one each time as in the keyboard: a refusal is remembered by id.
    private func callOffA1ThenTapA2(in status: DictationStatus, requestKnown: Bool) -> String {
        beginA1(in: status, origin: .keyboard)
        KeyboardDictationRequest.markCancelled(in: AppGroup.defaults, requestKnown: requestKnown)
        return tapA2()
    }

    private func beginA1(in status: DictationStatus, origin: DictationOrigin) {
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
        KeyboardDictationRequest.markRequested(in: defaults, requestID: UUID().uuidString)
        coordinator.recordKeyboardRequest(for: origin)
        if status == .recording { coordinator.updateStatus(.recording) } else { coordinator.enterTranscription(audioSeconds: 5) }
    }

    private func tapA2() -> String {
        let newTap = UUID().uuidString
        KeyboardDictationRequest.markRequested(in: AppGroup.defaults, requestID: newTap)
        return newTap
    }

    func testTheNewTapStartsInEveryOrder() {
        let coordinator = DictationCoordinator.shared
        let orders: [[Delivery]] = [
            [.cancel, .start, .url], [.start, .cancel, .url], [.start, .url, .cancel],
            [.cancel, .url, .start], [.url, .cancel, .start], [.url, .start, .cancel]
        ]
        for status in [DictationStatus.recording, .transcribing] {
            for requestKnown in [true, false] {
                // The keyboard gives up on a recording. When DictusApp already transcribes it, the
                // cancel with no id could as well be an old one: only its notification counts.
                let isAmbiguous = status == .transcribing && !requestKnown
                for order in orders where !isAmbiguous || order.first == .cancel {
                    let context = "A1 \(status.rawValue), \(requestKnown ? "✕" : "given up"), \(order.map(\.rawValue))"
                    let newTap = callOffA1ThenTapA2(in: status, requestKnown: requestKnown)

                    order.forEach(deliver)

                    XCTAssertEqual(coordinator.liveKeyboardRequestID, newTap, context)
                    XCTAssertEqual(coordinator.pendingColdStartDictation, coordinator.dictationGeneration, context)
                    XCTAssertEqual(AppGroup.defaults.string(forKey: SharedKeys.dictationStatus),
                                   DictationStatus.requested.rawValue, "the keyboard still waits for A2, \(context)")
                    var starts = 0
                    coordinator.runParkedStartOnActivation(release: {}, start: { starts += 1 })
                    XCTAssertEqual(starts, 1, "A2 records, \(context)")
                }
            }
        }
    }

    /// The keyboard gave up on a recording whose Dictus was dead: the flag stays raised, with no id
    /// and no notification to come. A refused tap must not end what runs now.
    func testATapDoesNotHandleAnOldCancel() {
        let coordinator = DictationCoordinator.shared
        let running: [(DictationStatus, DictationOrigin)] = [(.transcribing, .keyboard), (.transcribing, .app), (.recording, .app)]
        for (status, origin) in running {
            for order in [[Delivery.start, .url], [.url, .start]] {
                let context = "\(status.rawValue), \(origin), \(order.map(\.rawValue))"
                beginA1(in: status, origin: origin)
                KeyboardDictationRequest.markCancelled(in: AppGroup.defaults, requestKnown: false)
                _ = tapA2()
                let session = coordinator.dictationGeneration

                order.forEach(deliver)

                XCTAssertEqual(coordinator.status, status, context)
                XCTAssertEqual(coordinator.dictationGeneration, session, context)
                XCTAssertNil(coordinator.pendingColdStartDictation, context)
            }
        }
    }

    /// The cancel of A1 comes when A2 already records.
    func testTheCancelOfA1DoesNotEndA2() {
        let coordinator = DictationCoordinator.shared
        for requestKnown in [true, false] {
            let newTap = callOffA1ThenTapA2(in: .recording, requestKnown: requestKnown)
            deliver(.start)
            deliver(.url)
            coordinator.updateStatus(.recording)

            deliver(.cancel)

            XCTAssertEqual(coordinator.status, .recording, requestKnown ? "✕" : "given up")
            XCTAssertEqual(coordinator.liveKeyboardRequestID, newTap, requestKnown ? "✕" : "given up")
        }
    }
}
