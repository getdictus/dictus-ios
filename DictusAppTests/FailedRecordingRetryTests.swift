// DictusAppTests/FailedRecordingRetryTests.swift
// A dictation that fails leaves its audio and a message, and a retry never loses either (#933).
import Combine
import XCTest
@testable import DictusCore
@testable import DictusApp

/// WHY a hosted app test: what is kept, and when, is decided by `DictationCoordinator`. The
/// host has no speech model, so a retry here always fails, which is the case that matters:
/// the same broken model asked again.
@MainActor
final class FailedRecordingRetryTests: XCTestCase {

    private let coordinator = DictationCoordinator.shared
    private let store = FailedRecordingStore.shared
    private var historyWasOn = true
    private let speech = [Float](repeating: 0.1, count: 16_000 * 3)

    override func setUp() async throws {
        // Unsigned CI builds have no App Group container, so no log file to read back.
        PersistentLog.fileURLOverrideForTesting = FileManager.default.temporaryDirectory
            .appendingPathComponent("FailedRecordingRetryTests-\(UUID().uuidString).log")
        store.deleteAll()
        DictationErrorChannel.clear()
        RecoveredTranscriptionChannel.clear()
        historyWasOn = ProFeatureSwitches.shared.isOn(.history)
    }

    override func tearDown() async throws {
        ProFeatureSwitches.shared.set(.history, isOn: historyWasOn)
        PendingDictationChannel.clear()
        RecoveredTranscriptionChannel.clear()
        AppGroup.defaults.removeObject(forKey: SharedKeys.clearNumber)
        // Its timer would ring in a later test class, and end the Live Activity that one checks.
        coordinator.endPolishHandoff(abandonedAs: nil)
        coordinator.resetStatus()
        coordinator.dictationRun = nil
        DictationErrorChannel.clear()
        store.deleteAll()
        PersistentLog.flush()
        if let url = PersistentLog.fileURLOverrideForTesting { try? FileManager.default.removeItem(at: url) }
        PersistentLog.fileURLOverrideForTesting = nil
    }

    private func startTranscribing(_ samples: [Float]) {
        let run = DictationRun()
        run.samples = samples
        coordinator.dictationRun = run
        coordinator.enterTranscription(audioSeconds: Double(samples.count) / 16_000)
    }

    private func waitForFailure() async {
        for _ in 0..<3_000 where coordinator.status != .failed {
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTAssertEqual(coordinator.status, .failed)
    }

    func testAStuckTranscriptionKeepsTheRecordingAndSaysSo() {
        startTranscribing(speech)
        coordinator.endStuckStage()

        XCTAssertEqual(store.recordings.map(\.durationSeconds), [3])
        XCTAssertEqual(DictationErrorChannel.current, DictationFailureMessage.recordingKept)
        XCTAssertEqual(coordinator.retryableRecording, store.recordings.first)
    }

    func testAnEngineErrorKeepsTheRecordingAndNoWordsDoesNot() {
        let run = DictationRun()
        run.samples = speech

        XCTAssertEqual(coordinator.failureMessage(for: TranscriptionError.noSpeechDetected(context: "test"), of: run),
                       DictationFailureMessage.noWordsDetected)
        XCTAssertTrue(store.recordings.isEmpty)

        XCTAssertEqual(coordinator.failureMessage(for: NSError(domain: "com.apple.CoreML", code: 0), of: run),
                       DictationFailureMessage.recordingKept)
        XCTAssertEqual(store.recordings.count, 1)
    }

    /// The sentence that names the remedy wins over the one that says the audio is safe.
    func testAMissingModelKeepsTheRecordingAndItsOwnSentence() {
        let run = DictationRun()
        run.samples = speech
        let error = SpeechModelError.modelNotInstalled(identifier: "x")

        XCTAssertEqual(coordinator.failureMessage(for: error, of: run), error.errorDescription)
        XCTAssertEqual(store.recordings.count, 1)
    }

    func testACancelledDictationKeepsNothing() {
        startTranscribing(speech)
        coordinator.cancelDictation()

        XCTAssertTrue(store.recordings.isEmpty)
        XCTAssertNil(coordinator.retryableRecording)
    }

    func testARetryThatFailsKeepsTheOneRecordingAndSaysItFailed() async throws {
        let recording = try XCTUnwrap(store.keep(speech))
        coordinator.retryFailedRecording(recording)
        XCTAssertEqual(coordinator.status, .transcribing)

        await waitForFailure()

        XCTAssertEqual(store.recordings, [recording])
        XCTAssertNotNil(DictationErrorChannel.current)
        XCTAssertEqual(coordinator.retryableRecording, recording)
    }

    func testCancellingARetryKeepsTheRecording() throws {
        let recording = try XCTUnwrap(store.keep(speech))
        coordinator.retryFailedRecording(recording)
        coordinator.cancelDictation()

        XCTAssertEqual(coordinator.status, .idle)
        XCTAssertEqual(store.recordings, [recording])
    }

    func testARecordingThatCannotBeReadEndsOnAMessageAndLeavesTheList() throws {
        let recording = try XCTUnwrap(store.keep(speech))
        let folder = try XCTUnwrap(FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first)
        try FileManager.default.removeItem(at: folder.appendingPathComponent("FailedRecordings/\(recording.id)"))

        coordinator.retryFailedRecording(recording)

        XCTAssertEqual(coordinator.status, .failed)
        XCTAssertEqual(DictationErrorChannel.current, DictationFailureMessage.unexplainedFailure)
        XCTAssertTrue(store.recordings.isEmpty)
    }

    /// The dictation that failed last is still the current run: "Try again" must not retry it
    /// in place of the one chosen on Home.
    func testALostRecordingDoesNotOfferTheOneThatFailedBeforeIt() throws {
        let chosen = try XCTUnwrap(store.keep(speech))
        startTranscribing(speech)
        coordinator.endStuckStage()
        let failedLast = try XCTUnwrap(coordinator.retryableRecording)
        XCTAssertNotEqual(failedLast, chosen)
        try FileManager.default.removeItem(at: folder.appendingPathComponent(chosen.id))

        coordinator.retryFailedRecording(chosen)

        XCTAssertEqual(coordinator.status, .failed)
        XCTAssertNil(coordinator.retryableRecording)
        XCTAssertEqual(store.recordings, [failedLast])
    }

    /// A keyboard on screen types whatever `lastTranscription` holds, into the field open now.
    func testTheTextOfARetryStaysInTheApp() {
        AppGroup.defaults.removeObject(forKey: SharedKeys.lastTranscription)
        for (run, inAppGroup) in [(DictationRun(retrying: "a.wav"), nil), (DictationRun(), "Bonjour.")] {
            coordinator.dictationRun = run
            finish("Bonjour.")
            XCTAssertEqual(coordinator.lastResult?.trimmingCharacters(in: .whitespaces), "Bonjour.")
            XCTAssertEqual(AppGroup.defaults.string(forKey: SharedKeys.lastTranscription)?
                .trimmingCharacters(in: .whitespaces), inAppGroup)
        }
        AppGroup.defaults.removeObject(forKey: SharedKeys.lastTranscription)
    }

    private var policy: TranscriptionLanguagePolicy {
        TranscriptionLanguagePolicy(
            mode: .explicit(.french), keyboardLanguage: .french,
            engine: .parakeet, modelIdentifier: "parakeet-tdt-0.6b-v3"
        )
    }

    private func finish(_ text: String) {
        coordinator.finishInApp(
            outcome: PolishOutcome(text: text),
            transcript: DictationTranscript(engine: text, corrected: text),
            languagePolicy: policy,
            audioDuration: 3,
            session: coordinator.dictationGeneration
        )
    }

    /// What the passes of `stopDictation` make of the engine's words (#80, #1068, #1376).
    private var processed: DictationTranscript {
        DictationTranscript.corrected("Euh, j'ai vingt-trois euros, euh, demain.")
            .withSpokenNumbers(languageCode: "fr")
            .withoutHesitations(languageCode: "fr")
    }

    /// A retry goes through `stopDictation`, and what it leaves on disk is that text, not the
    /// engine's.
    func testTheTextKeptForARetryIsTheOneAfterThePasses() throws {
        ProFeatureSwitches.shared.set(.history, isOn: false)
        coordinator.dictationRun = DictationRun(retrying: try XCTUnwrap(store.keep(speech)).id)
        XCTAssertNotNil(processed.engineRaw)

        coordinator.finishInApp(
            outcome: PolishOutcome(text: processed.text), transcript: processed, languagePolicy: policy,
            audioDuration: 3, session: coordinator.dictationGeneration)

        let kept = try XCTUnwrap(store.texts.first?.text)
        XCTAssertTrue(kept.contains("23"), kept)
        XCTAssertFalse(kept.lowercased().contains("euh"), kept)
    }

    private func handOff(_ text: String) {
        coordinator.handOffToKeyboard(
            transcript: DictationTranscript(engine: text, corrected: text), languagePolicy: policy,
            smartMode: SmartModeResolution(mode: nil), audioDuration: 3, session: coordinator.dictationGeneration)
        addTeardownBlock { @MainActor in _ = UnclaimedHandoff.withdraw() }
    }

    private var folder: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("FailedRecordings")
    }

    /// Without History nothing else holds the text once the app is closed.
    func testWithoutHistoryARetrysTextIsOnDiskBeforeItsAudioGoes() throws {
        ProFeatureSwitches.shared.set(.history, isOn: false)
        let recording = try XCTUnwrap(store.keep(speech))
        let run = DictationRun(retrying: recording.id)
        coordinator.dictationRun = run

        finish("Un long texte retrouvé.")
        coordinator.forgetRetriedRecording(of: run)

        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        XCTAssertFalse(files.contains { $0.pathExtension == "wav" })
        XCTAssertTrue(files.contains { (try? String(contentsOf: $0, encoding: .utf8))?.contains("Un long texte retrouvé.") == true })

        let relaunched = FailedRecordingStore(directory: folder)
        XCTAssertEqual(relaunched.texts.map { $0.text.trimmingCharacters(in: .whitespaces) }, ["Un long texte retrouvé."])
        XCTAssertNil(VoiceNoteProcessor.shared.clearHistory())
        XCTAssertFalse(FileManager.default.fileExists(atPath: folder.path))
    }

    /// Killed between the text and the audio, with History on then off. The next launch deletes
    /// the audio, and a second retry of the same recording still saves its own text.
    func testTheNextLaunchDeletesTheAudioOfARetryCutShort() throws {
        let forced = PremiumFlags.debugProEntitlementForced
        PremiumFlags.debugProEntitlementForced = true
        defer {
            _ = VoiceNoteProcessor.shared.clearHistory()
            PremiumFlags.debugProEntitlementForced = forced
        }
        let history = TranscriptionHistoryStore.shared
        for isOn in [true, false] {
            ProFeatureSwitches.shared.set(.history, isOn: isOn)
            let recording = try XCTUnwrap(store.keep(speech))
            let id = try XCTUnwrap(FailedRecordingStore.uuid(of: recording.id))
            coordinator.dictationRun = DictationRun(retrying: recording.id)

            finish("Un long texte retrouvé.")
            XCTAssertEqual(history.record(id: id) != nil, isOn)
            let saved = history.records.count
            finish("Un autre essai.")
            XCTAssertEqual(history.records.count, isOn ? saved + 1 : saved)

            let relaunched = FailedRecordingStore(directory: folder)
            XCTAssertEqual(relaunched.recordings.map(\.id), [recording.id])
            relaunched.deleteTranscribed(isInHistory: history.isOnDisk(id:))
            XCTAssertTrue(relaunched.recordings.isEmpty, "history on: \(isOn)")
        }
    }

    func testATextThatCannotBeWrittenKeepsTheAudio() throws {
        ProFeatureSwitches.shared.set(.history, isOn: false)
        let recording = try XCTUnwrap(store.keep(speech))
        let run = DictationRun(retrying: recording.id)
        coordinator.dictationRun = run
        try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: folder.path)

        finish("Un long texte retrouvé.")
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path)
        coordinator.forgetRetriedRecording(of: run)

        XCTAssertEqual(store.recordings, [recording])
        XCTAssertTrue(store.texts.isEmpty)
    }

    /// The device locked again, or a passing disk error: the audio is still good.
    func testAPassingReadErrorKeepsTheRecording() throws {
        let recording = try XCTUnwrap(store.keep(speech))
        let path = folder.appendingPathComponent(recording.id).path
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: path)

        coordinator.retryFailedRecording(recording)

        XCTAssertEqual(coordinator.status, .failed)
        XCTAssertTrue(FileManager.default.fileExists(atPath: path))
        XCTAssertEqual(DictationErrorChannel.current, DictationFailureMessage.recordingKept)
        XCTAssertEqual(coordinator.retryableRecording, recording)
    }

    func testAFailedDeletionIsNotLoggedAsDeleted() throws {
        let recording = try XCTUnwrap(store.keep(speech))
        let path = folder.appendingPathComponent(recording.id).path
        let run = DictationRun(retrying: recording.id)
        coordinator.dictationRun = run
        finish("Bonjour.")
        try FileManager.default.setAttributes([.immutable: true], ofItemAtPath: path)
        defer { try? FileManager.default.setAttributes([.immutable: false], ofItemAtPath: path) }
        PersistentLog.clear()

        coordinator.forgetRetriedRecording(of: run)

        let log = PersistentLog.read()
        XCTAssertTrue(log.contains("action=deleteFailed"), log)
        XCTAssertFalse(log.contains("action=deleted"), log)
        XCTAssertEqual(store.recordings, [recording])
        XCTAssertEqual(store.undeleted, [recording.id])
    }

    // MARK: - The Smart Mode of a retry

    /// Hears the same sentence every time, unless told otherwise, and counts how often it is asked.
    private final class HearingEngine: SpeechModelProtocol {
        let engineName = "Test"
        let isReady = true
        private(set) var transcriptions = 0
        private(set) var heard: [Float]?
        var text = "Bonjour à tous."
        var error: Error?
        func prepare(modelIdentifier: String) async throws {}
        func runWarmInference() async throws {}
        func transcribe(audioSamples: [Float], language: String?) async throws -> SpeechTranscription {
            transcriptions += 1
            heard = audioSamples
            if let error { throw error }
            return SpeechTranscription(text: text, confidence: nil)
        }
    }

    /// Fails every generation, and remembers what it was asked for.
    private final class FailingPolishEngine: PolishEngineProtocol, @unchecked Sendable {
        let identifier = "failing"
        private(set) var tasks: [PolishTask] = []
        func polish(raw: String, targetLanguage: SupportedLanguage, task: PolishTask) async throws -> String {
            tasks.append(task)
            throw NSError(domain: "test", code: 1)
        }
    }

    private struct DiscardedPolishEvents: PolishEventSink {
        func record(_ entry: PolishDebugEntry) async {}
    }

    /// Loads `engine` as the active model, on a device that can run Smart Modes, without
    /// History. Everything is put back when the test ends.
    private func loadHearingEngine() async throws -> HearingEngine {
        let engine = HearingEngine()
        let defaults = AppGroup.defaults
        let keys = [SharedKeys.activeModel, SharedKeys.speechEngineChoice, SharedKeys.modelWarmth, SharedKeys.modelLoadState,
                    SharedKeys.debugAppleIntelligenceForced, SharedKeys.debugProEntitlementForced, SharedKeys.smartModeArmed]
        let stored = keys.map { ($0, defaults.object(forKey: $0)) }
        for _ in 0..<500 where coordinator.modelLoadState == .loading { try await Task.sleep(for: .milliseconds(20)) }
        addTeardownBlock { @MainActor [coordinator] in
            // The coordinator must not go on naming a real model as loaded.
            try? await Self.load("no-model", HearingEngine(), in: coordinator)
            for (key, value) in stored { defaults.set(value, forKey: key) }
        }
        let model = "parakeet-tdt-0.6b-v3"
        defaults.set(model, forKey: SharedKeys.activeModel)
        defaults.removeObject(forKey: SharedKeys.speechEngineChoice)
        defaults.set(true, forKey: SharedKeys.debugAppleIntelligenceForced)
        defaults.set(true, forKey: SharedKeys.debugProEntitlementForced)
        ProFeatureSwitches.shared.set(.history, isOn: false)
        try await Self.load(model, engine, in: coordinator)
        XCTAssertNil(SmartModeAvailability.forDictation.reason)
        return engine
    }

    private static func load(_ model: String, _ engine: HearingEngine, in coordinator: DictationCoordinator) async throws {
        try await coordinator.ensureFluidAudioEngineReady(
            modelName: model, component: "TestLoad",
            installedDirectory: { FileManager.default.temporaryDirectory }, loadWarmedEngine: { engine })
    }

    /// The recording a dictation leaves when it fails with `mode` armed, nil for Normal.
    private func failDictation(armed mode: SmartMode?) throws -> FailedRecording {
        if let mode { SmartModeStore.arm(mode) } else { SmartModeStore.disarm() }
        startTranscribing(speech)
        coordinator.endStuckStage()
        coordinator.resetStatus()
        return try XCTUnwrap(store.recordings.first)
    }

    private func retry(_ recording: FailedRecording) async {
        coordinator.retryFailedRecording(recording)
        for _ in 0..<3_000 where ![.ready, .failed].contains(coordinator.status) {
            try? await Task.sleep(for: .milliseconds(10))
        }
    }

    /// "→ EN" fails, the user goes back to Normal, then tries again: the French text is not the
    /// translation they asked for. The translation is made to fail here: some simulators can
    /// translate (iOS 27.2), others cannot.
    func testARetryKeepsTheTranslationItWasDictatedFor() async throws {
        _ = try await loadHearingEngine()
        let engine = FailingPolishEngine()
        let service = PolishCoordinator.shared.service
        PolishCoordinator.shared.service = PolishService(sink: DiscardedPolishEvents(), engine: engine, now: Date.init)
        defer { PolishCoordinator.shared.service = service }
        let english = SmartModeCatalogue.translate(to: .english)
        let recording = try failDictation(armed: english)
        SmartModeStore.disarm()

        await retry(recording)

        XCTAssertEqual(coordinator.status, .failed)
        XCTAssertNil(coordinator.lastResult, "the text as dictated must not pass for its translation")
        XCTAssertTrue(DictationErrorChannel.current?.contains(english.displayName) == true, DictationErrorChannel.current ?? "nil")
        XCTAssertEqual(store.recordings, [recording])
        XCTAssertTrue(store.texts.isEmpty)
        XCTAssertNil(SmartModeStore.armedIdentifier, "the retry leaves the user's own setting alone")
        XCTAssertEqual(engine.tasks.map(\.smartMode?.id), [english.id], "the translation was asked for")
    }

    /// The other way round: a Normal dictation is not translated because "→ EN" is armed since.
    func testARetryOfANormalDictationStaysNormal() async throws {
        let engine = try await loadHearingEngine()
        let recording = try failDictation(armed: nil)
        SmartModeStore.arm(SmartModeCatalogue.translate(to: .english))

        await retry(recording)

        XCTAssertEqual(coordinator.status, .ready)
        XCTAssertEqual(engine.transcriptions, 1)
        XCTAssertEqual(coordinator.lastResult?.trimmingCharacters(in: .whitespaces), "Bonjour à tous.")
        XCTAssertTrue(store.recordings.isEmpty)
    }

    /// Dictus Pro ended, or Apple Intelligence went away, between the failure and the retry.
    func testARetryWhoseModeCannotRunAnyMoreSaysSoAndKeepsTheAudio() async throws {
        let engine = try await loadHearingEngine()
        let english = SmartModeCatalogue.translate(to: .english)
        let recording = try failDictation(armed: english)
        AppGroup.defaults.set(false, forKey: SharedKeys.debugAppleIntelligenceForced)
        try XCTSkipIf(SmartModeAvailability.forDictation.reason == nil, "this device runs Smart Modes by itself")

        await retry(recording)

        XCTAssertEqual(coordinator.status, .failed)
        XCTAssertEqual(engine.transcriptions, 0, "nothing to transcribe for a mode that cannot run")
        XCTAssertTrue(DictationErrorChannel.current?.contains(english.displayName) == true, DictationErrorChannel.current ?? "nil")
        XCTAssertEqual(store.recordings, [recording])
        XCTAssertEqual(coordinator.retryableRecording, recording)

        AppGroup.defaults.set(true, forKey: SharedKeys.debugAppleIntelligenceForced)
        await retry(recording)
        XCTAssertEqual(engine.transcriptions, 1, "it runs again once the mode can")
    }

    /// The mode failed and handed back the text as dictated. For a retry that is no result: the
    /// audio is what a later retry needs. A dictation that is not a retry keeps that text.
    func testARetryWhoseModeOnlyGivesTheTextAsDictatedKeepsTheAudio() throws {
        ProFeatureSwitches.shared.set(.history, isOn: false)
        let english = SmartModeCatalogue.translate(to: .english)
        let degraded = PolishOutcome(degradedTo: "Bonjour à tous.", failure: SmartModeFailure(
            modeIdentifier: english.id, modeDisplayName: english.displayName,
            outcome: PolishMetrics.Outcome.engineFailed.rawValue, reason: "guardrailViolation"))
        let recording = try XCTUnwrap(store.keep(speech, smartModeID: english.id))

        for isRetry in [true, false] {
            let run = isRetry ? DictationRun(retrying: recording.id) : DictationRun()
            coordinator.dictationRun = run
            coordinator.lastResult = nil
            DictationErrorChannel.clear()

            coordinator.finishInApp(
                outcome: degraded, transcript: DictationTranscript(engine: "Bonjour à tous.", corrected: "Bonjour à tous."),
                languagePolicy: policy, audioDuration: 3, session: coordinator.dictationGeneration)
            // As `stopDictation` does.
            if coordinator.status == .ready { coordinator.forgetRetriedRecording(of: run) }

            XCTAssertEqual(coordinator.status, isRetry ? .failed : .ready)
            XCTAssertEqual(coordinator.lastResult?.trimmingCharacters(in: .whitespaces), isRetry ? nil : "Bonjour à tous.")
            XCTAssertEqual(DictationErrorChannel.current?.contains(english.displayName) ?? false, isRetry)
            XCTAssertEqual(store.recordings, [recording], "retry: \(isRetry)")
            XCTAssertTrue(store.texts.isEmpty)
            XCTAssertEqual(coordinator.retryableRecording, isRetry ? recording : nil)
        }
        AppGroup.defaults.removeObject(forKey: SharedKeys.lastTranscription)
    }

    /// Too short for the mode is an answer and not a failure: the same words are declined every
    /// time, and any dictation then ends on its text.
    func testARetryTooShortForItsModeGivesItsTextLikeAnyDictation() throws {
        ProFeatureSwitches.shared.set(.history, isOn: false)
        for id in [SmartModeCatalogue.summaryIdentifier, SmartModeCatalogue.notesIdentifier] {
            let mode = try XCTUnwrap(SmartModeCatalogue.mode(withIdentifier: id))
            let recording = try XCTUnwrap(store.keep(speech, smartModeID: id))
            let run = DictationRun(retrying: recording.id)
            coordinator.dictationRun = run

            coordinator.finishInApp(
                outcome: PolishOutcome(degradedTo: "Bonjour à tous.", failure: SmartModeFailure(
                    modeIdentifier: id, modeDisplayName: mode.displayName,
                    outcome: PolishMetrics.Outcome.smartModeSkippedShortInput.rawValue, reason: "shortInput")),
                transcript: DictationTranscript(engine: "Bonjour à tous.", corrected: "Bonjour à tous."),
                languagePolicy: policy, audioDuration: 3, session: coordinator.dictationGeneration)
            if coordinator.status == .ready { coordinator.forgetRetriedRecording(of: run) }

            XCTAssertEqual(coordinator.status, .ready, id)
            XCTAssertEqual(coordinator.lastResult?.trimmingCharacters(in: .whitespaces), "Bonjour à tous.", id)
            XCTAssertNil(DictationErrorChannel.current, id)
            XCTAssertTrue(store.recordings.isEmpty, id)
            XCTAssertEqual(store.texts.count, 1, id)
            store.deleteAll()
            coordinator.resetStatus()
            DictationErrorChannel.clear()
        }
    }

    /// The list's own answer to a dictation with nothing to list: the model ran, and what it
    /// returned has fewer items than a list needs. Whatever the length of the dictation.
    func testARetryWhoseListHasTooFewItemsGivesItsText() throws {
        ProFeatureSwitches.shared.set(.history, isOn: false)
        let list = try XCTUnwrap(SmartModeCatalogue.mode(withIdentifier: SmartModeCatalogue.notesIdentifier))
        let recording = try XCTUnwrap(store.keep(speech, smartModeID: list.id))
        let run = DictationRun(retrying: recording.id)
        coordinator.dictationRun = run
        let said = "Il faut penser à appeler le plombier avant la fin de la semaine."

        coordinator.finishInApp(
            outcome: PolishOutcome(degradedTo: said, failure: SmartModeFailure(
                modeIdentifier: list.id, modeDisplayName: list.displayName,
                outcome: PolishMetrics.Outcome.smartModeSkippedShortInput.rawValue,
                reason: PolishService.tooFewListItemsReason)),
            transcript: DictationTranscript(engine: said, corrected: said),
            languagePolicy: policy, audioDuration: 3, session: coordinator.dictationGeneration)
        coordinator.forgetRetriedRecording(of: run)

        XCTAssertEqual(coordinator.status, .ready)
        XCTAssertNil(DictationErrorChannel.current)
        XCTAssertTrue(store.recordings.isEmpty)
        XCTAssertEqual(store.texts.first?.text.trimmingCharacters(in: .whitespaces), said)
    }

    // MARK: - A cold start whose model does not load

    /// A cold start that records while `load` runs. The microphone stays closed: the samples
    /// are put where the engine's tap puts them.
    private func coldStart(load: @escaping () async throws -> Void) {
        let engine = coordinator.audioEngine
        engine.audioSamples = speech
        engine.isRecording = true
        coordinator.updateStatus(.recording)
        let session = coordinator.dictationGeneration
        coordinator.dictationTask = Task { [coordinator] in
            do { try await load() } catch {
                coordinator.reportFailedColdStart(error, session: session, otherwise: "not kept")
            }
        }
        addTeardownBlock { @MainActor in _ = engine.collectSamples() }
    }

    /// The Stop cancels the task that waits for the model. That task must leave the audio to
    /// the Stop, which is still recording the end of the sentence.
    func testAStopWhileTheModelLoadsTranscribesTheWholeRecording() async throws {
        let engine = try await loadHearingEngine()
        SmartModeStore.disarm()
        var loadEnded = false
        coldStart {
            defer { loadEnded = true }
            try await Task.sleep(for: .seconds(60))
        }
        try await Task.sleep(for: .milliseconds(50))
        addTeardownBlock { @MainActor [coordinator] in coordinator.clearHandOffKeys() }

        coordinator.stopDictation()
        for _ in 0..<100 where !loadEnded { try await Task.sleep(for: .milliseconds(1)) }
        XCTAssertTrue(loadEnded, "the Stop cancels the load it does not need")
        let ending = [Float](repeating: 0.2, count: 1_600)
        coordinator.audioEngine.audioSamples += ending
        for _ in 0..<500 where engine.heard == nil && coordinator.status != .failed {
            try await Task.sleep(for: .milliseconds(10))
        }

        XCTAssertEqual(engine.heard?.count, speech.count + ending.count)
        XCTAssertNotEqual(coordinator.status, .failed)
        XCTAssertNil(DictationErrorChannel.current)
        XCTAssertTrue(store.recordings.isEmpty)
    }

    /// Without a Stop, the failure is the user's to read, even when the load was given up
    /// elsewhere and arrives as a cancellation: this dictation's own task is still alive.
    func testAColdStartWhoseModelDoesNotLoadKeepsTheAudioAndSaysSo() async {
        for error in [NSError(domain: "test", code: 1) as Error, CancellationError()] {
            store.deleteAll()
            DictationErrorChannel.clear()
            coldStart { throw error }
            await waitForFailure()

            XCTAssertEqual(store.recordings.map(\.durationSeconds), [3], "\(error)")
            XCTAssertEqual(DictationErrorChannel.current, DictationFailureMessage.recordingKept, "\(error)")
            coordinator.resetStatus()
        }
    }

    // MARK: - A keyboard mic tap while a retry runs

    private let notes = "com.apple.mobilenotes"

    /// The apps DictusApp opened to give the user back to them.
    private var hostsOpened: [URL] = []

    /// DictusApp's own window, the one a URL reaches: « Dictée en cours » takes the place of its tabs.
    private static var hostShowsItsTabs: Bool {
        func hasTabs(_ controller: UIViewController) -> Bool {
            controller is UITabBarController || controller.children.contains(where: hasTabs)
        }
        return UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows).compactMap(\.rootViewController).contains(where: hasTabs)
    }

    /// Loads an engine that hears speech and stops the microphone. DictusApp reads as not active
    /// yet, as when a URL brings it forward: a start it accepts is parked, before the microphone
    /// permission nobody answers on CI. Everything is put back when the test ends.
    private func prepareForKeyboardTaps() async throws -> HearingEngine {
        let defaults = AppGroup.defaults
        let stored = [SharedKeys.hasCompletedOnboarding, SharedKeys.modelReady, SharedKeys.dictationStatus,
                      SharedKeys.keyboardRequestID, SharedKeys.keyboardRequestedAt, SharedKeys.cancelledRequestID,
                      SharedKeys.cancelRequested]
            .map { ($0, defaults.object(forKey: $0)) }
        let engine = try await loadHearingEngine()
        let hadHandledURL = MainTabView.hasHandledURL
        let openHostApp = DictationCoordinator.openHostApp
        DictationCoordinator.openHostApp = { [weak self] url, completion in
            self?.hostsOpened.append(url)
            completion(true)
        }
        addTeardownBlock { @MainActor [coordinator] in
            defer {
                MainTabView.hasHandledURL = hadHandledURL
                DictationCoordinator.openHostApp = openHostApp
            }
            // The host app is the same one for every later test: give it its tabs back.
            try await Self.endTheStart(in: coordinator)
            DictationCoordinator.applicationState = { UIApplication.shared.applicationState }
            for (key, value) in stored { defaults.set(value, forKey: key) }
        }
        defaults.set(true, forKey: SharedKeys.hasCompletedOnboarding)
        defaults.set(true, forKey: SharedKeys.modelReady)
        DictationCoordinator.applicationState = { .inactive }
        coordinator.releaseWarmEngine(reason: "idleTimeout")
        // An earlier test's dictation, still on its way to the keyboard, would block a retry.
        coordinator.endPolishHandoff(abandonedAs: nil)
        coordinator.clearHandOffKeys()
        XCTAssertFalse(coordinator.isEngineRunning)
        XCTAssertTrue(Self.hostShowsItsTabs)
        return engine
    }

    /// Forgets a parked start or a dictation, and takes its « Dictée en cours » down.
    private static func endTheStart(in coordinator: DictationCoordinator) async throws {
        coordinator.pendingColdStartDictation = nil
        coordinator.endMicrophonePreparation()
        coordinator.cancelDictation()
        coordinator.releaseWarmEngine(reason: "testEnded")
        coordinator.endColdStartDisplay()
        try await Task.sleep(for: .milliseconds(500))
        XCTAssertTrue(hostShowsItsTabs)
    }

    /// The keyboard's mic tap: its App Group writes, its Darwin notification, then its URL, which
    /// iOS hands to the running DictusApp. `host` is the app it was tapped in, when the keyboard
    /// knows it. A tap that starts a dictation ends once « Dictée en cours » is up, however slow the
    /// host (#1469). Any other tap must change nothing, which a wait already met would not show: it
    /// keeps a real delay, longer than the 250 ms before a return to that app.
    private func tapTheKeyboardsMic(in host: String? = nil, startsADictation: Bool = false) async throws {
        KeyboardDictationRequest.markRequested(in: AppGroup.defaults, requestID: UUID().uuidString)
        DarwinNotificationCenter.post(DarwinNotificationName.startRecording)
        try await Task.sleep(for: .milliseconds(500))
        let opened = await UIApplication.shared.open(try XCTUnwrap(KeyboardDictationURL.dictationURL(intent: .record, hostId: host)))
        XCTAssertTrue(opened)
        if startsADictation {
            try await wait("« Dictée en cours » comes up") { !Self.hostShowsItsTabs }
        } else {
            try await Task.sleep(for: .seconds(1))
        }
    }

    /// Retries a failed dictation until it ends on `ending`; `idle` is a cancel. A voice note holds
    /// the speech engine while `tap` runs, so the retry is still waiting for it.
    private func retryAFailedDictation(
        endingOn ending: DictationStatus = .ready, whileItRuns tap: () async throws -> Void
    ) async throws {
        let recording = try failDictation(armed: nil)
        await EngineAccessGate.shared.acquire(.voiceNote)
        do {
            XCTAssertTrue(coordinator.retryFailedRecording(recording))
            let retry = coordinator.dictationGeneration
            try await tap()
            XCTAssertEqual(coordinator.status, .transcribing, "the retry still runs")
            XCTAssertEqual(coordinator.dictationGeneration, retry, "the tap started nothing")
            if ending == .idle { coordinator.cancelDictation() }
        } catch {
            EngineAccessGate.shared.release()
            throw error
        }
        EngineAccessGate.shared.release()
        for _ in 0..<500 where ![.ready, .failed, .idle].contains(coordinator.status) {
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTAssertEqual(coordinator.status, ending)
    }

    /// A mic tap is a dictation's again: its start is accepted, « Dictée en cours » is up, and the
    /// start runs once DictusApp is active.
    private func assertAMicTapStartsADictation(_ context: String, in host: String? = nil) async throws {
        XCTAssertTrue(Self.hostShowsItsTabs, context)
        let before = coordinator.dictationGeneration

        try await tapTheKeyboardsMic(in: host, startsADictation: true)

        XCTAssertGreaterThan(coordinator.dictationGeneration, before, context)
        XCTAssertEqual(coordinator.pendingColdStartDictation, coordinator.dictationGeneration, context)
        XCTAssertFalse(Self.hostShowsItsTabs, "« Dictée en cours » is up for the new dictation, \(context)")
        var starts = 0
        coordinator.runParkedStartOnActivation(
            release: { XCTFail("the start was dropped, \(context)") }, start: { starts += 1 })
        XCTAssertEqual(starts, 1, context)
        XCTAssertFalse(Self.hostShowsItsTabs, context)
    }

    /// Two taps: `MainTabView` raises the overlay for the first URL of a process and for the next
    /// ones by two different conditions. An earlier test may have opened a URL, so the first one is
    /// made the first again.
    func testAMicTapDuringARetryDoesNotLeaveTheRecordingScreenUp() async throws {
        _ = try await prepareForKeyboardTaps()

        try await retryAFailedDictation {
            MainTabView.hasHandledURL = false
            try await tapTheKeyboardsMic()
            XCTAssertTrue(Self.hostShowsItsTabs, "« Dictée en cours » is up for a refused start, first URL")
            XCTAssertTrue(MainTabView.hasHandledURL)
            try await tapTheKeyboardsMic()
            XCTAssertTrue(Self.hostShowsItsTabs, "« Dictée en cours » is up for a refused start, next URL")
        }

        try await Task.sleep(for: .seconds(1))
        XCTAssertTrue(Self.hostShowsItsTabs, "« Dictée en cours » is still up, and no dictation runs")
        XCTAssertFalse(AppGroup.defaults.bool(forKey: SharedKeys.coldStartActive))
    }

    private func logLines(containing text: String) throws -> Int {
        PersistentLog.flush()
        let file = try XCTUnwrap(PersistentLog.fileURLOverrideForTesting)
        guard FileManager.default.fileExists(atPath: file.path) else { return 0 }
        let log = try String(contentsOf: file, encoding: .utf8)
        return log.split(separator: "\n").filter { $0.contains(text) }.count
    }

    /// Notes can be opened again, so the URL that starts nothing must not send the user there: they
    /// would leave the retry, for no dictation. Once it is over, the same URL gives Notes back.
    func testAMicTapInNotesDuringARetryDoesNotLeaveTheRetry() async throws {
        _ = try await prepareForKeyboardTaps()
        let defaults = AppGroup.defaults
        let notesURL = try XCTUnwrap(KnownAppSchemes.returnURL(forHostId: notes))

        for isFirstURL in [true, false] {
            let context = isFirstURL ? "first URL" : "next URL"
            defaults.set(false, forKey: SharedKeys.coldStartActive)
            hostsOpened = []
            let returns = try logLines(containing: "hostReturn")
            let refusals = try logLines(containing: "a retry is under way")

            try await retryAFailedDictation {
                MainTabView.hasHandledURL = !isFirstURL
                XCTAssertFalse(coordinator.isEngineRunning, context)
                try await tapTheKeyboardsMic(in: notes)

                XCTAssertFalse(defaults.bool(forKey: SharedKeys.coldStartActive), context)
                XCTAssertEqual(hostsOpened, [], "the user is sent to Notes, away from the retry, \(context)")
                XCTAssertEqual(try logLines(containing: "hostReturn"), returns, "a return was scheduled, \(context)")
                XCTAssertEqual(try logLines(containing: "a retry is under way"), refusals + 1, context)
                XCTAssertTrue(Self.hostShowsItsTabs, "the retry keeps its screen, \(context)")
                XCTAssertFalse(coordinator.refusesDictateURL(intent: .prepare), context)
                XCTAssertFalse(coordinator.refusesDictateURL(intent: nil), "the widget's URL, \(context)")
            }
            XCTAssertEqual(hostsOpened, [], context)

            try await assertAMicTapStartsADictation("after the retry, \(context)", in: notes)
            XCTAssertTrue(defaults.bool(forKey: SharedKeys.coldStartActive), context)
            try await wait("Notes comes back, \(context)") { !hostsOpened.isEmpty }
            XCTAssertEqual(hostsOpened, [notesURL], context)
            try await Self.endTheStart(in: coordinator)
            store.deleteAll()
        }
    }

    func testAMicTapDuringARetryDoesNotLoseItsText() async throws {
        let engine = try await prepareForKeyboardTaps()

        try await retryAFailedDictation { try await tapTheKeyboardsMic() }

        XCTAssertEqual(engine.transcriptions, 1)
        XCTAssertEqual(engine.heard?.count, speech.count)
        XCTAssertEqual(coordinator.lastResult?.trimmingCharacters(in: .whitespaces), "Bonjour à tous.")
        XCTAssertEqual(store.texts.map { $0.text.trimmingCharacters(in: .whitespaces) }, ["Bonjour à tous."])
        XCTAssertTrue(store.recordings.isEmpty)
    }

    /// The tap comes as soon as the retry is over, with its result still on screen.
    func testAMicTapJustAfterARetryStartsADictation() async throws {
        _ = try await prepareForKeyboardTaps()
        try await retryAFailedDictation { try await tapTheKeyboardsMic() }
        try await assertAMicTapStartsADictation("the retry gave its text")
    }

    /// Every other way a retry ends. The first one never reaches the transcription.
    func testAMicTapJustAfterARetryThatGaveNoTextStartsADictation() async throws {
        let engine = try await prepareForKeyboardTaps()
        let installed = AppGroup.defaults.string(forKey: SharedKeys.activeModel)
        let notInstalled = NemotronModelRepository.catalogueIdentifier
        XCTAssertNil(NemotronEngine.installedModelDirectory())
        let failures: [(String, DictationStatus, () -> Void)] = [
            ("no model", .failed, { AppGroup.defaults.set(notInstalled, forKey: SharedKeys.activeModel) }),
            ("engine error", .failed, { engine.error = NSError(domain: "com.apple.CoreML", code: 0) }),
            ("no words", .failed, { engine.text = "" }),
            ("cancelled", .idle, {})
        ]
        for (index, (context, ending, prepare)) in failures.enumerated() {
            AppGroup.defaults.set(installed, forKey: SharedKeys.activeModel)
            engine.error = nil
            prepare()
            let transcriptions = engine.transcriptions
            try await retryAFailedDictation(endingOn: ending) { try await tapTheKeyboardsMic() }
            XCTAssertEqual(engine.transcriptions, [1, 2].contains(index) ? transcriptions + 1 : transcriptions, context)

            try await assertAMicTapStartsADictation(context)
            try await Self.endTheStart(in: coordinator)
            store.deleteAll()
        }
    }

    /// The second tap is refused too, but the screen belongs to the dictation that is under way.
    func testAStartShowsTheRecordingScreenAndItsDictationKeepsIt() async throws {
        _ = try await prepareForKeyboardTaps()

        try await tapTheKeyboardsMic(startsADictation: true)
        XCTAssertEqual(coordinator.pendingColdStartDictation, coordinator.dictationGeneration)
        XCTAssertFalse(Self.hostShowsItsTabs)

        coordinator.pendingColdStartDictation = nil
        startTranscribing(speech)
        let dictation = coordinator.dictationGeneration
        try await tapTheKeyboardsMic()
        XCTAssertEqual(coordinator.dictationGeneration, dictation)
        XCTAssertFalse(Self.hostShowsItsTabs)
    }

    // MARK: - A refused start changes nothing

    /// Answers when told to, and stops when cancelled, as a real engine asked to.
    private final class WaitingPolishEngine: PolishEngineProtocol, @unchecked Sendable {
        let identifier = "waiting"
        private(set) var isAsked = false
        var mayAnswer = false
        var error: Error?
        func polish(raw: String, targetLanguage: SupportedLanguage, task: PolishTask) async throws -> String {
            isAsked = true
            if let error { throw error }
            for _ in 0..<3_000 where !mayAnswer { try await Task.sleep(for: .milliseconds(10)) }
            return task.smartMode == nil ? FailedRecordingRetryTests.polished : FailedRecordingRetryTests.english
        }
    }

    private static let polished = "Bonjour à tous. Nous commençons demain matin avec toute l'équipe."
    private static let english = "Hello everyone, we start tomorrow morning with the whole team."

    /// `prepareForKeyboardTaps`, with a polish that waits.
    private func prepareForPolish() async throws -> WaitingPolishEngine {
        let polishKey = AppGroup.defaults.object(forKey: SharedKeys.polishEnabled)
        let service = PolishCoordinator.shared.service
        addTeardownBlock { @MainActor in
            PolishCoordinator.shared.service = service
            AppGroup.defaults.set(polishKey, forKey: SharedKeys.polishEnabled)
            AppGroup.defaults.removeObject(forKey: SharedKeys.lastTranscription)
        }
        try await prepareForKeyboardTaps().text = "Bonjour à tous, nous commençons demain matin avec toute l'équipe."
        AppGroup.defaults.set(true, forKey: SharedKeys.polishEnabled)
        return wait(for: WaitingPolishEngine())
    }

    private func wait(for engine: WaitingPolishEngine) -> WaitingPolishEngine {
        PolishCoordinator.shared.service = PolishService(sink: DiscardedPolishEvents(), engine: engine, now: Date.init)
        return engine
    }

    /// Dictates in DictusApp, up to the Stop: the samples are where the microphone puts them.
    private func dictateInApp(armed mode: SmartMode?) async throws {
        if let mode { SmartModeStore.arm(mode) } else { SmartModeStore.disarm() }
        coordinator.startDictation(fromURL: true, origin: .app)
        coordinator.pendingColdStartDictation = nil
        coordinator.endMicrophonePreparation()
        coordinator.audioEngine.audioSamples = speech
        coordinator.audioEngine.isRecording = true
        coordinator.updateStatus(.recording)
        coordinator.stopDictation(playsStopSound: false)
        XCTAssertEqual(coordinator.dictationOrigin, .app)
    }

    private func wait(_ context: String, until isTrue: () -> Bool) async throws {
        for _ in 0..<800 where !isTrue() { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertTrue(isTrue(), context)
    }

    private func notifyStart(newRequest: Bool = true) async throws {
        if newRequest { KeyboardDictationRequest.markRequested(in: AppGroup.defaults, requestID: UUID().uuidString) }
        DarwinNotificationCenter.post(DarwinNotificationName.startRecording)
        try await Task.sleep(for: .milliseconds(700))
    }

    private func openURL(in host: String? = nil) async throws {
        let opened = await UIApplication.shared.open(try XCTUnwrap(KeyboardDictationURL.dictationURL(intent: .record, hostId: host)))
        XCTAssertTrue(opened)
        try await Task.sleep(for: .seconds(1))
    }

    private func clean(_ text: String?) -> String? {
        text?.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "\u{00A0}", with: " ")
    }

    /// The tap reaches `startDictation`, which refuses it. It used to cancel the polish first: the
    /// text came out raw, and a Smart Mode gave nothing.
    func testAMicTapDuringThePolishOrTheSmartModeChangesNothing() async throws {
        _ = try await prepareForPolish()
        for isRetry in [false, true] {
            for mode in [nil, SmartModeCatalogue.translate(to: .english)] {
                let context = "\(isRetry ? "retry" : "dictation"), \(mode?.displayName ?? "Normal")"
                let polish = wait(for: WaitingPolishEngine())
                if isRetry {
                    XCTAssertTrue(coordinator.retryFailedRecording(try failDictation(armed: mode)))
                } else {
                    try await dictateInApp(armed: mode)
                }
                try await wait("the polish runs, \(context)") { polish.isAsked && coordinator.status == .processing }
                let session = coordinator.dictationGeneration

                try await notifyStart()

                XCTAssertEqual(coordinator.status, .processing, context)
                XCTAssertEqual(coordinator.dictationGeneration, session, context)
                polish.mayAnswer = true
                try await wait("it ends, \(context)") { [.ready, .failed].contains(coordinator.status) }
                XCTAssertEqual(coordinator.status, .ready, context)
                XCTAssertEqual(clean(coordinator.lastResult), mode == nil ? Self.polished : Self.english, context)
                XCTAssertNil(DictationErrorChannel.current, context)
                XCTAssertEqual(try logLines(containing: "polishCallSuperseded"), 0, context)
                try await wait("the audio goes, \(context)") { store.recordings.isEmpty }

                try await assertAMicTapStartsADictation(context)
                try await Self.endTheStart(in: coordinator)
                store.deleteAll()
            }
        }
    }

    /// Nobody taps anything: the translation fails by itself. There is no text to give, so the audio
    /// stays, for the same mode, once, until a retry works.
    func testASmartModeThatGivesNoTextKeepsTheAudio() async throws {
        let polish = try await prepareForPolish()
        polish.error = NSError(domain: "test", code: 1)
        let english = SmartModeCatalogue.translate(to: .english)
        try await dictateInApp(armed: english)
        try await wait("it fails") { coordinator.status == .failed }

        XCTAssertNil(coordinator.lastResult)
        XCTAssertTrue(DictationErrorChannel.current?.contains(english.displayName) == true, DictationErrorChannel.current ?? "nil")
        let recording = try XCTUnwrap(store.recordings.first)
        XCTAssertEqual(recording.durationSeconds, 3, accuracy: 0.01)
        XCTAssertEqual(FailedRecordingStore.smartModeID(of: recording.id), english.id)
        XCTAssertEqual(coordinator.retryableRecording, recording)

        SmartModeStore.disarm()
        await retry(recording)
        XCTAssertEqual(coordinator.status, .failed)
        XCTAssertEqual(store.recordings, [recording], "a retry that fails keeps the one recording")
        XCTAssertEqual(coordinator.retryableRecording, recording)

        polish.error = nil
        polish.mayAnswer = true
        await retry(recording)
        XCTAssertEqual(coordinator.status, .ready)
        XCTAssertEqual(clean(coordinator.lastResult), Self.english)
        try await wait("the audio goes") { store.recordings.isEmpty }
        try await assertAMicTapStartsADictation("after a Smart Mode that failed")
    }

    func testCancellingASmartModeKeepsNothing() async throws {
        let polish = try await prepareForPolish()
        try await dictateInApp(armed: SmartModeCatalogue.translate(to: .english))
        try await wait("the mode runs") { polish.isAsked && coordinator.status == .processing }

        coordinator.cancelDictation()
        polish.mayAnswer = true
        try await Task.sleep(for: .milliseconds(500))

        XCTAssertEqual(coordinator.status, .idle)
        XCTAssertTrue(store.recordings.isEmpty)
        XCTAssertNil(coordinator.lastResult)
    }

    /// A mode that cannot work keeps the sentence that names why. Under half a second, no audio is kept.
    func testASmartModeThatCannotWorkKeepsTheAudioAndNamesTheCause() {
        let english = SmartModeCatalogue.translate(to: .english)
        for (samples, kept) in [(speech, 1), ([Float](repeating: 0.1, count: 7_000), 0)] {
            store.deleteAll()
            let run = DictationRun()
            run.samples = samples
            run.smartModeID = english.id
            coordinator.dictationRun = run

            coordinator.finishInApp(
                outcome: PolishOutcome(failure: SmartModeFailure(
                    modeIdentifier: english.id, modeDisplayName: english.displayName,
                    outcome: PolishMetrics.Outcome.unsupportedInputLanguage.rawValue, reason: "unsupported", detectedLanguage: "ar")),
                transcript: DictationTranscript(engine: "مرحبا", corrected: "مرحبا"),
                languagePolicy: policy, audioDuration: 3, session: coordinator.dictationGeneration)

            XCTAssertEqual(store.recordings.count, kept)
            XCTAssertEqual(coordinator.retryableRecording != nil, kept == 1)
            XCTAssertTrue(DictationErrorChannel.current?.contains(PolishLanguageName.display(for: "ar")) == true)
        }
    }

    // MARK: - A tap refused once is refused for good

    /// iOS delivers a tap's notification and its URL in either order, and the retry can end between
    /// the two. The one that comes second must not open the microphone on the retry's result.
    func testATapRefusedDuringARetryStartsNothingOnceItIsOver() async throws {
        _ = try await prepareForKeyboardTaps()
        for isURLFirst in [true, false] {
            let context = isURLFirst ? "URL first" : "notification first"
            try await retryAFailedDictation {
                KeyboardDictationRequest.markRequested(in: AppGroup.defaults, requestID: UUID().uuidString)
                if isURLFirst { try await openURL() } else { try await notifyStart(newRequest: false) }
            }
            XCTAssertTrue(KeyboardDictationRequest.mayTakeUp(in: AppGroup.defaults), "the tap is recent, \(context)")
            let session = coordinator.dictationGeneration

            if isURLFirst { try await notifyStart(newRequest: false) } else { try await openURL() }

            XCTAssertEqual(coordinator.dictationGeneration, session, "nothing starts, \(context)")
            XCTAssertNil(coordinator.pendingColdStartDictation, context)
            XCTAssertEqual(coordinator.status, .ready, context)
            XCTAssertEqual(clean(coordinator.lastResult), "Bonjour à tous.", context)
            XCTAssertTrue(Self.hostShowsItsTabs, context)

            try await assertAMicTapStartsADictation("the next tap, \(context)")
            try await Self.endTheStart(in: coordinator)
            store.deleteAll()
        }
    }

    /// The notification finds Dictus in the background with its engine off, or a model loading: it
    /// waits for the tap's URL, which must still start the dictation (#1342).
    func testATapThatIsOnlyDeferredStartsWithItsURL() async throws {
        _ = try await prepareForKeyboardTaps()
        let defaults = AppGroup.defaults
        let loadState = defaults.object(forKey: SharedKeys.modelLoadState)
        for isLoading in [false, true] {
            let context = isLoading ? "model loading" : "engine off"
            if isLoading {
                DictationCoordinator.applicationState = { .active }
                defaults.set(ModelLoadState.loading.rawValue, forKey: SharedKeys.modelLoadState)
            }
            try await notifyStart()
            XCTAssertNil(coordinator.pendingColdStartDictation, "deferred, \(context)")

            DictationCoordinator.applicationState = { .inactive }
            try await openURL()
            XCTAssertEqual(coordinator.pendingColdStartDictation, coordinator.dictationGeneration, context)
            XCTAssertNotNil(coordinator.pendingColdStartDictation, context)

            // The start now waits for Dictus to become active: a late copy of its notification
            // is neither a new start nor a refusal.
            let session = coordinator.dictationGeneration
            coordinator.startKeyboardDictationUnlessBeforeOnboarding(appState: .inactive)
            XCTAssertEqual(coordinator.dictationGeneration, session, context)
            var starts = 0
            coordinator.runParkedStartOnActivation(release: { XCTFail("dropped, \(context)") }, start: { starts += 1 })
            XCTAssertEqual(starts, 1, context)
            defaults.set(loadState, forKey: SharedKeys.modelLoadState)
            try await Self.endTheStart(in: coordinator)
        }
    }

    /// The second delivery of the tap that started the dictation under way.
    func testTheSecondDeliveryOfAServedTapIsIgnoredAndNotRefused() async throws {
        _ = try await prepareForKeyboardTaps()
        try await tapTheKeyboardsMic(startsADictation: true)
        coordinator.pendingColdStartDictation = nil
        startTranscribing(speech)
        let session = coordinator.dictationGeneration

        try await notifyStart(newRequest: false)
        try await openURL()

        XCTAssertEqual(coordinator.dictationGeneration, session)
        XCTAssertEqual(coordinator.status, .transcribing)
        XCTAssertFalse(coordinator.refusesDictateURL(intent: .record), "it may still send the user back to their app")

        try await notifyStart()
        XCTAssertTrue(coordinator.refusesDictateURL(intent: .record), "another tap is refused")
        XCTAssertEqual(coordinator.dictationGeneration, session)
    }

    /// The announcements the keyboard gets, counted for one test. WHY not `DarwinNotificationCenter`:
    /// it keeps one callback per name for the process, so the count would take the place of the
    /// `KeyboardState` one of `ExpiredMicRequestTests`, or lose its own to it. An observer of its own
    /// leaves that callback alone, counts each post once, and goes away with `stop()`.
    @MainActor
    private final class AnnouncementCount {
        var value = 0

        init() {
            CFNotificationCenterAddObserver(
                CFNotificationCenterGetDarwinNotifyCenter(), Unmanaged.passUnretained(self).toOpaque(),
                { _, observer, _, _, _ in
                    guard let observer else { return }
                    let count = Unmanaged<AnnouncementCount>.fromOpaque(observer).takeUnretainedValue()
                    MainActor.assumeIsolated { count.value += 1 }
                }, DarwinNotificationName.transcriptionReady, nil, .deliverImmediately)
        }

        /// Before it is freed: the notification center keeps its address, not a reference.
        func stop() {
            CFNotificationCenterRemoveEveryObserver(
                CFNotificationCenterGetDarwinNotifyCenter(), Unmanaged.passUnretained(self).toOpaque())
        }
    }

    /// A mic tap during an ordinary keyboard dictation, engine off, its notification and its URL in
    /// either order. « Dictée en cours » used to come up and outlive the dictation, and the user was
    /// sent to Notes for no dictation.
    func testAMicTapDuringAKeyboardDictationDoesNotRaiseTheRecordingScreen() async throws {
        let engine = try await prepareForKeyboardTaps()
        SmartModeStore.disarm()
        let defaults = AppGroup.defaults
        let textsAnnounced = AnnouncementCount()
        addTeardownBlock { @MainActor [coordinator] in
            textsAnnounced.stop()
            coordinator.endPolishHandoff(abandonedAs: nil)
            coordinator.clearHandOffKeys()
            defaults.removeObject(forKey: SharedKeys.lastTranscription)
        }
        DarwinNotificationCenter.post(DarwinNotificationName.transcriptionReady)
        try await wait("the announcements are counted") { textsAnnounced.value == 1 }
        for (isURLBeforeNotification, isFirstURL) in [(false, false), (false, true), (true, false), (true, true)] {
            let context = "\(isFirstURL ? "first" : "next") URL, \(isURLBeforeNotification ? "before" : "after") its notification"
            // The tap that starts the dictation, up to its Stop.
            try await tapTheKeyboardsMic(startsADictation: true)
            coordinator.pendingColdStartDictation = nil
            coordinator.endMicrophonePreparation()
            coordinator.endColdStartDisplay()
            try await Task.sleep(for: .milliseconds(500))
            XCTAssertTrue(Self.hostShowsItsTabs, context)
            defaults.set(false, forKey: SharedKeys.coldStartActive)
            defaults.removeObject(forKey: SharedKeys.lastTranscription)
            (hostsOpened, textsAnnounced.value) = ([], 0)
            let transcriptions = engine.transcriptions
            await EngineAccessGate.shared.acquire(.voiceNote)
            coordinator.audioEngine.audioSamples = speech
            coordinator.audioEngine.isRecording = true
            coordinator.updateStatus(.recording)
            coordinator.stopDictation(playsStopSound: false)
            MainTabView.hasHandledURL = !isFirstURL
            let dictation = coordinator.dictationGeneration

            do {
                if isURLBeforeNotification {
                    KeyboardDictationRequest.markRequested(in: defaults, requestID: UUID().uuidString)
                    try await openURL(in: notes)
                    try await notifyStart(newRequest: false)
                } else {
                    try await tapTheKeyboardsMic(in: notes)
                }
            } catch {
                EngineAccessGate.shared.release()
                throw error
            }

            XCTAssertEqual(coordinator.status, .transcribing, context)
            XCTAssertEqual(coordinator.dictationGeneration, dictation, context)
            XCTAssertTrue(Self.hostShowsItsTabs, "« Dictée en cours » is up for a refused start, \(context)")
            XCTAssertFalse(defaults.bool(forKey: SharedKeys.coldStartActive), context)
            XCTAssertEqual(hostsOpened, [], context)
            EngineAccessGate.shared.release()
            try await wait("it ends, \(context)") { coordinator.status == .ready }
            try await Task.sleep(for: .milliseconds(500))
            XCTAssertTrue(Self.hostShowsItsTabs, "« Dictée en cours » is still up, \(context)")
            XCTAssertEqual(clean(defaults.string(forKey: SharedKeys.lastTranscription)), "Bonjour à tous.", context)
            XCTAssertEqual(engine.transcriptions, transcriptions + 1, context)
            XCTAssertEqual(textsAnnounced.value, 1, "one announcement, \(context)")
            coordinator.endPolishHandoff(abandonedAs: nil)
            coordinator.clearHandOffKeys()
        }
        try await assertAMicTapStartsADictation("after a keyboard dictation")
    }

    // MARK: - A retry while a dictation is on its way to the keyboard

    private let newer = "Rendez-vous lundi."

    /// What a retry that does not start must leave exactly as it was: every shared key, Home's
    /// last transcription, the status, and the recording.
    private struct Untouched: Equatable {
        let shared: NSDictionary
        let lastResult: String?
        let status: DictationStatus
        let generation: Int
        let handoffSession: Int?
        let recordings: [FailedRecording]
        let retryable: FailedRecording?
    }

    private var everything: Untouched {
        let defaults = AppGroup.defaults
        let keys = [
            SharedKeys.lastTranscription, SharedKeys.lastTranscriptionTimestamp, SharedKeys.lastTranscriptionPolicy,
            SharedKeys.lastTranscriptionEngineRaw, SharedKeys.lastTranscriptionDuration, SharedKeys.lastTranscriptionSmartMode,
            SharedKeys.lastTranscriptionSmartModeSkipped, SharedKeys.handoffToken, SharedKeys.pendingDictation,
            SharedKeys.recoveredTranscription, SharedKeys.recoveredTranscriptionStoredAt, SharedKeys.dictationStatus,
            SharedKeys.lastError
        ]
        return Untouched(
            shared: keys.reduce(into: NSMutableDictionary()) { $0[$1] = defaults.object(forKey: $1) },
            lastResult: coordinator.lastResult, status: coordinator.status, generation: coordinator.dictationGeneration,
            handoffSession: coordinator.polishHandoffSession, recordings: store.recordings,
            retryable: coordinator.retryableRecording)
    }

    /// Taps "Try again" on `recording`, and on one whose mode is gone and one that cannot be read.
    private func assertRetriesTouchNothing(_ recording: FailedRecording, _ message: String) throws {
        let modeGone = try XCTUnwrap(store.keep(speech, smartModeID: "gone"))
        let unreadable = try XCTUnwrap(store.keep(speech))
        try FileManager.default.setAttributes(
            [.posixPermissions: 0], ofItemAtPath: folder.appendingPathComponent(unreadable.id).path)
        let before = everything
        XCTAssertTrue(coordinator.isDictationOnItsWayToKeyboard, message)
        for tapped in [recording, modeGone, unreadable] {
            XCTAssertFalse(coordinator.retryFailedRecording(tapped), message)
            XCTAssertEqual(everything, before, message)
        }
        store.delete(modeGone.id)
        store.delete(unreadable.id)
    }

    /// What the keyboard does when it takes a hand-off.
    private func keyboardTakes(_ raw: String) -> PendingDictation {
        let taken = PendingDictation(raw: raw, policy: policy, recordingDuration: 3, documentIdentifier: "field")
        AppGroup.defaults.removeObject(forKey: SharedKeys.lastTranscription)
        PendingDictationChannel.store(taken)
        coordinator.clearHandOffKeys()
        return taken
    }

    /// The end the keyboard reports, typed or refused.
    private func keyboardEnds(_ ending: PolishedTextChannel.Ending) {
        PendingDictationChannel.clear()
        RecoveredTranscriptionChannel.note(ending)
        PolishedTextChannel.record(ending, in: AppGroup.defaults)
        AppGroup.defaults.set(coordinator.polishHandoffToken, forKey: SharedKeys.lastPolishedHandoffToken)
        coordinator.polishHandoffFinished()
    }

    /// Handed over a moment ago, then after the app's timer with the paste setting off, or an app
    /// opened again: no wait is left, only the raw no keyboard took. With History off, it and Home
    /// are the only copies.
    func testARetryDoesNotStartWhileNoKeyboardHasTakenTheNewerDictation() async throws {
        _ = try await loadHearingEngine()
        let recording = try failDictation(armed: nil)
        handOff(newer)
        try assertRetriesTouchNothing(recording, "the app is waiting for the keyboard")
        XCTAssertEqual(coordinator.lastResult, newer)

        coordinator.endPolishHandoff(abandonedAs: nil)
        coordinator.resetStatus()
        try assertRetriesTouchNothing(recording, "nothing is waiting any more, the raw is there")
        XCTAssertEqual(UnclaimedHandoff.waitingRaw(), newer)

        _ = keyboardTakes(newer)
        try assertRetriesTouchNothing(recording, "taken, by an app opened again")
        PendingDictationChannel.clear()
        await retry(recording)
        XCTAssertEqual(coordinator.status, .ready)
        XCTAssertTrue(store.recordings.isEmpty)
    }

    /// The keyboard takes the raw first, records what it took next, and removes the policy last.
    /// Between the first two steps, only the policy says that a dictation is on its way.
    func testARetryDoesNotStartWhileTheKeyboardIsTakingTheNewerDictation() async throws {
        _ = try await loadHearingEngine()
        let recording = try failDictation(armed: nil)
        handOff(newer)
        addTeardownBlock { @MainActor [coordinator] in coordinator.clearHandOffKeys() }
        coordinator.endPolishHandoff(abandonedAs: nil)
        coordinator.resetStatus()
        AppGroup.defaults.removeObject(forKey: SharedKeys.lastTranscription)

        XCTAssertNil(PendingDictationChannel.current)
        try assertRetriesTouchNothing(recording, "the raw is taken, its record is not written yet")

        coordinator.clearHandOffKeys()
        await retry(recording)
        XCTAssertEqual(coordinator.status, .ready)
    }

    func testARetryDoesNotStartWhileTheKeyboardIsFinishingTheNewerDictation() async throws {
        _ = try await loadHearingEngine()
        let recording = try failDictation(armed: nil)
        handOff(newer)
        let taken = keyboardTakes(newer)

        try assertRetriesTouchNothing(recording, "taken")
        XCTAssertEqual(PendingDictationChannel.current, taken)

        keyboardEnds(.inserted("Rendez-vous lundi, typed."))
        XCTAssertEqual(coordinator.lastResult, "Rendez-vous lundi, typed.")
        await retry(recording)
        XCTAssertEqual(coordinator.status, .ready)
        XCTAssertTrue(store.recordings.isEmpty)
    }

    /// The field was gone when the keyboard finished, after the tap: its text is offered, and stays.
    func testADictationRefusedAfterTheTapIsStillOffered() async throws {
        _ = try await loadHearingEngine()
        let recording = try failDictation(armed: nil)
        handOff(newer)
        _ = keyboardTakes(newer)
        try assertRetriesTouchNothing(recording, "taken")

        keyboardEnds(.refused(newer))

        XCTAssertEqual(coordinator.lastResult, newer)
        XCTAssertEqual(RecoveredTranscriptionChannel.current(), newer)
        await retry(recording)
        XCTAssertEqual(coordinator.status, .ready)
        XCTAssertEqual(RecoveredTranscriptionChannel.current(), newer, "the keyboard still offers it")
    }

    /// Nothing on its way: a retry that is refused says why, and Home keeps the last transcription.
    func testARefusedRetryKeepsTheLastTranscription() throws {
        ProFeatureSwitches.shared.set(.history, isOn: false)
        let modeGone = try XCTUnwrap(store.keep(speech, smartModeID: "gone"))
        let unreadable = try XCTUnwrap(store.keep(speech))
        let lost = try XCTUnwrap(store.keep(speech))
        try FileManager.default.setAttributes(
            [.posixPermissions: 0], ofItemAtPath: folder.appendingPathComponent(unreadable.id).path)
        try FileManager.default.removeItem(at: folder.appendingPathComponent(lost.id))
        for (recording, sentence) in [
            (modeGone, DictationFailureMessage.smartModeUnavailable("gone")),
            (unreadable, DictationFailureMessage.recordingKept),
            (lost, DictationFailureMessage.unexplainedFailure)
        ] {
            coordinator.resetStatus()
            coordinator.lastResult = newer

            XCTAssertTrue(coordinator.retryFailedRecording(recording))

            XCTAssertEqual(coordinator.status, .failed)
            XCTAssertEqual(DictationErrorChannel.current, sentence)
            XCTAssertEqual(coordinator.lastResult, newer)
            XCTAssertEqual(coordinator.retryableRecording, recording == lost ? nil : recording)
        }
    }

    // MARK: - Deleting a recovered text

    /// Home shows the text of a retry twice: its own row, and the last transcription.
    func testDeletingARecoveredTextEmptiesItsPreviewOnly() throws {
        ProFeatureSwitches.shared.set(.history, isOn: false)
        coordinator.dictationRun = DictationRun(retrying: try XCTUnwrap(store.keep(speech)).id)
        finish("Bonjour à tous.")
        coordinator.deleteRecoveredText(try XCTUnwrap(store.texts.first).id)
        XCTAssertTrue(store.texts.isEmpty)
        XCTAssertNil(coordinator.lastResult)

        // The same words, dictated since.
        coordinator.dictationRun = DictationRun(retrying: try XCTUnwrap(store.keep(speech)).id)
        finish("Bonjour à tous.")
        let same = coordinator.lastResult
        coordinator.lastResult = same
        coordinator.deleteRecoveredText(try XCTUnwrap(store.texts.first).id)
        XCTAssertTrue(store.texts.isEmpty)
        XCTAssertEqual(coordinator.lastResult, same)
    }

    /// The row stays when its file does, and so does the preview.
    func testARecoveredTextThatCannotBeDeletedKeepsItsPreview() throws {
        ProFeatureSwitches.shared.set(.history, isOn: false)
        coordinator.dictationRun = DictationRun(retrying: try XCTUnwrap(store.keep(speech)).id)
        finish("Bonjour à tous.")
        let text = try XCTUnwrap(store.texts.first)
        let path = folder.appendingPathComponent(text.id).path
        try FileManager.default.setAttributes([.immutable: true], ofItemAtPath: path)
        defer { try? FileManager.default.setAttributes([.immutable: false], ofItemAtPath: path) }

        coordinator.deleteRecoveredText(text.id)

        XCTAssertEqual(store.texts, [text])
        XCTAssertNotNil(coordinator.lastResult)
    }

    // MARK: - Clear history and the keyboard's dictations

    private func claimed(ago age: TimeInterval) -> PendingDictation {
        PendingDictation(raw: "Bonjour à tous.", policy: policy, recordingDuration: 3, documentIdentifier: "field",
                         claimedAt: Date().timeIntervalSince1970 - age)
    }

    func testClearHistoryDeletesTheTextTheKeyboardOffers() {
        RecoveredTranscriptionChannel.note(.refused("Bonjour à tous."))
        coordinator.lastResult = "Bonjour à tous."

        XCTAssertNil(VoiceNoteProcessor.shared.clearHistory())

        XCTAssertNil(RecoveredTranscriptionChannel.current())
        XCTAssertNil(coordinator.lastResult, "Home no longer shows it")
    }

    /// The audio a failed Smart Mode leaves goes with the history (#1441): neither the failure on
    /// screen nor Home, which lists the store, offers "Try again" for it.
    func testClearHistoryDeletesTheAudioOfASmartModeThatFailed() async throws {
        let polish = try await prepareForPolish()
        polish.error = NSError(domain: "test", code: 1)
        try await dictateInApp(armed: SmartModeCatalogue.translate(to: .english))
        try await wait("it fails") { coordinator.status == .failed }
        let recording = try XCTUnwrap(store.recordings.first)
        let file = folder.appendingPathComponent(recording.id).path
        XCTAssertTrue(FileManager.default.fileExists(atPath: file))
        XCTAssertEqual(coordinator.retryableRecording, recording)

        XCTAssertNil(VoiceNoteProcessor.shared.clearHistory())

        XCTAssertTrue(store.isEmpty)
        XCTAssertFalse(FileManager.default.fileExists(atPath: file), "its audio is still on disk")
        XCTAssertEqual(coordinator.status, .failed, "the failure is still on screen")
        XCTAssertNil(coordinator.retryableRecording, "\"Try again\" is still offered")
    }

    private func journalled() -> [String] {
        PolishEventStore.readAll(applyingRetention: true).map(\.raw)
    }

    /// Unsigned builds have no App Group container on some simulators, so no journal to read.
    private func journalFile() throws -> URL {
        guard let url = PolishEventStore.fileURL else { throw XCTSkip("no App Group container") }
        return url
    }

    /// `prepareForPolish`, with History on and the real journal, both empty.
    private func prepareForAClear() async throws {
        _ = try await prepareForPolish()
        ProFeatureSwitches.shared.set(.history, isOn: true)
        XCTAssertNil(VoiceNoteProcessor.shared.clearHistory())
        addTeardownBlock { @MainActor in _ = VoiceNoteProcessor.shared.clearHistory() }
    }

    private func waitingPolishWithJournal() -> WaitingPolishEngine {
        let engine = WaitingPolishEngine()
        PolishCoordinator.shared.service = PolishService(sink: PolishMetricsRing(), engine: engine, now: Date.init)
        return engine
    }

    /// PR #1449. Its polish goes on once the user has closed the retry: the text must not come back
    /// after "Clear history", in the journal or anywhere else. Closed or not when the clear comes.
    func testClearHistoryMakesTheRetryUnderWayLapse() async throws {
        try await prepareForAClear()
        for isClosedFirst in [true, false] {
            let context = isClosedFirst ? "closed" : "under way"
            var polish = waitingPolishWithJournal()
            XCTAssertTrue(coordinator.retryFailedRecording(try failDictation(armed: nil)))
            try await wait("the polish runs, \(context)") { polish.isAsked && coordinator.status == .processing }
            if isClosedFirst { coordinator.resetStatus() }

            XCTAssertNil(VoiceNoteProcessor.shared.clearHistory())
            polish.mayAnswer = true
            try await Task.sleep(for: .seconds(1))

            XCTAssertEqual(coordinator.status, .idle, context)
            XCTAssertNil(coordinator.lastResult, context)
            XCTAssertTrue(TranscriptionHistoryStore.shared.records.isEmpty, context)
            XCTAssertTrue(store.isEmpty, context)
            XCTAssertTrue(store.texts.isEmpty, context)
            XCTAssertEqual(journalled(), [], context)
            if let journal = PolishEventStore.fileURL {
                XCTAssertEqual(try Data(contentsOf: journal).count, 0, "nothing in the file, \(context)")
            }

            // The next retry and the next dictation are new ones.
            for isRetry in [true, false] {
                polish = waitingPolishWithJournal()
                polish.mayAnswer = true
                if isRetry {
                    await retry(try failDictation(armed: nil))
                } else {
                    try await dictateInApp(armed: nil)
                }
                try await wait("it ends, \(context)") { coordinator.status == .ready }
                XCTAssertEqual(clean(coordinator.lastResult), Self.polished, context)
                XCTAssertEqual(TranscriptionHistoryStore.shared.records.count, isRetry ? 1 : 2, context)
                if PolishEventStore.fileURL != nil { XCTAssertEqual(journalled().count, isRetry ? 1 : 2, context) }
                coordinator.resetStatus()
            }
            XCTAssertNil(VoiceNoteProcessor.shared.clearHistory())
        }
    }

    /// PR #1449. The clear lands while the line of the retry is being written, after the journal has
    /// read that nobody closed it. The journal asks through the closure, so the clear is made there.
    func testAClearWhileTheLineOfARetryIsWrittenLeavesNothingInTheJournal() async throws {
        try await prepareForAClear()
        let journal = try journalFile()
        let polish = waitingPolishWithJournal()
        XCTAssertTrue(coordinator.retryFailedRecording(try failDictation(armed: nil)))
        try await wait("the polish runs") { polish.isAsked && coordinator.status == .processing }
        let run = try XCTUnwrap(coordinator.dictationRun)
        let entry = PolishDebugEntry(raw: "Bonjour à tous.", polished: "Bonjour à tous.", metrics: PolishMetrics(
            engine: "waiting", mode: "natural", targetLanguage: .french, detectedLanguage: "fr",
            rawCharCount: 15, polishedCharCount: 15, latencyMs: 1, outcome: .success))

        await PolishMetricsRing.$clearNumberWhenClosed.withValue({
            let closed = run.clearNumberWhenClosed
            XCTAssertNil(closed, "the retry is still under way")
            XCTAssertNil(VoiceNoteProcessor.shared.clearHistory())
            return closed
        }, operation: { await PolishMetricsRing().record(entry) })

        XCTAssertTrue(run.wasAbandoned, "the clear ended the retry")
        XCTAssertEqual(journalled(), [])
        XCTAssertEqual(try Data(contentsOf: journal).count, 0, "nothing in the file")
        polish.mayAnswer = true
        try await Task.sleep(for: .seconds(1))
        XCTAssertEqual(try Data(contentsOf: journal).count, 0, "nor from its own polish")
    }

    /// The same for a dictation made in the app: closed before the clear, it writes nothing after
    /// it. Without a clear its line is written as before, closed or not.
    func testADictationClosedBeforeAClearWritesNothingInTheJournal() async throws {
        try await prepareForAClear()
        let journal = try journalFile()
        AppGroup.defaults.removeObject(forKey: SharedKeys.clearNumber)
        for clears in [false, true] {
            let polish = waitingPolishWithJournal()
            try await dictateInApp(armed: nil)
            try await wait("the polish runs") { polish.isAsked && coordinator.status == .processing }
            coordinator.resetStatus()
            if clears { XCTAssertNil(VoiceNoteProcessor.shared.clearHistory()) }
            polish.mayAnswer = true
            try await Task.sleep(for: .seconds(1))

            XCTAssertEqual(coordinator.status, .idle)
            XCTAssertNil(coordinator.lastResult)
            XCTAssertEqual(journalled().count, clears ? 0 : 1, "clears: \(clears)")
            let file = try String(contentsOf: journal, encoding: .utf8)
            if clears {
                XCTAssertEqual(file, "", "nothing in the file")
            } else {
                XCTAssertFalse(file.contains("clearNumber"), "never cleared: the line is the one of before")
            }
        }
    }

    /// The dictation made after the clear is another one: its line is written, even when the polish
    /// of the one closed before the clear ends last.
    func testADictationAfterAClearIsInTheJournalWhenTheClosedOneEndsLast() async throws {
        try await prepareForAClear()
        _ = try journalFile()
        let old = waitingPolishWithJournal()
        try await dictateInApp(armed: nil)
        try await wait("the first polish runs") { old.isAsked && coordinator.status == .processing }
        coordinator.resetStatus()
        XCTAssertNil(VoiceNoteProcessor.shared.clearHistory())

        // A service of its own: on the same one, the new polish would cancel the old.
        let new = waitingPolishWithJournal()
        new.mayAnswer = true
        try await dictateInApp(armed: nil)
        try await wait("the new one ends") { coordinator.status == .ready }
        let line = PolishEventStore.readAll(applyingRetention: true).map(\.id)
        XCTAssertEqual(line.count, 1)
        old.mayAnswer = true
        try await Task.sleep(for: .seconds(1))

        XCTAssertEqual(PolishEventStore.readAll(applyingRetention: true).map(\.id), line)
        XCTAssertEqual(clean(coordinator.lastResult), Self.polished)
    }

    /// A dictation still running at a clear counts as a new one: it is kept (#1441).
    func testClearHistoryLeavesTheDictationUnderWayInTheApp() async throws {
        try await prepareForAClear()
        let polish = waitingPolishWithJournal()
        try await dictateInApp(armed: nil)
        try await wait("the polish runs") { polish.isAsked && coordinator.status == .processing }

        XCTAssertNil(VoiceNoteProcessor.shared.clearHistory())
        XCTAssertEqual(coordinator.status, .processing)
        polish.mayAnswer = true
        try await wait("it ends") { coordinator.status == .ready }

        XCTAssertEqual(clean(coordinator.lastResult), Self.polished)
        XCTAssertEqual(TranscriptionHistoryStore.shared.records.count, 1)
        if PolishEventStore.fileURL != nil { XCTAssertEqual(journalled().count, 1) }
    }

    /// Handed to a keyboard that has not taken it yet, or taken by one that is polishing it: it
    /// may still be typed. Home no longer shows it (#1441).
    func testClearHistoryLeavesADictationOnItsWayToTheKeyboard() {
        handOff("Bonjour à tous.")
        XCTAssertNil(VoiceNoteProcessor.shared.clearHistory())
        XCTAssertEqual(UnclaimedHandoff.waitingRaw()?.hasPrefix("Bonjour"), true)
        XCTAssertNil(coordinator.lastResult)
        _ = UnclaimedHandoff.withdraw()

        let pending = claimed(ago: 1)
        PendingDictationChannel.store(pending)
        coordinator.lastResult = pending.raw
        XCTAssertNil(VoiceNoteProcessor.shared.clearHistory())
        XCTAssertEqual(PendingDictationChannel.current, pending)
        XCTAssertTrue(pending.mayInsert(into: "field", keyboardIsAttached: true))
        XCTAssertNil(coordinator.lastResult)
    }

    /// Taken by a keyboard that never finishes it. As before #933, it goes with no offer.
    func testADictationClearedThenExpiredIsNeitherKeptNorOffered() {
        let pending = claimed(ago: 60)
        PendingDictationChannel.store(pending)
        coordinator.beginPolishHandoff(session: coordinator.dictationGeneration, preview: pending.raw)

        XCTAssertNil(VoiceNoteProcessor.shared.clearHistory())
        XCTAssertTrue(pending.isExpired())
        XCTAssertFalse(pending.mayRecover(into: "field", keyboardIsAttached: true))
        coordinator.polishHandoffTimedOut(armedFor: coordinator.dictationGeneration)

        XCTAssertNil(PendingDictationChannel.current)
        XCTAssertNil(RecoveredTranscriptionChannel.current())
        XCTAssertEqual(RecoveredTranscriptionChannel.offer(pastes: true), .none)
    }

    /// The history is empty by then: the alert must name what is left, and the button must
    /// still work for the user to try again.
    func testClearHistorySaysTheRecordingsAreLeftAndCanBeTriedAgain() throws {
        let recording = try XCTUnwrap(store.keep(speech))
        XCTAssertTrue(store.keepText("Un texte retrouvé.", of: try XCTUnwrap(store.keep(speech)).id))
        for name in [recording.id, "left.tmp"] {
            let path = folder.appendingPathComponent(name).path
            if name == "left.tmp" {
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                XCTAssertTrue(FileManager.default.createFile(atPath: path, contents: Data()))
            }
            try FileManager.default.setAttributes([.immutable: true], ofItemAtPath: path)
            defer { try? FileManager.default.setAttributes([.immutable: false], ofItemAtPath: path) }

            let failure = VoiceNoteProcessor.shared.clearHistory()

            XCTAssertEqual(failure, .recordingsLeft, name)
            XCTAssertFalse(store.isEmpty, "something is left to clear: \(name)")
            try FileManager.default.setAttributes([.immutable: false], ofItemAtPath: path)
            XCTAssertNil(VoiceNoteProcessor.shared.clearHistory(), name)
            XCTAssertTrue(store.isEmpty, name)
        }
    }
}
