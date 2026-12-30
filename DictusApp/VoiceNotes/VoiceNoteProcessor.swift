// DictusApp/VoiceNotes/VoiceNoteProcessor.swift
// Runs the shared voice note queue: decode, transcribe chunk by chunk, save (#620).
import Foundation
import UIKit
import DictusCore

/// The voice note queue's engine room.
///
/// ### The two paths of #620
///
/// - **Warm.** DictusApp is alive in the background — the warm audio engine of #106
///   keeps it so, with the standby Live Activity on screen. The share extension
///   posts `voiceNoteQueued`; this object takes the note out of the inbox at once
///   (which is how the extension learns the app is alive), transcribes it where it
///   is, in the background, and drives the standby pill with progress, then the
///   first lines. The user never leaves the conversation they shared from.
/// - **Cold.** The app is suspended or not running: nothing receives the post, the
///   extension says "Open Dictus, your voice note is waiting", and the queue starts
///   here the next time the app becomes active, with the list on screen.
///
/// ### The Smart Mode, right after the transcript (#627)
///
/// Once a note is transcribed, the queue runs its Smart Mode (Résumé by default) at
/// once, inside the same background task, so the card opens on a result instead of a
/// spinner. Apple's background budget can refuse that call (#315); a refusal, or the
/// background task expiring under it, stores nothing, and the card runs the mode on
/// open as it did before #627, without an error for the refusal itself.
///
/// ### What it never does
///
/// Touch the dictation. No status write, no session, no App Group key the keyboard
/// reads. The only thing a voice note shares with a dictation is the speech engine,
/// and that goes through `EngineAccessGate`, which serves the dictation first; and
/// before each chunk the queue also waits out any dictation in flight, so it never
/// starts work a user at the keyboard would then wait behind.
@MainActor
final class VoiceNoteProcessor: ObservableObject {

    static let shared = VoiceNoteProcessor()

    let store = VoiceNoteQueueStore.shared

    /// The voice note screen the app should present, set by a Live Activity tap or by
    /// the cold path. `MainTabView` binds to it.
    @Published var presentation: VoiceNoteStackRequest?

    /// The request whose screen really came up (`stackAppeared`). Only a request that was
    /// never drawn may outlive the activation (#1298).
    private var shownRequestID: UUID?

    /// Match the request, since another link can replace it before backgrounding.
    private var swipeBackBlockedID: UUID?
    /// A link blocked by the swipe-back overlay, for the next activation only (#1298).
    private var heldRequest: VoiceNoteStackRequest?

    private var runTask: Task<Void, Never>?
    private var backgroundTask: UIBackgroundTaskIdentifier = .invalid
    private var didStart = false

    private init() {}

    // MARK: - Entry points

    /// Listen for the share extension. Called once, at launch.
    func start() {
        guard !didStart else { return }
        didStart = true
        // Darwin callbacks arrive on an arbitrary thread; everything here is main-actor.
        DarwinNotificationCenter.addObserver(for: DarwinNotificationName.voiceNoteQueued) {
            Task { @MainActor in VoiceNoteProcessor.shared.noteQueuedWhileAlive() }
        }
        // The keyboard just showed or inserted a note (#639): mark it read now, so the
        // island and the cards follow while this process is alive in the background.
        DarwinNotificationCenter.addObserver(for: DarwinNotificationName.voiceNoteKeyboardReceipt) {
            Task { @MainActor in VoiceNoteProcessor.shared.reconcileKeyboardDeliveries(reason: "keyboardSignal") }
        }
        // Anything shared before this launch, and anything a dead process left
        // mid-transcription, is picked up now.
        store.ingestInbox()
        // A voice note History drops at its cap leaves the keyboard with it (#639,
        // decision C): set before anything here can append.
        TranscriptionHistoryStore.shared.onEvicted = { ids in
            VoiceNoteProcessor.shared.withdrawKeyboardDeliveries(ids, reason: "evictedFromHistory")
        }
        // And whatever the keyboard did with a transcript while this process was
        // not running (#637).
        reconcileKeyboardDeliveries(reason: "launch")
        // Every note still to transcribe joins the ring, interrupted ones included.
        VoiceNoteIslandDriver.shared.arrived(store.queue.stackable.filter { !$0.state.isFinished }.map(\.id))
        log("launch", "pending=\(store.queue.hasPendingWork)")
    }

    /// The warm path: a note arrived while this process was alive to hear it.
    private func noteQueuedWhileAlive() {
        // Written before the ingest: the extension reads it as soon as its sidecar is
        // gone, which the ingest does, possibly before the post below lands.
        AppGroup.defaults.set(LiveActivityManager.shared.hasLiveActivity, forKey: SharedKeys.voiceNoteAcceptedWithActivity)
        AppGroup.defaults.synchronize()
        let arrived = store.ingestInbox()
        guard !arrived.isEmpty else { return }
        DarwinNotificationCenter.post(DarwinNotificationName.voiceNoteAccepted)
        VoiceNoteIslandDriver.shared.arrived(arrived.map(\.id))
        let state = UIApplication.shared.applicationState
        log("accepted", "count=\(arrived.count) appState=\(state.rawValue) activity=\(LiveActivityManager.shared.hasLiveActivity)")
        processQueue()
    }

    /// The cold path, and every return to the app.
    func appBecameActive() {
        // Before anything can raise the stack: a note the user inserted from the
        // keyboard is read, and must not come back up as unread (#637).
        reconcileKeyboardDeliveries(reason: "active")
        VoiceNoteIslandDriver.shared.arrived(store.ingestInbox().map(\.id))
        if store.queue.hasPendingWork { processQueue() }
        // A link opened behind the cold-start overlay comes back now (#1298), before the
        // unread check below, so that check sees a screen already asked for. A link that
        // arrived with this activation is newer and already in `presentation`: it wins.
        if let held = heldRequest {
            heldRequest = nil
            if presentation == nil {
                presentation = held
                log("linkRestored", "source=\(held.source) focus=\(held.focus.map { String($0.uuidString.prefix(8)) } ?? "none")")
            }
        }
        // Any door into the app — icon, island, link, switcher, launch — raises the
        // stack when a note is ready and unread (smoke test of 7fdf2e1c). A finished
        // note's ring stays until it is read or its five minutes are up (#620
        // decision 4): opening the app is not reading the note.
        evaluatePresentation()
    }

    // MARK: - Raising the stack on its own

    private var presentationRecheck: Task<Void, Never>?

    /// Set by `MainTabView` while a screen that replaces the tab bar is up — the model
    /// preparation screen or the cold-start swipe-back overlay. Neither is a sheet, so
    /// UIKit's presented controller does not see them.
    var mainScreenBlocked = false {
        didSet { if oldValue && !mainScreenBlocked { evaluatePresentation() } }
    }

    /// Results waiting to be read: unread in History, or held by the queue when History
    /// is off. Notes still running do not count (`VoiceNoteStackPresentationPolicy`).
    private var readyUnreadCount: Int {
        TranscriptionHistoryStore.shared.unreadVoiceNotes.count
            + store.queue.notes.filter { $0.state == .done && $0.openedAt == nil }.count
    }

    /// Raise the stack if a note is ready and unread and nothing is in the way; if
    /// something is, ask again every two seconds while the app stays active.
    func evaluatePresentation() {
        guard UIApplication.shared.applicationState == .active else { return }
        let decision = VoiceNoteStackPresentationPolicy.decide(
            readyUnreadCount: readyUnreadCount,
            onboardingCompleted: AppGroup.defaults.bool(forKey: SharedKeys.hasCompletedOnboarding),
            dictationActive: DictationCoordinator.shared.status != .idle,
            somethingPresented: Self.somethingIsPresented || mainScreenBlocked,
            stackShowing: presentation != nil
        )
        switch decision {
        case .present:
            presentationRecheck?.cancel()
            presentationRecheck = nil
            presentation = VoiceNoteStackRequest(focus: nil, source: "auto")
        case .wait:
            guard presentationRecheck == nil else { return }
            presentationRecheck = Task { [weak self] in
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                guard let self, !Task.isCancelled else { return }
                self.presentationRecheck = nil
                self.evaluatePresentation()
            }
        case .none:
            presentationRecheck?.cancel()
            presentationRecheck = nil
        }
    }

    /// Whether a sheet or full-screen cover is up — the paywall, the trial screens,
    /// History, a settings sheet. Asked of UIKit rather than of each view's own flag,
    /// so a sheet added later is covered without anyone remembering to wire it here.
    private static var somethingIsPresented: Bool {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .contains { $0.isKeyWindow && $0.rootViewController?.presentedViewController != nil }
    }

    /// A card showed a note's outcome: the ring loses that segment (#620 decision 9).
    func noteRead(_ id: UUID) {
        PersistentLog.log(.diagnosticProbe(component: "VoiceNote", instanceID: "stack", action: "markRead",
                                           details: "id=\(id.uuidString.prefix(8))"))
        VoiceNoteIslandDriver.shared.read(id)
        // The keyboard keeps offering it: since #639 a note leaves the keyboard by time
        // (or a delete), not because it was read here.
    }

    /// The Live Activity opens the unread stack. A targeted link supplies a note ID.
    func open(_ target: UUID?) {
        // The island's link names no note; the share extension's cold-path link does.
        // A screen the activation already raised shows the same cards: keep it rather
        // than close and reopen it (never two presentations in a row).
        if target == nil, presentation != nil { return }
        // The newest request replaces one held from an earlier activation (#1298).
        heldRequest = nil
        presentation = VoiceNoteStackRequest(focus: target, source: target == nil ? "island" : "link")
    }

    func swipeBackOverlayBlocked(_ request: VoiceNoteStackRequest) {
        swipeBackBlockedID = request.id
    }

    /// The voice note screen of `request` is on screen. Called by `VoiceNoteStackView`.
    func stackAppeared(_ request: VoiceNoteStackRequest) {
        shownRequestID = request.id
    }

    /// The app left the foreground: the voice note screen closes with it, so the next
    /// activation opens a fresh one from what is unread then (`VoiceNoteStackSession`).
    ///
    /// Only an unseen link blocked by the swipe-back overlay survives (#1298).
    /// Other blockers, including a paywall, keep the one-activation rule (#620).
    func appWentToBackground() {
        // The keyboard is about to be the surface in front of the user: whatever it
        // inserted is read here, and whatever outlived its window leaves it (#637, #639).
        reconcileKeyboardDeliveries(reason: "background")
        defer { swipeBackBlockedID = nil }
        guard let request = presentation else { return }
        if request.id == swipeBackBlockedID, request.source != "auto", request.id != shownRequestID {
            heldRequest = request
            log("linkHeld", "source=\(request.source) focus=\(request.focus.map { String($0.uuidString.prefix(8)) } ?? "none")")
        }
        presentation = nil
    }

    /// Put a failed note back in the queue.
    func retry(_ id: UUID) {
        store.mutate { $0.retry(id) }
        processQueue()
    }

    // MARK: - The queue

    /// Start the loop if it is not running. Idempotent.
    func processQueue() {
        guard runTask == nil else { return }
        guard store.queue.next != nil else { return }
        runTask = Task { [weak self] in
            await self?.runLoop()
            self?.runTask = nil
            // The queue was what still needed the engine (#380).
            DictationCoordinator.shared.releaseWarmStateIfImmediate(after: "voiceNotes")
            // A switch to Parakeet may be waiting for the queue to end (#1057).
            NotificationCenter.default.post(name: .dictusVoiceNoteQueueFinished, object: nil)
        }
    }

    /// Whether the queue is transcribing, so an Immediately release waits for it (#380).
    var isRunning: Bool { runTask != nil }

    private func runLoop() async {
        beginBackgroundTask()
        defer { endBackgroundTask() }
        while let note = store.queue.next {
            // Per note, not per queue: the trial can end while a queue runs (#593).
            guard VoiceNoteAvailability.mayTranscribe(isEntitled: VoiceNoteAvailability.isEntitled) else {
                log("paused", "reason=notEntitled waiting=\(store.queue.waitingCount)")
                VoiceNoteIslandDriver.shared.paused()
                return
            }
            await transcribe(note)
        }
    }

    private func transcribe(_ note: VoiceNote) async {
        let started = Date()
        store.mutate { $0.update(note.id) { $0.state = .transcribing(progress: 0) } }
        DictationCoordinator.shared.extendWarmWindowForVoiceNote()

        // Apple's engine, picked with no downloaded model, transcribes too (#1057, #1056).
        if !AppGroup.defaults.bool(forKey: SharedKeys.modelReady),
           !(await AppleEngineAssets.dictatesWithAppleOnly(context: "voiceNote")) {
            return fail(note, .transcriptionFailed, detail: "no model downloaded")
        }
        guard let url = store.audioURL(for: note) else {
            return fail(note, .unreadable, detail: "audio missing")
        }

        let samples: [Float]
        do {
            samples = try await Task.detached(priority: .userInitiated) {
                try await SharedAudioDecoder.decode(url: url)
            }.value
        } catch let error as VoiceNoteDecodeError {
            return fail(note, Self.failure(for: error), detail: error.diagnosticDescription)
        } catch {
            return fail(note, .unreadable, detail: error.localizedDescription)
        }

        let duration = Double(samples.count) / SharedAudioDecoder.sampleRate
        store.mutate { $0.update(note.id) { $0.durationSeconds = Int(duration.rounded()) } }
        // Captured once per note, for #226's reason: the settings can change mid-queue.
        // The engine that dictates now, Apple's included (#1083); the Whisper fallback is
        // `ensureEngineReady`'s when nothing is elected.
        let requested = VoiceNoteSettings.load().languagePolicy(
            activeEngine: ActiveSpeechEngine.current()
                ?? ActiveSpeechEngine(engine: .whisperKit, identifier: "openai_whisper-small"),
            keyboardLanguage: SupportedLanguage.active
        )
        // A downloaded model reads the note whenever there is one, Apple's model only
        // without one (#1084, Pierre 2026-12-01). Read once per note, like the settings.
        let downloadedModel = VoiceNoteEngineRule.downloadedModelToLoad(
            choice: SpeechEngineChoice.read(from: AppGroup.defaults),
            modelReady: AppGroup.defaults.bool(forKey: SharedKeys.modelReady),
            activeModel: AppGroup.defaults.string(forKey: SharedKeys.activeModel)
        )
        let ranges = VoiceNoteChunker.ranges(for: samples)
        // `activeModelEngine`, not `engine` (#1084): Apple's, when picked, is only known once
        // loaded, and `finished` names it.
        log("started", "id=\(note.id.uuidString.prefix(8)) seconds=\(Int(duration)) chunks=\(ranges.count) mode=\(requested.mode.telemetryDescription) activeModelEngine=\(requested.engine.rawValue) downloadedModelOverApple=\(downloadedModel ?? "none")")

        var parts: [String] = []
        // With the engine that read it (#1084): Apple's, when picked, records `AP` and the
        // dictation language it was given, not the downloaded model's `PK` and `auto`.
        var policy = requested
        for (index, range) in ranges.enumerated() {
            await waitForDictationToEnd()
            DictationCoordinator.shared.extendWarmWindowForVoiceNote()
            let chunk = Array(samples[range])
            do {
                let chunkResult = try await EngineAccessGate.shared.withAccess(.voiceNote) {
                    try await DictationCoordinator.shared.transcribeVoiceNoteChunk(
                        chunk, languagePolicy: requested, downloadedModel: downloadedModel)
                }
                policy = chunkResult.policy
                let trimmed = chunkResult.text.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty { parts.append(trimmed) }
            } catch let error as TranscriptionError {
                // A chunk of silence inside a note is not a failure of the note.
                switch error {
                case .noSpeechDetected, .emptyAudio:
                    break
                case .notReady, .transcriptionFailed:
                    return fail(note, .transcriptionFailed, detail: error.diagnosticDescription)
                }
            } catch {
                return fail(note, .transcriptionFailed, detail: DictationFailureMessage.diagnostic(for: error))
            }
            let progress = Double(index + 1) / Double(ranges.count)
            store.mutate { $0.update(note.id) { $0.state = .transcribing(progress: progress) } }
        }

        let transcript = parts.joined(separator: " ")
        guard !transcript.isEmpty else { return fail(note, .noSpeech, detail: "empty transcript") }
        let record = TranscriptionRecord(id: note.id, text: transcript, policy: policy, duration: duration,
                                         createdAt: note.receivedAt, source: .sharedFile)
        // Before the text is stored, where a clear can delete it (#1448).
        let clearNumber = ClearHistory.currentNumber() ?? 0
        guard let completion = VoiceNoteLedger.shared.complete(record) else { return dropDeleted(note) }
        // Measured like a dictation's (#728), though the stats leave voice notes out:
        // every record the app writes carries the measure, so none is measured twice.
        if completion.savedToHistory {
            TranscriptionHistoryStore.shared.recordMeasuredLanguage(
                id: completion.record.id, rawText: completion.record.text)
        }
        // Not counted in `DictationTally` (#726, decided 2026-10-21): a shared voice
        // note is often someone else's voice, so its words are not "words dictated"
        // and typing them was never time the user would have spent.
        logWithdrawn(completion.withdrawnFromKeyboard, reason: "evictedFromQueue")
        // The text that was kept, for everything below: it is not this run's when History
        // already held the note (#1278).
        let kept = completion.record
        log("finished", "id=\(note.id.uuidString.prefix(8)) chars=\(kept.text.count) engine=\(kept.sttProvider) lang=\(kept.language) assumed=\(kept.languageWasAssumed) savedToHistory=\(completion.savedToHistory) elapsedMs=\(Int(Date().timeIntervalSince(started) * 1000))")
        announceToKeyboard(note, characters: kept.text.count, error: completion.keyboardError)
        VoiceNoteIslandDriver.shared.finished(note.id, succeeded: true)
        // A result that lands while the app is in front is ready and unread too.
        evaluatePresentation()
        // Still inside the queue's background task: the mode's result is then ready
        // before the user opens the card (#627). The island already shows the note as
        // ready; a card opened meanwhile attaches to this run rather than starting one.
        await runSmartModeInBackground(noteID: note.id, source: SmartModeSource(
            transcript: kept.text, language: kept.language,
            engine: policy.engine, durationSeconds: Int(duration.rounded()), clearNumber: clearNumber
        ))
    }

    // MARK: - The Smart Mode (#627)

    /// What a note's mode runs on: its transcript and what the card shows beside it.
    struct SmartModeSource {
        let transcript: String
        /// `TranscriptionRecord.language`: a language code, or the auto-detected marker.
        let language: String
        let engine: SpeechEngine?
        let durationSeconds: Int?
        /// The clear number the transcript was read under, 0 before the first clear. A run
        /// that ends after "Clear history" leaves no line in the diagnostic journal, which
        /// would hold the transcript for seven more days (#1448). No default: whoever read the
        /// transcript says under which number.
        let clearNumber: Int
    }

    /// Run the note's Smart Mode right after its transcription, when the card would.
    private func runSmartModeInBackground(noteID: UUID, source: SmartModeSource) async {
        let mode = VoiceNoteSettings.load().mode.smartMode
        guard VoiceNoteSmartModeAttempt.runsInBackground(
            mode: mode,
            transcriptLength: source.transcript.count,
            unavailableReason: VoiceNoteAvailability.summaryUnavailableReason(engineState: PolishAvailability.state),
            isEntitled: VoiceNoteAvailability.isEntitled,
            hasStoredResult: storedSummary(for: noteID) != nil
        ) else { return }
        _ = await runSmartMode(noteID: noteID, source: source, trigger: .background)
    }

    /// Run the voice note mode on a transcript and store a result, from the queue or
    /// from the card (#627). One code path, so the card and the background build the
    /// same request and store the same way: History when the note is there, the queue
    /// when History is off.
    ///
    /// Returns nil when no mode is chosen.
    func runSmartMode(noteID: UUID, source: SmartModeSource,
                      trigger: VoiceNoteSmartModeTrigger) async -> PolishCoordinator.VoiceNoteModeRun? {
        guard let mode = VoiceNoteSettings.load().mode.smartMode else { return nil }
        let policy = TranscriptionLanguagePolicy(
            mode: source.language == TranscriptionRecord.autoDetectedCode
                ? .autoDetect
                : SupportedLanguage(rawValue: source.language).map(TranscriptionLanguageMode.explicit) ?? .autoDetect,
            keyboardLanguage: SupportedLanguage.active,
            engine: source.engine ?? .parakeet,
            modelIdentifier: ActiveSpeechEngine.current()?.identifier ?? ""
        )
        // Its own slot (#648): a dictation started while this runs must not cancel it.
        // Keyed by note: a caller arriving while this note's mode is still running (the
        // card opened mid-run, the stack dismissed and the note reopened from History)
        // attaches to that run instead of starting a second one that would supersede it.
        let run = await AppendOnlyPolishEventSink.$clearNumber.withValue(source.clearNumber) {
            await PolishCoordinator.shared.polishVoiceNote(
                PolishCoordinator.VoiceNoteModeRequest(
                    noteID: noteID, raw: source.transcript, languagePolicy: policy, smartMode: mode,
                    recordingDuration: TimeInterval(source.durationSeconds ?? 0)
                ),
                trigger: trigger
            )
        }
        // A degraded outcome hands back the transcript itself: never stored as a result. Nor is
        // one from before a clear, when that clear could not delete the note (#1448).
        if run.attempt.action == .success, !ClearHistory.isFromBeforeAClear(source.clearNumber),
           let summary = run.outcome.text?.trimmingCharacters(in: .whitespacesAndNewlines), !summary.isEmpty {
            storeSummary(summary, modeIdentifier: mode.id, for: noteID)
        }
        return run
    }

    /// The stored mode result for a note, from whichever store holds it.
    private func storedSummary(for noteID: UUID) -> String? {
        if let record = TranscriptionHistoryStore.shared.record(id: noteID) { return record.summary }
        return store.queue.note(id: noteID)?.summary
    }

    /// Store a mode result where the note lives. A note deleted meanwhile is in neither
    /// store, and both writes are then no-ops.
    private func storeSummary(_ summary: String, modeIdentifier: String, for noteID: UUID) {
        let history = TranscriptionHistoryStore.shared
        if history.record(id: noteID) != nil {
            history.updateSummary(id: noteID, to: summary, modeIdentifier: modeIdentifier)
        } else {
            store.mutate {
                $0.update(noteID) {
                    $0.summary = summary
                    $0.summaryModeIdentifier = modeIdentifier
                }
            }
        }
    }

    // MARK: - Deleting from History (#1278)

    /// Delete a History record, with the voice note behind it if there is one. Returns
    /// what went wrong, for the screen to say, or nil.
    func deleteFromHistory(_ id: UUID) -> HistoryDeletionFailure? {
        deleting(reason: "deletedInHistory") { try VoiceNoteLedger.shared.deleteFromHistory(id) } ? nil : .nothingDeleted
    }

    /// Settings' "Clear history": every record and every voice note wherever it is (#1448),
    /// the polish journal, the recordings of failed dictations with the texts recovered from
    /// them (#933), and the dictated text shared with the keyboard (#1441). A dictation on its
    /// way to the keyboard is typed, then deleted. A retry under way ends: its text is that of a
    /// deleted recording.
    func clearHistory() -> HistoryDeletionFailure? {
        // Before the number moves: closed after it, the retry would count as a new dictation.
        if DictationCoordinator.shared.isRetryUnderWay { DictationCoordinator.shared.cancelDictation() }
        let running = store.queue.inProgress?.id
        let outcome: ClearHistory.Outcome
        do {
            outcome = try ClearHistory.run(ledger: .shared)
        } catch {
            log("deleteFailed", "reason=historyCleared error=\(error)")
            return .nothingDeleted
        }
        logWithdrawn(outcome.withdrawnFromKeyboard, reason: "historyCleared")
        // The keyboard rereads its folder on this signal, so the ☰ loses its halo and an open
        // reader closes. Always: a reader can still show a note whose copy had already expired.
        // The clear number has moved by now, and that is what the reader compares.
        DarwinNotificationCenter.post(DarwinNotificationName.voiceNoteResultReady)
        // The one being transcribed leaves when its run ends (`dropDeleted`).
        VoiceNoteIslandDriver.shared.cleared(keeping: running)
        DictationCoordinator.shared.sweepTextFromBeforeAClear()
        DictationCoordinator.shared.forgetLastResult()
        var left = outcome.left.map(\.rawValue)
        if !FailedRecordingStore.shared.deleteAll() { left.append("recordings") }
        guard left.isEmpty else {
            log("deleteFailed", "reason=historyCleared left=\(left.joined(separator: ","))")
            return .someLeft
        }
        return nil
    }

    private func deleting(reason: String, _ delete: () throws -> [UUID]) -> Bool {
        let waiting = store.queue.notes.filter { $0.state == .waiting }.map(\.id)
        // Also when the deletion failed after the queue let go of the note: a retry no longer
        // finds it there, and its segment would stay until the app restarts. A note being
        // transcribed leaves the island when its run ends (`dropDeleted`).
        defer { waiting.filter { store.queue.note(id: $0) == nil }.forEach(removeFromIsland) }
        do {
            logWithdrawn(try delete(), reason: reason)
            return true
        } catch {
            log("deleteFailed", "reason=\(reason) error=\(error)")
            return false
        }
    }

    /// The user deleted this note while it was being transcribed again: nothing is kept,
    /// and the island forgets it rather than announcing a result.
    private func dropDeleted(_ note: VoiceNote) {
        log("dropped", "id=\(note.id.uuidString.prefix(8)) reason=deleted")
        removeFromIsland(note.id)
    }

    /// The ring only lets go of a finished note, so the note is finished, then read.
    private func removeFromIsland(_ id: UUID) {
        VoiceNoteIslandDriver.shared.finished(id, succeeded: false)
        VoiceNoteIslandDriver.shared.read(id)
    }

    // MARK: - The keyboard (#637)

    /// Tell a keyboard on screen that a finished transcript is there for it.
    ///
    /// `VoiceNoteLedger` wrote the file just before, so a keyboard that hears the post
    /// always finds it. The post is best-effort — a suspended keyboard misses
    /// it and rereads the directory on its next appearance instead.
    ///
    /// Whatever the Pro status (#637 decision 9): `VoiceNoteAvailability` locks
    /// nothing already produced away.
    private func announceToKeyboard(_ note: VoiceNote, characters: Int, error: Error?) {
        if let error {
            // The note is still in History or the queue, and readable in the app.
            keyboardLog("publishFailed", "id=\(note.id.uuidString.prefix(8)) error=\(error.localizedDescription)")
            return
        }
        DarwinNotificationCenter.post(DarwinNotificationName.voiceNoteResultReady)
        keyboardLog("published", "id=\(note.id.uuidString.prefix(8)) chars=\(characters)")
    }

    /// Take notes evicted by History's or the queue's cap out of the keyboard (#639,
    /// decision C): a note neither store holds any more must not live on there. Reading
    /// or dismissing it here does not. A delete in DictusApp goes through
    /// `deleteFromHistory` and `clearHistory`.
    private func withdrawKeyboardDeliveries(_ ids: [UUID], reason: String) {
        logWithdrawn(VoiceNoteKeyboardDeliveryStore.appGroup?.withdrawPublished(ids) ?? [], reason: reason)
    }

    private func logWithdrawn(_ withdrawn: [UUID], reason: String) {
        guard !withdrawn.isEmpty else { return }
        keyboardLog("withdrawn", "ids=\(withdrawn.map { String($0.uuidString.prefix(8)) }.joined(separator: ",")) reason=\(reason)")
    }

    /// Turn the keyboard's receipts into "read" (`VoiceNoteKeyboardReceipts`, plus the
    /// island's segment), and prune what outlived its window.
    ///
    /// Called from every way in (#639): launch, every activation and every background,
    /// every `dictus://` URL before it is handled, the keyboard's Darwin recording
    /// start, and the keyboard's own receipt signal while this process is alive. The
    /// device test of 5f27a393 is why: two notes read in the keyboard stayed unread in
    /// the island because the app, alive in the background since a mic-tap dictation,
    /// went through none of the three transitions that used to be the only callers.
    ///
    /// What this no longer does (#639): withdraw the delivery with the receipt, or
    /// withdraw a note because it was read here, or because it is in neither store.
    /// The keyboard keeps a note 15 minutes after its last use so a long one can be
    /// quoted in several passes, and a History-off note leaves the queue the moment it
    /// is read — "in neither store" is that note too, so it cannot be the test. A
    /// delete in DictusApp, and an eviction by either cap (decision C), withdraw at
    /// the moment they happen instead (`VoiceNoteLedger`, `withdrawKeyboardDeliveries`).
    func reconcileKeyboardDeliveries(reason: String) {
        guard let deliveries = VoiceNoteKeyboardDeliveryStore.appGroup else { return }
        let history = TranscriptionHistoryStore.shared

        let applied = VoiceNoteKeyboardReceipts.apply(from: deliveries, history: history, queue: store)
        var acknowledged: [String] = []
        for receipt in applied {
            VoiceNoteIslandDriver.shared.read(receipt.id)
            acknowledged.append("\(receipt.id.uuidString.prefix(8)):\(receipt.action.rawValue)")
        }

        // Deleted from the keyboard's reader (#639): the keyboard already hides them;
        // the files are this process's to remove. The note itself stays in History
        // or the queue, by their own rules.
        let deletedInKeyboard = Array(deliveries.deletedIDs())
        deletedInKeyboard.forEach(deliveries.withdraw)

        let expired = deliveries.pruneExpired()
        guard !acknowledged.isEmpty || !deletedInKeyboard.isEmpty || !expired.isEmpty else { return }
        keyboardLog("reconciled", "reason=\(reason) acknowledged=\(acknowledged.joined(separator: ",")) deletedInKeyboard=\(deletedInKeyboard.count) expired=\(expired.count) remaining=\(deliveries.allDeliveries().count)")
    }

    /// Ids, counts and actions only. Never the transcript (#637).
    private func keyboardLog(_ action: String, _ details: String) {
        PersistentLog.log(.diagnosticProbe(component: "VoiceNote", instanceID: "keyboard", action: action, details: details))
    }

    private func fail(_ note: VoiceNote, _ failure: VoiceNoteFailure, detail: String) {
        guard store.queue.note(id: note.id) != nil else { return dropDeleted(note) }
        var evicted: [UUID] = []
        store.mutate { evicted = $0.fail(note.id, failure) }
        withdrawKeyboardDeliveries(evicted, reason: "evictedFromQueue")
        log("failed", "id=\(note.id.uuidString.prefix(8)) failure=\(failure.rawValue) detail=\(detail)")
        VoiceNoteIslandDriver.shared.finished(note.id, succeeded: false)
    }

    /// The queue never starts a chunk under a dictation. The gate would already serve
    /// the dictation first; this keeps the voice note from even competing for the
    /// Neural Engine while the user is speaking.
    private func waitForDictationToEnd() async {
        while DictationSessionLivenessPolicy.isActive(DictationCoordinator.shared.status) {
            try? await Task.sleep(nanoseconds: 500_000_000)
        }
    }

    static func failure(for error: VoiceNoteDecodeError) -> VoiceNoteFailure {
        switch error {
        case .unrecognisedFormat, .unsupportedCodec: return .unsupportedFormat
        case .unreadable: return .unreadable
        case .tooLong: return .tooLong
        case .empty: return .noSpeech
        }
    }

    // MARK: - Background time

    /// Belt and braces under the warm engine: a background task covers the seconds
    /// iOS grants after the engine is released or the activity is stopped, so a note
    /// a few seconds from done is not lost to a suspension. If it expires, the note
    /// stays `.transcribing` on disk and is recovered on the next run.
    ///
    /// A Smart Mode running when it expires is cancelled (#627): the note keeps its
    /// transcript, stores no result, and the card runs the mode on open.
    private func beginBackgroundTask() {
        guard backgroundTask == .invalid else { return }
        // The handler runs synchronously on the main thread and must end the task before
        // it returns, or iOS kills the process; hence no hop (same pattern as #470).
        backgroundTask = UIApplication.shared.beginBackgroundTask(withName: "dictus.voiceNote") { [weak self] in
            MainActor.assumeIsolated {
                self?.log("backgroundTimeExpired", "remaining=\(self?.store.queue.waitingCount ?? 0)")
                PolishCoordinator.shared.cancelBackgroundVoiceNoteRun()
                self?.endBackgroundTask()
            }
        }
    }

    private func endBackgroundTask() {
        guard backgroundTask != .invalid else { return }
        UIApplication.shared.endBackgroundTask(backgroundTask)
        backgroundTask = .invalid
    }

    private func log(_ action: String, _ details: String) {
        PersistentLog.log(.diagnosticProbe(component: "VoiceNote", instanceID: "queue", action: action, details: details))
    }
}
