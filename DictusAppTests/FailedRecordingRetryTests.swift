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
        AppGroup.defaults.removeObject(forKey: SharedKeys.historyClearedAt)
        historyWasOn = ProFeatureSwitches.shared.isOn(.history)
    }

    override func tearDown() async throws {
        ProFeatureSwitches.shared.set(.history, isOn: historyWasOn)
        PendingDictationChannel.clear()
        RecoveredTranscriptionChannel.clear()
        coordinator.resetStatus()
        coordinator.dictationRun = nil
        DictationErrorChannel.clear()
        store.deleteAll()
        AppGroup.defaults.removeObject(forKey: SharedKeys.historyClearedAt)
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

    /// With the paste pill off, an unclaimed text is not offered at all (#881).
    private func turnPastePillOn() {
        let key = SharedKeys.keyboardPasteTranscription
        let pastes = AppGroup.defaults.object(forKey: key)
        AppGroup.defaults.set(true, forKey: key)
        addTeardownBlock { AppGroup.defaults.set(pastes, forKey: key) }
    }

    private func handOff(_ text: String) {
        coordinator.handOffToKeyboard(
            transcript: DictationTranscript(engine: text, corrected: text), languagePolicy: policy,
            smartMode: SmartModeResolution(mode: nil), audioDuration: 3, session: coordinator.dictationGeneration)
        addTeardownBlock { @MainActor in _ = UnclaimedHandoff.withdraw() }
    }

    /// The keyboard was killed as it ended an earlier dictation: its record must not hide the
    /// text of the next one, which no keyboard claims.
    func testARecordLeftByAKilledKeyboardDoesNotHideAnUnclaimedText() throws {
        try XCTSkipIf(AppGroup.containerURL == nil, "an unsigned build has no App Group container")
        turnPastePillOn()
        let orphan = pendingLongText(age: 60)
        PendingDictationChannel.store(orphan)
        XCTAssertTrue(PendingDictationChannel.conclude(orphan))
        PendingDictationChannel.store(orphan)
        handOff("Bonjour.")

        coordinator.polishHandoffTimedOut(armedFor: coordinator.dictationGeneration)

        XCTAssertNil(PendingDictationChannel.current)
        XCTAssertEqual(RecoveredTranscriptionChannel.pasteable(), "Bonjour.")
    }

    /// The keyboard claims the raw after the timer has looked for a claim and before it is done:
    /// `$status` fires inside `updateStatus(.idle)`.
    func testAClaimDuringTheTimeoutIsWithdrawnAndNoOtherIs() {
        turnPastePillOn()
        for (claimed, isWithdrawn) in [("Bonjour.", true), ("Une autre.", false)] {
            RecoveredTranscriptionChannel.clear()
            PendingDictationChannel.clear()
            handOff("Bonjour.")
            // Already taken off the hand-off by the keyboard, which has not written its claim yet.
            AppGroup.defaults.removeObject(forKey: SharedKeys.lastTranscription)
            let claim = PendingDictation(raw: claimed, policy: policy, recordingDuration: 3, documentIdentifier: nil)
            var claims = 0
            let observer = coordinator.$status.dropFirst().first { $0 == .idle }.sink { _ in
                claims += 1
                PendingDictationChannel.store(claim)
            }

            coordinator.polishHandoffTimedOut(armedFor: coordinator.dictationGeneration)
            observer.cancel()

            XCTAssertEqual(claims, 1)
            XCTAssertEqual(PendingDictationChannel.current == nil, isWithdrawn, claimed)
            XCTAssertEqual(RecoveredTranscriptionChannel.current() != nil, isWithdrawn, claimed)
            XCTAssertEqual(PendingDictationChannel.conclude(claim), !isWithdrawn, "the keyboard types it: \(claimed)")
        }
    }

    /// The same for a hand-off no keyboard finishes, claimed or not.
    func testTheTextOfferedAfterAHandOffIsTheOneAfterThePasses() throws {
        turnPastePillOn()
        for isClaimed in [true, false] {
            RecoveredTranscriptionChannel.clear()
            coordinator.handOffToKeyboard(
                transcript: processed, languagePolicy: policy, smartMode: SmartModeResolution(mode: nil),
                audioDuration: 3, session: coordinator.dictationGeneration)
            let handedOff = try XCTUnwrap(UnclaimedHandoff.waitingRaw())
            if isClaimed {
                PendingDictationChannel.store(PendingDictation(
                    raw: handedOff, policy: policy, recordingDuration: 3, documentIdentifier: nil))
            }

            coordinator.polishHandoffTimedOut(armedFor: coordinator.dictationGeneration)

            let offered = try XCTUnwrap(RecoveredTranscriptionChannel.current(), "claimed: \(isClaimed)")
            XCTAssertEqual(offered.trimmingCharacters(in: .whitespaces), processed.text)
        }
        UnclaimedHandoff.withdraw()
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

    /// The raw of "→ EN" is French: offering to paste it would pass it off as the translation.
    func testAnExpiredSmartModeIsNotOfferedAsItsResult() throws {
        let mode = try XCTUnwrap(SmartModeCatalogue.builtIns.first)
        PendingDictationChannel.store(PendingDictation(
            raw: "Bonjour à tous.", policy: policy, smartMode: mode, recordingDuration: 3,
            documentIdentifier: nil, claimedAt: Date().timeIntervalSince1970 - 60))

        coordinator.sweepExpiredPendingDictation()

        XCTAssertNil(PendingDictationChannel.current)
        XCTAssertEqual(RecoveredTranscriptionChannel.current(), "Bonjour à tous.")
        XCTAssertNil(RecoveredTranscriptionChannel.pasteable())
        XCTAssertEqual(RecoveredTranscriptionChannel.offer(pastes: true), .openInApp)

        coordinator.lastResult = nil
        coordinator.showWaitingTranscriptionAtLaunch()
        XCTAssertEqual(coordinator.lastResult, "Bonjour à tous.")
        XCTAssertEqual(coordinator.unappliedSmartMode, SmartMode.localizedDisplayName(identifier: mode.id, fallback: mode.displayName))
        coordinator.lastResult = "Une autre."
        XCTAssertNil(coordinator.unappliedSmartMode)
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

    // MARK: - One ending for a dictation the keyboard is polishing

    /// 1,000 characters give the keyboard's watchdog 40 s, and the app's 45.
    private func pendingLongText(age: TimeInterval) -> PendingDictation {
        PendingDictation(
            raw: String(repeating: "mot ", count: 250), policy: policy, recordingDuration: 60,
            documentIdentifier: nil, claimedAt: Date().timeIntervalSince1970 - age)
    }

    func testALaunchDuringALongGenerationLeavesItToTheKeyboard() {
        let pending = pendingLongText(age: 35)
        PendingDictationChannel.store(pending)

        coordinator.sweepExpiredPendingDictation()

        XCTAssertNil(RecoveredTranscriptionChannel.current())
        XCTAssertEqual(PendingDictationChannel.current, pending)
    }

    /// The keyboard was suspended, not dead: it comes back after the user pasted the text.
    func testASweptDictationIsOverForTheKeyboard() {
        let pending = pendingLongText(age: 50)
        PendingDictationChannel.store(pending)

        coordinator.sweepExpiredPendingDictation()

        XCTAssertEqual(RecoveredTranscriptionChannel.take()?.hasPrefix(pending.raw), true)
        XCTAssertFalse(PendingDictationChannel.conclude(pending))
    }

    /// Launched a moment before the keyboard's time is up, and the keyboard is dead.
    func testADictationThatExpiresAfterTheLaunchIsStillRecovered() async throws {
        PendingDictationChannel.store(pendingLongText(age: 44.5))
        coordinator.sweepExpiredPendingDictation()
        XCTAssertNil(RecoveredTranscriptionChannel.current())

        for _ in 0..<500 where RecoveredTranscriptionChannel.current() == nil {
            try await Task.sleep(nanoseconds: 10_000_000)
        }

        XCTAssertNotNil(RecoveredTranscriptionChannel.pasteable())
        XCTAssertNil(PendingDictationChannel.current)
    }

    /// The app died after its marker and before the text; this is the launch that follows.
    func testALaunchFinishesTheEndingAnEarlierProcessDiedIn() throws {
        // Without the container no marker is written, and this would pass proving nothing.
        // `PendingDictationTests` covers the same rule with a folder of its own.
        try XCTSkipIf(AppGroup.containerURL == nil, "an unsigned build has no App Group container")
        let pending = pendingLongText(age: 50)
        PendingDictationChannel.store(pending)
        coordinator.sweepExpiredPendingDictation()
        RecoveredTranscriptionChannel.clear()
        PendingDictationChannel.store(pending)
        XCTAssertFalse(PendingDictationChannel.conclude(pending), "the marker is there")

        coordinator.sweepExpiredPendingDictation()

        XCTAssertEqual(RecoveredTranscriptionChannel.pasteable()?.hasPrefix(pending.raw), true)
        XCTAssertNil(PendingDictationChannel.current)
    }

    /// The keyboard no longer offers a text the app withdrew, so the app has to.
    func testAWithdrawnDictationIsOfferedByTheApp() throws {
        let mode = try XCTUnwrap(SmartModeCatalogue.builtIns.first)
        let pending = PendingDictation(
            raw: "Bonjour à tous.", policy: policy, smartMode: mode, recordingDuration: 3, documentIdentifier: nil)
        PendingDictationChannel.store(pending)
        coordinator.beginPolishHandoff(session: coordinator.dictationGeneration, preview: pending.raw)

        coordinator.polishHandoffTimedOut(armedFor: coordinator.dictationGeneration)

        XCTAssertEqual(RecoveredTranscriptionChannel.current(), "Bonjour à tous.")
        XCTAssertEqual(RecoveredTranscriptionChannel.unappliedMode()?.identifier, mode.id)
        XCTAssertFalse(PendingDictationChannel.conclude(pending))
    }

    // MARK: - The Smart Mode of a retry

    /// Always hears the same sentence, and counts how often it is asked.
    private final class HearingEngine: SpeechModelProtocol {
        let engineName = "Test"
        let isReady = true
        private(set) var transcriptions = 0
        func prepare(modelIdentifier: String) async throws {}
        func runWarmInference() async throws {}
        func transcribe(audioSamples: [Float], language: String?) async throws -> SpeechTranscription {
            transcriptions += 1
            return SpeechTranscription(text: "Bonjour à tous.", confidence: nil)
        }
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
    /// translation they asked for. No simulator can translate, so the retry fails and says so.
    func testARetryKeepsTheTranslationItWasDictatedFor() async throws {
        _ = try await loadHearingEngine()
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

    // MARK: - Clear history and the text of an unfinished keyboard dictation

    private func unfinished(claimedAgo age: TimeInterval) throws -> PendingDictation {
        PendingDictation(raw: "Bonjour à tous.", policy: policy, smartMode: try XCTUnwrap(SmartModeCatalogue.builtIns.first),
                         recordingDuration: 3, documentIdentifier: nil, claimedAt: Date().timeIntervalSince1970 - age)
    }

    /// What the next launch does with what is left in the App Group.
    private func relaunch() {
        coordinator.lastResult = nil
        coordinator.sweepExpiredPendingDictation()
        coordinator.showWaitingTranscriptionAtLaunch()
    }

    func testClearHistoryDeletesATextTheKeyboardCouldNotType() throws {
        ProFeatureSwitches.shared.set(.history, isOn: false)
        PendingDictationChannel.store(try unfinished(claimedAgo: 60))
        relaunch()
        XCTAssertEqual(coordinator.lastResult, "Bonjour à tous.", "Home shows it")

        XCTAssertNil(VoiceNoteProcessor.shared.clearHistory())

        XCTAssertNil(RecoveredTranscriptionChannel.current())
        XCTAssertEqual(RecoveredTranscriptionChannel.offer(pastes: true), .none)
        XCTAssertNil(coordinator.lastResult, "Home no longer shows it")
        relaunch()
        XCTAssertNil(coordinator.lastResult)
    }

    /// One DictusApp died before finishing: over for every keyboard, so it goes at once.
    func testClearHistoryDeletesAnEndingCutShort() throws {
        let pending = try unfinished(claimedAgo: 60)
        PendingDictationChannel.store(pending)
        XCTAssertTrue(PendingDictationChannel.offerUnfinished(pending))
        RecoveredTranscriptionChannel.clear()
        PendingDictationChannel.store(pending)

        XCTAssertNil(VoiceNoteProcessor.shared.clearHistory())

        XCTAssertNil(PendingDictationChannel.current)
        XCTAssertFalse(PendingDictationChannel.conclude(pending), "the keyboard types and offers nothing")
        relaunch()
        XCTAssertNil(RecoveredTranscriptionChannel.current())
        XCTAssertNil(coordinator.lastResult)
    }

    /// The keyboard is still at work on it, or was killed just before the clear. It keeps the
    /// right to type; whether DictusApp ends it on its timer or at a later launch, the text is
    /// shown nowhere.
    func testADictationTheKeyboardNeverFinishesDoesNotComeBackAfterAClear() throws {
        for isRelaunched in [false, true] {
            let pending = try unfinished(claimedAgo: 1)
            PendingDictationChannel.store(pending)
            coordinator.beginPolishHandoff(session: coordinator.dictationGeneration, preview: pending.raw)

            XCTAssertNil(VoiceNoteProcessor.shared.clearHistory())
            XCTAssertEqual(PendingDictationChannel.current, pending, "the keyboard may still type it")

            if isRelaunched {
                coordinator.endPolishHandoff(abandonedAs: nil)
                // The same record, once expired.
                PendingDictationChannel.store(try unfinished(claimedAgo: 60))
                relaunch()
            } else {
                coordinator.polishHandoffTimedOut(armedFor: coordinator.dictationGeneration)
            }

            XCTAssertNil(PendingDictationChannel.current, "relaunched=\(isRelaunched)")
            XCTAssertNil(RecoveredTranscriptionChannel.current(), "relaunched=\(isRelaunched)")
            XCTAssertNil(coordinator.lastResult, "relaunched=\(isRelaunched)")
        }
    }

    /// Handed to a keyboard that has not taken it yet, and never does.
    func testATextNoKeyboardClaimsDoesNotComeBackAfterAClear() {
        turnPastePillOn()
        for pastes in [true, false] {
            AppGroup.defaults.set(pastes, forKey: SharedKeys.keyboardPasteTranscription)
            handOff("Bonjour à tous.")

            XCTAssertNil(VoiceNoteProcessor.shared.clearHistory())
            XCTAssertNotNil(UnclaimedHandoff.waitingRaw(), "the keyboard may be about to take it")

            coordinator.polishHandoffTimedOut(armedFor: coordinator.dictationGeneration)
            XCTAssertNil(UnclaimedHandoff.waitingRaw(), "pastes=\(pastes)")
            XCTAssertNil(RecoveredTranscriptionChannel.current(), "pastes=\(pastes)")
        }
    }

    // MARK: - Clear history and the last text shared with the keyboard (#1441)

    private func sharedTexts() -> [String] {
        [SharedKeys.lastTranscription, SharedKeys.lastTranscriptionEngineRaw, SharedKeys.lastPolishedTranscription]
            .filter { AppGroup.defaults.string(forKey: $0) != nil }
    }

    /// DictusApp was killed after the clear, and the keyboard finished without it, or never took
    /// the text. The next launch deletes it before Home, the banner or the pill can show it.
    func testTheLaunchAfterAClearDeletesTheTextLeftToTheKeyboard() {
        turnPastePillOn()
        let defaults = AppGroup.defaults
        addTeardownBlock { PolishedTextChannel.clear() }
        for ending in [PolishedTextChannel.Ending.inserted("Bonjour."), .refused("Bonjour."), .nothing] {
            handOff("Bonjour.")
            coordinator.endPolishHandoff(abandonedAs: nil)
            let handedOffAt = Date().timeIntervalSince1970 - 60
            defaults.set(handedOffAt, forKey: SharedKeys.lastTranscriptionTimestamp)
            defaults.set(handedOffAt + 1, forKey: SharedKeys.historyClearedAt)
            if ending != .nothing {
                // As the keyboard takes it.
                defaults.removeObject(forKey: SharedKeys.lastTranscription)
                defaults.removeObject(forKey: SharedKeys.lastTranscriptionPolicy)
                PolishedTextChannel.record(ending, handedOffAt: handedOffAt)
                RecoveredTranscriptionChannel.note(ending, handedOffAt: handedOffAt)
            }
            XCTAssertFalse(sharedTexts().isEmpty)

            relaunch()

            XCTAssertEqual(sharedTexts(), [], ending.logOutcome)
            XCTAssertNil(coordinator.lastResult, ending.logOutcome)
            XCTAssertEqual(RecoveredTranscriptionChannel.offer(pastes: true), .none, ending.logOutcome)
            XCTAssertEqual(RecoveredTranscriptionChannel.offer(pastes: false), .none, ending.logOutcome)
        }
    }

    /// No keyboard takes it and DictusApp stays open: it goes as soon as no keyboard may type
    /// it, without waiting for the hand-off's timer or the next launch.
    func testATextNoKeyboardTakesGoesSecondsAfterTheClear() async throws {
        handOff("Bonjour.")
        coordinator.endPolishHandoff(abandonedAs: nil)
        XCTAssertNil(VoiceNoteProcessor.shared.clearHistory())
        XCTAssertEqual(sharedTexts(), [SharedKeys.lastTranscription])

        for _ in 0..<1_000 where !sharedTexts().isEmpty { try await Task.sleep(for: .milliseconds(10)) }

        XCTAssertEqual(sharedTexts(), [])
        XCTAssertNil(RecoveredTranscriptionChannel.current())
    }

    /// A new dictation is handed over before the keyboard ends the one from before the clear.
    func testANewDictationSurvivesTheEndOfTheOneFromBeforeTheClear() throws {
        let defaults = AppGroup.defaults
        addTeardownBlock { PolishedTextChannel.clear() }
        handOff("Ancienne.")
        let old = try XCTUnwrap(UnclaimedHandoff.handedOffAt()).timeIntervalSince1970
        let oldToken = defaults.string(forKey: SharedKeys.handoffToken)
        XCTAssertNil(VoiceNoteProcessor.shared.clearHistory())
        coordinator.endPolishHandoff(abandonedAs: "new-dictation")

        handOff("Nouvelle.")
        PolishedTextChannel.record(.inserted("Ancienne."), handedOffAt: old)
        defaults.set(oldToken, forKey: SharedKeys.lastPolishedHandoffToken)
        coordinator.polishHandoffFinished()

        XCTAssertEqual(PolishedTextChannel.read(), .nothing, "the old text")
        XCTAssertEqual(UnclaimedHandoff.waitingRaw(), "Nouvelle.")
        XCTAssertEqual(coordinator.lastResult, "Nouvelle.")
        XCTAssertNotNil(coordinator.polishHandoffSession, "the new one is still waited for")

        let new = try XCTUnwrap(UnclaimedHandoff.handedOffAt()).timeIntervalSince1970
        PolishedTextChannel.record(.refused("Nouvelle !"), handedOffAt: new)
        defaults.set(coordinator.polishHandoffToken, forKey: SharedKeys.lastPolishedHandoffToken)
        coordinator.polishHandoffFinished()
        XCTAssertEqual(coordinator.lastResult, "Nouvelle !")
    }
}
