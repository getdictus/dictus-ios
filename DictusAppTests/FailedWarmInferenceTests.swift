// DictusAppTests/FailedWarmInferenceTests.swift
// A loaded model whose warm inference failed must not send every mic tap to the preparation screen (#1421).
import SwiftUI
import WhisperKit
import XCTest
@testable import DictusCore
@testable import DictusApp

/// WHY a hosted app test: the load, the warm inference, Home's decision and the preparation
/// screen are DictusApp's. Only the engine is the test's: no model is installed here.
///
/// `KeyboardState` belongs to the keyboard extension, which this target cannot import:
/// `keyboardDecision` gives `RecordTapRouting` what `KeyboardState.preparationDeferral()` reads.
@MainActor
final class FailedWarmInferenceTests: XCTestCase {
    private static let whisper = "openai_whisper-small"
    private static let parakeet = "parakeet-tdt-0.6b-v3"
    private static let nemotron = NemotronModelRepository.catalogueIdentifier
    private static let nano = CohereNanoModelRepository.catalogueIdentifier

    private static let keys = [
        SharedKeys.activeModel, SharedKeys.downloadedModels, SharedKeys.modelReady, SharedKeys.modelWarmth,
        SharedKeys.modelLoadState, SharedKeys.speechEngineChoice,
        SharedKeys.hasCompletedOnboarding, SharedKeys.lastVersionSeen
    ]
    private let coordinator = DictationCoordinator.shared
    private var stored: [String: Any] = [:]
    private var window: UIWindow?

    /// Counts its inferences, and can hold one or make it throw.
    private final class TestEngine: SpeechModelProtocol {
        let engineName = "Test"
        let isReady = true
        var inferenceFails = true
        var isHeld = false
        var duringInference: () -> Void = {}
        private(set) var inferences = 0
        private(set) var running = 0
        private(set) var mostAtOnce = 0

        func prepare(modelIdentifier: String) async throws {}
        func transcribe(audioSamples: [Float], language: String?) async throws -> SpeechTranscription {
            throw TranscriptionError.notReady
        }

        @MainActor
        func runWarmInference() async throws {
            inferences += 1
            running += 1
            mostAtOnce = max(mostAtOnce, running)
            defer { running -= 1 }
            while isHeld { try await Task.sleep(for: .milliseconds(20)) }
            duringInference()
            if inferenceFails { throw TranscriptionError.notReady }
        }
    }

    override func setUp() async throws {
        let defaults = AppGroup.defaults
        for key in Self.keys { stored[key] = defaults.object(forKey: key) }
        // The host app's own launch preload must be over: it is not the load under test.
        try await waitUntil("no load is running") { self.coordinator.modelLoadState != .loading }

        defaults.set(true, forKey: SharedKeys.modelReady)
        defaults.removeObject(forKey: SharedKeys.modelWarmth)
        defaults.removeObject(forKey: SharedKeys.speechEngineChoice)
        defaults.set(true, forKey: SharedKeys.hasCompletedOnboarding)
        WhatsNew.recordSeen()
        coordinator.resetStatus()
        coordinator.warmInferenceLedger = WarmInferenceLedger()
        coordinator.setModelLoadState(.idle, reason: "test")
    }

    override func tearDown() async throws {
        window?.isHidden = true
        window = nil
        // The coordinator must not go on naming a real model as loaded.
        _ = try? await load("no-model", TestEngine())
        coordinator.warmInferenceLedger = WarmInferenceLedger()
        coordinator.abandonedModel = nil
        coordinator.setModelLoadState(.idle, reason: "test")
        for key in Self.keys { AppGroup.defaults.set(stored[key], forKey: key) }
        let recorded = (stored[SharedKeys.downloadedModels] as? Data)
            .flatMap { try? JSONDecoder().decode([String].self, from: $0) } ?? []
        NotificationCenter.default.post(name: .dictusModelPreparationChanged, object: nil, userInfo: [
            "sender": "FailedWarmInferenceTests", "id": Self.whisper,
            "state": recorded.contains(Self.whisper) ? "ready" : "notDownloaded"
        ])
    }

    // MARK: - The loop

    /// The issue's chain on the real screen: two taps, and how many of them raised it.
    ///
    /// Whisper Small is recorded as downloaded with no file on disk, which its card accepts;
    /// a FluidAudio model would be in error, and the screen would show that instead.
    func testTwoMicTapsAfterAFailedWarmInferenceDoNotRaiseThePreparationScreen() async throws {
        try XCTSkipIf(ModelManager.hasCompleteFilesOnDisk(Self.whisper), "the model is really installed here")
        AppGroup.defaults.set(try JSONEncoder().encode([Self.whisper]), forKey: SharedKeys.downloadedModels)
        AppGroup.defaults.set(Self.whisper, forKey: SharedKeys.activeModel)
        // Before the load, as in the app: the screen only believes a state it has seen written.
        let root = try await showMainTabView()
        try await launch(Self.whisper, TestEngine())

        let first = try await tapTheMic(in: root)
        let second = try await tapTheMic(in: root)

        XCTAssertEqual([first, second], [false, false], "taps that raised the preparation screen")
    }

    /// Each model loads in turn, then the first again: its second failure changes nothing.
    func testAFailedWarmInferenceLetsBothMicsStartOnEveryFluidAudioModel() async throws {
        for model in [Self.parakeet, Self.nemotron, Self.nano, Self.parakeet] {
            let engine = TestEngine()
            try await launch(model, engine)

            XCTAssertEqual(engine.inferences, 1, model)
            XCTAssertEqual(coordinator.recordTapDecision, .startDictation, model)
            XCTAssertEqual(keyboardDecision, .startDictation, model)
        }
    }

    /// Whisper's load builds its own `WhisperKit`, so this runs its two steps on one that has
    /// no model: the warm inference, which really fails, and the publication.
    func testAFailedWhisperWarmInferenceLetsBothMicsStart() async throws {
        AppGroup.defaults.set(Self.whisper, forKey: SharedKeys.activeModel)
        let kit = try await WhisperKit(WhisperKitConfig(
            model: Self.whisper, modelFolder: "/no-model", verbose: false, prewarm: false, load: false, download: false
        ))

        _ = await coordinator.warmedWhisperKitEngine(for: kit, modelName: Self.whisper)
        XCTAssertNil(coordinator.warmInferenceLedger.warmModel, "the inference failed")
        XCTAssertEqual(coordinator.recordTapDecision, .presentPreparation, "nothing is published yet")

        coordinator.modelWasPublished(Self.whisper)
        XCTAssertEqual(coordinator.recordTapDecision, .startDictation)
        XCTAssertEqual(keyboardDecision, .startDictation)
    }

    /// A model deleted then downloaded again loses its record while its engine is still loaded:
    /// the load that ends the download finds the engine there and runs no inference.
    func testALoadedModelWithoutItsWarmRecordGetsItBack() async throws {
        let engine = TestEngine()
        engine.inferenceFails = false
        try await launch(Self.nemotron, engine)
        ModelWarmth.clearBeforeDownload(Self.nemotron, filesCompleteOnDisk: false)
        XCTAssertEqual(coordinator.recordTapDecision, .presentPreparation)

        coordinator.preloadActiveModel()
        try await waitUntil("the load ends") { self.coordinator.modelLoadState == .ready }

        XCTAssertEqual(coordinator.recordTapDecision, .startDictation)
        XCTAssertEqual(keyboardDecision, .startDictation)
        XCTAssertEqual(engine.inferences, 1)
    }

    // MARK: - What must not be recorded

    /// The user leaves the preparation and picks another model during the inference: the engine
    /// is discarded, whether its inference worked or not.
    func testADiscardedLoadIsNeverRecordedAsWarm() async throws {
        for inferenceFails in [false, true] {
            AppGroup.defaults.removeObject(forKey: SharedKeys.modelWarmth)
            AppGroup.defaults.set(Self.nemotron, forKey: SharedKeys.activeModel)
            let engine = TestEngine()
            engine.inferenceFails = inferenceFails
            engine.duringInference = {
                self.coordinator.modelLoadEpoch += 1
                AppGroup.defaults.set(Self.parakeet, forKey: SharedKeys.activeModel)
            }

            do {
                try await load(Self.nemotron, engine)
                XCTFail("the engine must be discarded")
            } catch {}

            XCTAssertNotEqual(coordinator.currentModelName, Self.nemotron)
            XCTAssertNil(ModelWarmth.record()[Self.nemotron], "inferenceFails=\(inferenceFails)")
        }
    }

    // MARK: - One load, one inference

    /// A mic tap, a return to the foreground and a dictation's own load all arrive during the
    /// inference, then again once it has failed.
    func testCallersDuringAndAfterTheInferenceStartNoOtherLoadOrInference() async throws {
        let engine = TestEngine()
        engine.isHeld = true
        var loads = 0
        AppGroup.defaults.set(Self.nemotron, forKey: SharedKeys.activeModel)
        let launch = Task {
            await self.coordinator.runLaunchPreload { onModelLoaded in
                try await self.load(Self.nemotron, engine) { loads += 1 }
                onModelLoaded(Self.nemotron)
                return Self.nemotron
            }
        }
        try await waitUntil("the inference runs") { engine.running == 1 }

        let dictation = Task { try await self.coordinator.ensureEngineReady() }
        let foreground = Task { await self.returnToForeground() }
        coordinator.preloadActiveModel()
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertEqual(coordinator.recordTapDecision, .presentPreparation, "still loading")
        engine.isHeld = false
        await launch.value
        await foreground.value
        try await dictation.value

        coordinator.preloadActiveModel()
        await returnToForeground()
        try await coordinator.ensureEngineReady()
        try await waitUntil("every load ends") { self.coordinator.modelLoadState == .ready }

        XCTAssertEqual(loads, 1)
        XCTAssertEqual(engine.inferences, 1)
        XCTAssertEqual(engine.mostAtOnce, 1)
        XCTAssertEqual(coordinator.recordTapDecision, .startDictation)
    }

    // MARK: - The load

    /// The real FluidAudio load with the test's engine in it: the locks, the warm inference, the
    /// publication.
    private func load(_ model: String, _ engine: TestEngine, onLoad: @escaping () -> Void = {}) async throws {
        try await coordinator.ensureFluidAudioEngineReady(
            modelName: model,
            component: "TestLoad",
            installedDirectory: { FileManager.default.temporaryDirectory },
            loadWarmedEngine: {
                onLoad()
                await self.coordinator.runWarmInference(on: engine, modelName: model)
                return engine
            }
        )
    }

    private func launch(_ model: String, _ engine: TestEngine) async throws {
        AppGroup.defaults.set(model, forKey: SharedKeys.activeModel)
        await coordinator.runLaunchPreload { onModelLoaded in
            try await self.load(model, engine)
            onModelLoaded(model)
            return model
        }
        XCTAssertEqual(coordinator.modelLoadState, .ready, model)
        XCTAssertEqual(coordinator.currentModelName, model)
    }

    /// Without the audio warm-up that follows the load: no test opens the microphone.
    private func returnToForeground() async {
        await coordinator.warmUpEngineOnForeground { onModelLoaded in
            try await self.coordinator.ensureEngineReady()
            onModelLoaded(Self.nemotron)
            return Self.nemotron
        }
    }

    private var keyboardDecision: RecordTapRouting.Decision {
        let defaults = AppGroup.defaults
        return RecordTapRouting.decide(
            dictationStatus: .idle,
            isModelDownloaded: defaults.bool(forKey: SharedKeys.modelReady),
            loadState: defaults.string(forKey: SharedKeys.modelLoadState).flatMap(ModelLoadState.init) ?? .idle,
            isModelWarm: ModelWarmth.isActiveModelWarm(
                defaults: defaults, systemVersion: UIDevice.current.systemVersion
            )
        )
    }

    // MARK: - The app on screen

    /// One tap: whether it raised the preparation screen, which is then left to close itself.
    /// A tap that starts a dictation stops at the decision: no test records.
    private func tapTheMic(in root: UIViewController) async throws -> Bool {
        guard coordinator.recordTapDecision == .presentPreparation else { return false }
        NotificationCenter.default.post(name: .dictusKeyboardPreparationRequested, object: nil)
        try await waitUntil("the screen is up") { Self.tabs(in: root) == nil }
        try await waitUntil("the screen closes itself") { Self.tabs(in: root) != nil }
        // The tabs come back before the screen has faded out (0.4 s).
        try await Task.sleep(for: .milliseconds(600))
        return true
    }

    private func showMainTabView() async throws -> UIViewController {
        let scene = try XCTUnwrap(
            UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        )
        let proStatus = ProStatusManager()
        let view = MainTabView()
            .environmentObject(coordinator)
            .environmentObject(proStatus)
            .environmentObject(SubscriptionManager(
                proStatus: proStatus, listensForUpdates: false, scansAtLaunch: false
            ))
            .environmentObject(TranscriptionHistoryStore.shared)
            .environmentObject(ProTrialCoordinator(proStatus: proStatus))
        let root = UIHostingController(rootView: view)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = root
        window.isHidden = false
        self.window = window
        try await waitUntil("the tabs are on screen") { Self.tabs(in: root) != nil }
        return root
    }

    /// SwiftUI draws the `TabView` with a `UITabBarController`.
    private static func tabs(in controller: UIViewController) -> UITabBarController? {
        controller as? UITabBarController ?? controller.children.lazy.compactMap(tabs).first
    }

    /// Looks every 50 ms, and ends the test if `condition` still fails after 200 looks:
    /// a stalled main thread uses up a deadline, not looks (#1402).
    private func waitUntil(_ what: String, _ condition: () -> Bool) async throws {
        var looksLeft = 200
        while !condition() {
            guard looksLeft > 0 else {
                XCTFail("timed out: \(what)")
                throw TimedOut()
            }
            looksLeft -= 1
            try await Task.sleep(for: .milliseconds(50))
        }
    }

    private struct TimedOut: Error {}
}
