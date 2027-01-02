// DictusApp/DictationHandoff.swift
// The tail of a dictation: what happens between a finished transcription and a
// finished dictation, split by which process runs it (issue #361).
import Foundation
import UIKit
import DictusCore

/// The tail of a dictation, split by which process runs it.
///
/// WHY this is a file of its own rather than part of `DictationCoordinator`: the
/// coordinator is already the largest type in the app and adding this to it put the
/// file past SwiftLint's length limit, which is the linter making the point the
/// header of `ColdStartResolution.swift` makes in prose. Same device, same reason.
///
/// WHY six members of the coordinator are not `private`: Swift scopes `private` to
/// the file, so `defaults`, `mayReport`, `updateStatus` and the three
/// `polishHandoff*` properties have to be visible from here. Each carries a note at
/// its declaration. `updateStatus` is the one worth watching — it is the single
/// funnel every status write goes through, and it stays that.
@MainActor
extension DictationCoordinator {

    /// A dictation started inside DictusApp: polish here, exactly as every dictation
    /// did before #361, and show the result in the app.
    func finishInApp(transcript: DictationTranscript,
                     languagePolicy: TranscriptionLanguagePolicy,
                     smartMode: SmartMode?,
                     audioDuration: TimeInterval,
                     session: Int) async {
        // Polish layer (#141) — passes raw through when toggle off, when language
        // detection skips, when the engine throws/cancels, or when the guardrail rejects.
        //
        // The status moves to `.processing` from inside the call rather than
        // before it (#267): every one of those pass-through paths returns in
        // about a millisecond, and announcing a stage for them would flash a
        // label and a new animation for a single frame. `onEngineWillRun`
        // fires only once an engine worth waiting for is about to run.
        let outcome = await PolishCoordinator.shared.polish(
            raw: transcript.text,
            languagePolicy: languagePolicy,
            smartMode: smartMode,
            recordingDuration: audioDuration,
            // Recorded, never polished on (#80): see `DictationTranscript`.
            engineRaw: transcript.engineRaw,
            // Gated like every other write this task makes: the callback
            // fires from inside `polish`, which a cancel does not interrupt,
            // so an abandoned dictation would otherwise reopen the keyboard
            // overlay on "Traitement..." and drive the Live Activity into a
            // stage it had already left (#267).
            onEngineWillRun: { [weak self] in
                guard let self, self.mayReport(session, "processing stage") else { return }
                self.updateStatus(.processing)
                LiveActivityManager.shared.transitionToProcessing()
            }
        )
        finishInApp(outcome: outcome, transcript: transcript, languagePolicy: languagePolicy,
                    audioDuration: audioDuration, session: session)
    }

    /// What an in-app dictation does with its polish outcome.
    ///
    /// WHY split from the polish call above: a test has to hand this an outcome the
    /// polish layer would only produce on a device with Apple Intelligence — a Smart
    /// Mode that failed — to check what the failure leaves in the App Group (#391).
    func finishInApp(outcome: PolishOutcome,
                     transcript: DictationTranscript,
                     languagePolicy: TranscriptionLanguagePolicy,
                     audioDuration: TimeInterval,
                     session: Int) {
        // An armed Smart Mode that produced nothing insertable ends the dictation as
        // a failure rather than as a quieter version of itself (#79). Inserting the
        // untransformed text would be the worst outcome available — the user asked
        // for bullets, or for English, and would get neither without being told.
        // A mode can also come back with the untransformed floor *and* a failure — a
        // context overflow or a guardrail rejection on a mode that declared the floor
        // better than nothing, see `SmartModeFloorBehaviour`. The text below is then
        // the raw rather than the transformation, and `outcome.isDegraded` is what
        // says so.
        //
        // **This path does not tell the user yet, and the keyboard's does.** Not an
        // oversight and not equivalent to inserting it silently: the refusal is logged
        // by `PolishService.finalOutcome`, and the overwhelming majority of dictations
        // go through the keyboard. What is missing is a *non-fatal* notice surface in
        // the app — `handleError` is the only thing here that shows a sentence and it
        // ends the dictation as a failure, which a dictation that produced text is
        // not. Inventing one belongs with the block that owns this target's UI (#79
        // block C), not with the keyboard block that created the state.
        //
        // A retry has that sentence and needs it (#933): its audio goes once it has given a
        // result, and the text as dictated is not the one it was asked for. Two answers of
        // a mode are the exception and share one outcome: the dictation is too short for it,
        // or its list has too few items. Neither is a failure, and a dictation with a single
        // thing to list would be turned down at every retry.
        let isRetry = dictationRun?.isRetry == true
        let declinedByMode = outcome.smartModeFailure?.outcome
            == PolishMetrics.Outcome.smartModeSkippedShortInput.rawValue
        let retryLostItsMode = isRetry && outcome.isDegraded && !declinedByMode
        guard let text = outcome.text, !retryLostItsMode else {
            guard mayReport(session, "smart mode failure") else { return }
            // The same hygiene as the success path below, which this return used to
            // step over (#391): a previous hand-off's mode or policy could still be
            // lying here, and this failure is exactly the case that cleanup exists for.
            // `handleError` synchronizes the defaults.
            clearHandOffKeys()
            // Nothing was inserted: without its audio, what the user said would be gone (#933).
            if let run = dictationRun { keepRecording(of: run) }
            let name = outcome.smartModeFailure.map {
                SmartMode.localizedDisplayName(identifier: $0.modeIdentifier, fallback: $0.modeDisplayName)
            } ?? String(
                localized: "Smart Mode",
                comment: "Fallback name in a Smart Mode failure message, for the unreachable case where the outcome carries no mode record."
            )
            // Localised, which was NOT what the neighbours did when this was written:
            // of the twelve other `handleError` call sites, one localised, two
            // forwarded `error.localizedDescription`, and the rest were hardcoded
            // literals, two of them French. #313 turned that round — every call site
            // now resolves through the catalog and none forwards raw error text — so
            // this is the convention rather than the exception to it.
            //
            // It stays a fault and not a notice: a Smart Mode that produced nothing is
            // the app failing to do what the user armed, not a dictation with no words
            // in it.
            //
            // The mode name interpolated in front is the catalogue's own label, so it
            // reads as the thing the user armed. It goes through
            // `SmartMode.localizedDisplayName` since the 2026-08-27 rename, because
            // one mode's label is now a word rather than a symbol.
            //
            // The rough edge this comment used to flag for block B is fixed: the name
            // is a colon-label, not the sentence's subject, because translate modes
            // are called "→ EN" and "→ EN could not transform this text" does not
            // read. The keyboard's `announce` uses the same shape, deliberately.
            //
            // Two refusals get their own sentence here as they do there. #490: a
            // language Apple Foundation Models does not read, where "Try again" would
            // be an instruction to repeat a failure. #622, below: a Translate target
            // the framework could not produce and no model can write. Keyed on the outcome and not on the
            // `unsupportedLanguageOrLocale` slug, which #518 measured arriving from
            // plain French — a language Apple does read.
            if let failure = outcome.smartModeFailure,
               failure.outcome == PolishMetrics.Outcome.unsupportedInputLanguage.rawValue,
               let code = failure.detectedLanguage {
                let language = PolishLanguageName.display(for: code)
                handleError(String(
                    localized: "\(name): Apple Intelligence does not support the dictated language (\(language)).",
                    comment: "Shown when an armed Smart Mode could not run because the language the user dictated is outside the set Apple Intelligence reads. First placeholder is the mode's name, second is the dictated language."
                ))
                return
            }
            // A Translate target Apple Intelligence cannot write, which the Translation
            // framework could not produce either (#622). It names the cause, as the
            // keyboard does, because "Try again" alone would read as a broken mode.
            if let failure = outcome.smartModeFailure, failure.isTranslationUnavailable {
                handleError(String(
                    localized: "\(name): translation unavailable right now, nothing was inserted.",
                    comment: "Shown when a Translate Smart Mode into a language Apple Intelligence cannot write could not be translated by the Translation framework, so nothing was inserted. The placeholder is the mode's name, e.g. \"→ RU\"."
                ))
                return
            }
            handleError(String(
                localized: "\(name): could not be applied. Try again.",
                comment: "Shown when an armed Smart Mode fails and nothing is inserted. The placeholder is the mode's name."
            ))
            return
        }

        let finalText = DictationTail.apply(text, policy: languagePolicy)

        // Same gate the keyboard path applies before its own write, and for the same
        // reason: everything below is irreversible from the user's point of view.
        guard mayReport(session, "transcription result") else { return }

        lastResult = finalText
        // Saved to the history (#70) at the moment the text becomes the user's, and
        // on this side of the `mayReport` gate: a dictation they cancelled must not
        // turn up in a list of what they dictated. In-app dictations are finished
        // here, so unlike the keyboard path below this is the one and only write.
        //
        // The history is a Pro feature, and the entitlement is checked inside
        // `append` rather than here — see `TranscriptionHistoryStore`. Without it
        // this call stores nothing and returns nil; there is no path on which a
        // non-subscriber's dictation reaches the file.
        let saved = TranscriptionHistoryStore.shared.append(TranscriptionRecord(
            id: historyIDOfRun(), text: finalText, policy: languagePolicy, duration: audioDuration
        ))
        if let saved {
            // The language actually spoken, for the stats (#728): measured on the
            // engine's text, before any Smart Mode rewrote or translated it.
            TranscriptionHistoryStore.shared.recordMeasuredLanguage(id: saved.id, rawText: transcript.text)
        }
        keepTextOfRetry(finalText, savedAs: saved?.id)
        status = .ready
        // A retry's text stays in the app (#933): a keyboard on screen types whatever it finds
        // here, and the field open now is not the one these words were said for.
        if isRetry {
            defaults.removeObject(forKey: SharedKeys.lastTranscription)
        } else {
            UnclaimedHandoff.stamp(in: defaults)
            defaults.set(finalText, forKey: SharedKeys.lastTranscription)
            defaults.set(Date().timeIntervalSince1970, forKey: SharedKeys.lastTranscriptionTimestamp)
        }
        defaults.set(DictationStatus.ready.rawValue, forKey: SharedKeys.dictationStatus)
        // Not a hand-off, and the absence of the policy blob is what says so.
        clearHandOffKeys()
        defaults.synchronize()

        DarwinNotificationCenter.post(DarwinNotificationName.statusChanged)
        if !isRetry { DarwinNotificationCenter.post(DarwinNotificationName.transcriptionReady) }
        LiveActivityManager.shared.endWithResult(preview: finalText)
        // An in-app dictation is over once its text is written (#380).
        releaseWarmStateIfImmediate(after: "inAppResult")

        if #available(iOS 14.0, *) {
            DictusLogger.app.info("Transcription complete: \(finalText, privacy: .private)")
        }
    }

    /// Clears every App Group key that describes a keyboard hand-off, for the two
    /// endings of an in-app dictation: the text written, or a Smart Mode failure.
    ///
    /// One function rather than the same list at both endings because the failure
    /// path once returned before reaching that list (#391), and a copied list drifts
    /// the moment a sixth key joins the hand-off. Does not synchronize: each caller
    /// writes more after it and synchronizes once.
    func clearHandOffKeys() {
        // The absence of the policy blob is what tells a keyboard "not a hand-off".
        // The success path still posts `transcriptionReady`, as it has since long
        // before #361 — a keyboard that happens to be on screen types the app's result. But
        // the text is already finished, and a keyboard that re-polished it would put
        // an app-origin event into the `<KBD>` half of the debug ring, which is the
        // one thing the writer marker exists to keep clean. Cleared rather than
        // merely not written, because the previous dictation's blob could still be
        // lying here if no keyboard ever claimed it.
        defaults.removeObject(forKey: SharedKeys.lastTranscriptionPolicy)
        // Same reason, and the same "cleared rather than not written": a previous
        // hand-off's engine text could still be lying here (#80).
        defaults.removeObject(forKey: SharedKeys.lastTranscriptionEngineRaw)
        defaults.removeObject(forKey: SharedKeys.lastTranscriptionDuration)
        // Same reasoning one key up: cleared rather than merely not written, because
        // a previous hand-off's mode could still be lying here if no keyboard ever
        // claimed it — and a keyboard that typed this app-origin text under it would
        // transform a dictation that has already been transformed (#79).
        defaults.removeObject(forKey: SharedKeys.lastTranscriptionSmartMode)
        // Same argument one key down (#423): a stale notice would have a keyboard
        // that happens to be on screen explain this finished, app-origin text with
        // the previous hand-off's skipped mode.
        defaults.removeObject(forKey: SharedKeys.lastTranscriptionSmartModeSkipped)
    }

    /// A dictation the keyboard asked for: write the RAW text down and stop.
    ///
    /// **The raw transcription is durable before any generation starts.** That is the
    /// principle the whole relocation hangs on: the keyboard polishes in a process iOS
    /// may stop running at any moment, and writing the raw first — exactly as this
    /// method has always written the final text — keeps the old worst case, a
    /// dictation degrading to raw insertion, as the new worst case.
    ///
    /// The policy snapshot travels with the text. Without it the keyboard would re-read
    /// the live settings, and a language change from its own toolbar during
    /// transcription would transcribe in one language and polish in another (#226).
    /// The duration travels for a smaller reason with no workaround: the keyboard never
    /// saw the audio, and the polish duration gate is decided on it.
    ///
    /// The Smart Mode arrives as the whole `SmartModeResolution` rather than as a mode
    /// (#423): a dictation either runs the armed mode or owes the user a sentence about
    /// why it did not, the two are mutually exclusive, and passing them separately
    /// would let a caller write one without the other.
    func handOffToKeyboard(transcript: DictationTranscript,
                           languagePolicy: TranscriptionLanguagePolicy,
                           smartMode: SmartModeResolution,
                           audioDuration: TimeInterval,
                           session: Int) {
        // The text the keyboard will type: the corrected one, not the engine's.
        // `transcript.engineRaw` travels beside it purely to be recorded (#80).
        let rawText = transcript.text
        // The last transcription the user sees in the app, until the keyboard reports
        // what it actually typed. Raw rather than nothing: if the keyboard never gets
        // back to us, the card should still show the dictation that happened.
        lastResult = rawText
        // The history entry is created from the raw, for the same reason the raw is
        // what gets written to the App Group: this is the last moment the dictation
        // is certainly still ours (#70, #361). The keyboard polishes in a process iOS
        // may stop at any moment, and a dictation that never comes back should be in
        // the history as the raw rather than missing from it. `polishHandoffFinished`
        // replaces the text in place when the keyboard reports what it typed.
        //
        // Nil for a non-subscriber, because `append` refuses without the Pro
        // entitlement (#70). `polishHandoffFinished` then has no record to update,
        // which is the correct outcome rather than a missing branch.
        polishHandoffHistoryID = TranscriptionHistoryStore.shared.append(TranscriptionRecord(
            text: rawText, policy: languagePolicy, duration: audioDuration
        ))?.id
        // The language actually spoken, for the stats (#728). Measured here, in the app,
        // on the raw: the keyboard never measures, so its memory budget pays nothing.
        if let historyID = polishHandoffHistoryID {
            TranscriptionHistoryStore.shared.recordMeasuredLanguage(id: historyID, rawText: rawText)
        }
        status = .ready
        UnclaimedHandoff.stamp(in: defaults)
        defaults.set(rawText, forKey: SharedKeys.lastTranscription)
        // Only when the vocabulary pass actually changed something (#80). Absent is
        // the normal case and reads as "identical to the text above", so nothing is
        // written for a user who has stored no terms.
        if let engineRaw = transcript.engineRaw {
            defaults.set(engineRaw, forKey: SharedKeys.lastTranscriptionEngineRaw)
        } else {
            defaults.removeObject(forKey: SharedKeys.lastTranscriptionEngineRaw)
        }
        if let policyData = try? JSONEncoder().encode(languagePolicy) {
            defaults.set(policyData, forKey: SharedKeys.lastTranscriptionPolicy)
        } else {
            // Unreachable — the policy encodes four strings. If it ever happened, the
            // keyboard reads the absent blob as "not a hand-off" and types the raw
            // text unpolished, which is the honest degradation: the alternative would
            // be polishing against re-read live settings, and transcribing in one
            // language while polishing in another is the bug the snapshot exists to
            // prevent.
            defaults.removeObject(forKey: SharedKeys.lastTranscriptionPolicy)
            // The hand-off is off; nothing may be left behind to describe the next one.
            defaults.removeObject(forKey: SharedKeys.lastTranscriptionEngineRaw)
            PersistentLog.log(.dictationFailed(error: "language policy did not encode for hand-off"))
        }
        defaults.set(audioDuration, forKey: SharedKeys.lastTranscriptionDuration)
        // The armed Smart Mode travels beside the policy, or the key is cleared so
        // the keyboard reads Normal (#79). Written from the same snapshot the
        // transcription used, never re-read on the far side — the keyboard toolbar
        // is where the mode is armed, so re-reading it there is the mid-dictation
        // change #226's snapshot exists to prevent, in its sharpest form.
        if let mode = smartMode.mode, let modeData = try? JSONEncoder().encode(mode) {
            defaults.set(modeData, forKey: SharedKeys.lastTranscriptionSmartMode)
        } else {
            // Either no mode was armed, or — unreachable — the record did not
            // encode. Both degrade to Normal, which is the free polish: the honest
            // fallback, and the one the keyboard already knows how to run.
            defaults.removeObject(forKey: SharedKeys.lastTranscriptionSmartMode)
            if smartMode.mode != nil {
                PersistentLog.log(.dictationFailed(error: "smart mode did not encode for hand-off"))
            }
        }
        // And the mirror image: a mode that stayed armed and did not run (#423). The
        // keyboard owns the toolbar, so the fact has to travel or the fallback stays
        // silent — text inserted, an ordinary success, and nothing the user can see
        // until they read the output and notice it was not translated.
        //
        // Cleared rather than merely not written, for the same reason the key above
        // is: a previous hand-off's notice lying here would explain this dictation
        // with the last one's reason.
        if let skipped = smartMode.skipped, let skipData = try? JSONEncoder().encode(skipped) {
            defaults.set(skipData, forKey: SharedKeys.lastTranscriptionSmartModeSkipped)
        } else {
            defaults.removeObject(forKey: SharedKeys.lastTranscriptionSmartModeSkipped)
        }
        let token = UUID().uuidString
        polishHandoffToken = token
        defaults.set(token, forKey: SharedKeys.handoffToken)
        defaults.set(Date().timeIntervalSince1970, forKey: SharedKeys.lastTranscriptionTimestamp)
        defaults.set(DictationStatus.ready.rawValue, forKey: SharedKeys.dictationStatus)
        // The previous dictation's answer, if the keyboard left one behind. Cleared
        // here so `polishDidFinish` cannot be answered with a stale string — and since
        // #495 the "was it typed" flag goes with it, which is why this is one call and
        // not two `removeObject`s: a flag outliving its text would claim an insertion
        // for whatever landed next.
        PolishedTextChannel.clear(in: defaults)
        defaults.synchronize()

        DarwinNotificationCenter.post(DarwinNotificationName.statusChanged)
        DarwinNotificationCenter.post(DarwinNotificationName.transcriptionReady)
        PersistentLog.log(.polishHandoff(step: "handedOff", outcome: "raw", chars: rawText.count))

        if #available(iOS 14.0, *) {
            DictusLogger.app.info("Transcription handed to keyboard: \(rawText, privacy: .private)")
        }

        beginPolishHandoff(session: session, preview: rawText)
    }

    // MARK: The Live Activity, waiting on the other process (decision 6)

    /// Start waiting for the keyboard to finish the dictation.
    ///
    /// The Live Activity is app-owned and the stage that paces it now happens over
    /// there, so `endWithResult` is deferred until `polishDidFinish` arrives rather
    /// than fired on the App Group write. That is what keeps the Dynamic Island
    /// describing the dictation instead of the hand-off.
    func beginPolishHandoff(session: Int, preview: String) {
        polishHandoffSession = session
        polishHandoffPreview = preview
        polishHandoffClearNumber = ClearHistory.currentNumber(in: defaults)
        polishHandoffDisplayConcluded = false
        armHandoffWatchdog(session: session, after: PolishTimeBudget.handoffCeiling(forCharacters: preview.count))
    }

    private func armHandoffWatchdog(session: Int, after seconds: TimeInterval) {
        polishHandoffWatchdog?.invalidate()
        polishHandoffWatchdog = Timer.scheduledTimer(withTimeInterval: seconds, repeats: false) { [weak self] _ in
            // The session is captured, not read at execution time. `invalidate()` does
            // not unschedule a block already enqueued on the main queue, so a timer
            // cancelled a hair too late would otherwise time out whichever hand-off is
            // current when it runs — which, after round 7, withdraws that dictation.
            // Same device as the stage watchdog in `DictationCoordinator`, which
            // captures the status it was armed for.
            DispatchQueue.main.async { self?.polishHandoffTimedOut(armedFor: session) }
        }
    }

    /// Stop waiting. Idempotent.
    ///
    /// `abandonedAs` names what cut the wait short, and is nil on the two paths that
    /// conclude it properly — the keyboard reporting in, and the watchdog — because
    /// each of those writes its own line. A wait that ends without one of those lines
    /// is the case worth being able to find.
    func endPolishHandoff(abandonedAs reason: String?) {
        guard polishHandoffSession != nil else { return }
        // A pill the keyboard's early signal parked gets no ending from an abandoned
        // hand-off (#532). Its deferred voice note alert fires now, unless a newer
        // dictation takes the pill: that one's return to standby fires it.
        if let reason, polishHandoffDisplayConcluded {
            handoffIsland.endParking(firePendingAlert: reason != "new-dictation")
        }
        polishHandoffWatchdog?.invalidate()
        polishHandoffWatchdog = nil
        polishHandoffSession = nil
        polishHandoffPreview = nil
        polishHandoffToken = nil
        polishHandoffHistoryID = nil
        polishHandoffClearNumber = nil
        polishHandoffDisplayConcluded = false
        if let reason {
            PersistentLog.log(.polishHandoff(step: "abandoned", outcome: reason, chars: 0))
        }
        // The last piece of a keyboard dictation: the keyboard no longer needs this
        // process alive to answer it (#380).
        releaseWarmStateIfImmediate(after: "handoff")
    }

    /// The keyboard says the dictation is over — polished or not, typed or refused.
    ///
    /// **Called at most once per dictation, and safe to call more than once.** The
    /// keyboard sends `polishDidFinish` when the tail completes. When it leaves for a
    /// document the result can no longer reach, it says so earlier with its own signal,
    /// `polishDisplayConcluded` (#532), handled by `keyboardConcludedDisplay`: the
    /// Live Activity was announcing "processing" for up to seven seconds after the
    /// keyboard had gone back to a normal keyboard (measured on `c5c226c`). After that
    /// signal this post still arrives, counts for the card, the history and the log,
    /// and shows the real ending on the pill that signal parked. The guard below makes a
    /// second post a no-op.
    func polishHandoffFinished() {
        // First, so that it runs whichever hand-off the post is about: the keyboard has just
        // written the text of one that may be from before "Clear history" (#1441).
        defer { sweepTextFromBeforeAClear() }
        guard let session = polishHandoffSession,
              mayReport(session, "polish handoff completion") else { return }
        // Which hand-off is this post about? The keyboard may legitimately post twice
        // for one dictation, and a post from a dictation that is over must not end the
        // one that replaced it — since round 7 that would also withdraw it.
        let posted = defaults.string(forKey: SharedKeys.lastPolishedHandoffToken)
        guard posted == polishHandoffToken else {
            PersistentLog.log(.polishHandoff(step: "finished", outcome: "stale-token", chars: 0))
            return
        }
        // What the keyboard produced, and whether the document received it — two facts
        // since #495, where they used to be one. A refused insertion produces text too,
        // and reading only "was something typed" is what deleted it.
        let ending = PolishedTextChannel.read(from: defaults)
        // Captured before `endPolishHandoff` clears it. On the early path there is no
        // produced text and there never will be, so the raw this dictation handed over
        // is the only honest preview.
        let raw = polishHandoffPreview
        // Captured for the same reason `raw` is: `endPolishHandoff` clears it.
        let historyID = polishHandoffHistoryID
        let displayConcluded = polishHandoffDisplayConcluded
        let cleared = polishHandoffIsFromBeforeAClear
        endPolishHandoff(abandonedAs: nil)
        // Nil when the generation produced nothing — a mode that failed, a watchdog
        // that cancelled one — or when the keyboard has not tried yet. The dictation
        // still ended for display purposes, so the Island still comes home, on the raw,
        // because there is nothing else to preview.
        //
        // Not after "Clear history" (#1441): the user deleted this text, the history record
        // is gone, and nothing shows it again.
        if !cleared, let produced = ending.text {
            // Whether or not it was typed (#495). On a refusal the document received
            // nothing, which makes this card the dictation's only copy — showing the
            // raw there told the user their armed Smart Mode had failed, when it had
            // succeeded and the result had been thrown away.
            lastResult = produced
            // The history record catches up with the same text (#70).
            //
            // **This reverses what stood here.** The old rule left the raw on a
            // refusal, on the argument that the raw was the honest record of a
            // dictation the document never received. That was written when the raw was
            // the only text the dictation had. It is not: the polish ran and succeeded,
            // and the history is the same kind of recovery surface as the card — the
            // place a user goes for text their document never got. Recording the
            // version they did not ask for there is the same defect one surface over.
            if let historyID {
                TranscriptionHistoryStore.shared.updateText(id: historyID, to: produced)
            }
        }
        PersistentLog.log(.polishHandoff(
            step: "finished",
            // Three-valued since #495. `inserted` still means the document received it
            // and nothing else does — that field is the instrument that diagnosed #467.
            outcome: ending.logOutcome,
            chars: ending.text?.count ?? 0
        ))
        // The ending reaches the Island too (#532). A refusal used to get the same
        // one-second "Done" as an insertion, on an Island the user is by definition not
        // watching: they dismissed the keyboard or left the field. It now says the text
        // was not inserted and is kept here, for long enough to be seen. The same ending
        // whether or not the keyboard concluded the display early: that signal only
        // parked the pill, because the document could still come back and receive the
        // text, and an inserted dictation keeps its one-second "Done".
        handoffIsland.endWithResult(
            preview: cleared ? nil : ending.text ?? raw ?? lastResult,
            ending: LiveActivityReadyEnding(handoff: ending, historyCleared: cleared),
            afterParking: displayConcluded
        )
        // And this process has nothing left to show (#467). The `.ready` written at
        // hand-off was true about the app and never taken back, so `MainTabView` —
        // which mounts `RecordingView` for every status but `.idle` — left the
        // recording overlay standing over the home screen. Every later visit to
        // DictusApp landed on it, and its result card is a one-shot `@State` copy
        // taken at `.ready`, which is the instant `lastResult` deliberately still
        // holds the raw. The user's document had the polished text; the screen the
        // app opened on had the raw.
        //
        // Returning here rather than leaving it to the watchdog, which is the only
        // thing that ever cleared it: on the clean path the watchdog is cancelled two
        // lines up, so the `.ready` used to survive until the *next* dictation reset
        // it. Same write, same rule, on the ending that actually happens.
        //
        // There is nothing to present instead: the text is in the user's document and
        // `HomeView`'s card, which re-reads `lastResult` in `body`, is the copy
        // surface. A refusal takes this path too, and since #495 the card is the whole
        // point there — the document received nothing, so that card is the only place
        // the dictation still exists.
        if PolishHandoffConclusion.returnsToIdle(from: status) {
            updateStatus(.idle, keepsSharedStatus: newerRequestOutlivesHandoff())
        }
    }

    /// The keyboard left for a document this dictation can no longer reach, while the
    /// generation still runs (`polishDisplayConcluded`, #532).
    ///
    /// **The display ends; the hand-off does not.** Until #532 the keyboard sent
    /// `polishDidFinish` here, which this process read as a dictation that produced
    /// nothing: it forgot the hand-off and flashed "Done". The generation then returned,
    /// the insertion gate refused it, and its `.refused` post met a session nobody was
    /// waiting on — the Island had lied, and the card kept the raw.
    ///
    /// Now the Island stops announcing "processing" and parks on its neutral standby:
    /// no "Done", no notice. Neither is known yet. The document can come back before the
    /// insertion gate runs, and then the text is typed after all (#532 second review).
    /// The session, token and watchdog stay, so the final post still reaches
    /// `polishHandoffFinished`. That post puts the polished text on the card and in the
    /// history, logs the real outcome, and shows the real ending from the parked pill:
    /// the one-second "Done" when typed, the kept-in-Dictus alert when refused. A newer
    /// dictation ends this hand-off as before (`endPolishHandoff`) and takes the pill off
    /// standby, so the final post can never drive an Island another dictation owns.
    func keyboardConcludedDisplay() {
        guard let session = polishHandoffSession, !polishHandoffDisplayConcluded,
              mayReport(session, "polish handoff display") else { return }
        guard defaults.string(forKey: SharedKeys.lastPolishedHandoffToken) == polishHandoffToken else {
            PersistentLog.log(.polishHandoff(step: "displayConcluded", outcome: "stale-token", chars: 0))
            return
        }
        polishHandoffDisplayConcluded = true
        handoffIsland.parkAwaitingOutcome()
        // Same write, same rule as the final post (#467): the keyboard has gone back to
        // a normal keyboard, and this process has nothing in flight to show.
        if PolishHandoffConclusion.returnsToIdle(from: status) {
            updateStatus(.idle, keepsSharedStatus: newerRequestOutlivesHandoff())
        }
    }

    /// The keyboard's side of the hand-off, reporting back (#361 decision 6).
    ///
    /// The keyboard runs the polish engine now, and sets its own `.processing` stage
    /// locally: it draws the overlay. What it cannot reach from its process is the Live
    /// Activity, so these notifications carry that and nothing else. Registered once,
    /// from `DictationCoordinator`'s Darwin observer setup; kept here, next to the
    /// handlers, so the class body stays under SwiftLint's `type_body_length`.
    func observeKeyboardPolishHandoff() {
        DarwinNotificationCenter.addObserver(for: DarwinNotificationName.polishWillRun) { [weak self] in
            DispatchQueue.main.async {
                guard let self, let session = self.polishHandoffSession,
                      !self.polishHandoffDisplayConcluded,
                      self.mayReport(session, "keyboard processing stage") else { return }
                LiveActivityManager.shared.transitionToProcessing()
            }
        }

        DarwinNotificationCenter.addObserver(for: DarwinNotificationName.polishDidFinish) { [weak self] in
            DispatchQueue.main.async {
                self?.polishHandoffFinished()
            }
        }

        DarwinNotificationCenter.addObserver(for: DarwinNotificationName.polishDisplayConcluded) { [weak self] in
            DispatchQueue.main.async {
                self?.keyboardConcludedDisplay()
            }
        }
    }

    /// The keyboard never got back to us.
    ///
    /// Decision 14 put this at a flat 10 s and said to recalibrate it once real
    /// extension-side timings existed. They do, they are longer, and the number now
    /// comes from `PolishTimeBudget` — see there for the measurements and why a fixed
    /// timeout is the wrong shape when the input length is known before the call.
    ///
    /// **Firing early is not benign, which is what decision 14 got wrong.** Its
    /// reasoning was that a false positive costs an Island returning to standby a
    /// second early, because the keyboard types its text regardless. Both halves of
    /// that are false: this also clears `dictationStatus`, which takes the keyboard's
    /// overlay down, and since this round it withdraws the dictation's right to be
    /// typed at all. On device (`fe8223c`) a 1,015-character dictation was lost
    /// exactly this way — the watchdog fired at 10 s, the overlay came down, the user
    /// left the field, and the generation returned eleven seconds later.
    ///
    /// After "Clear history" the claim may still be good when this fires, since the keyboard
    /// can take a text seconds late. The clear left it to the keyboard, and withdrawn here it
    /// would be nowhere: the wait goes on until the claim is over (#1441).
    func polishHandoffTimedOut(armedFor session: Int) {
        guard polishHandoffSession == session,
              mayReport(session, "polish handoff watchdog") else { return }
        let cleared = polishHandoffIsFromBeforeAClear
        if cleared, let left = PendingDictationChannel.current(in: defaults)?.timeLeftAfterAClear() {
            armHandoffWatchdog(session: session, after: left)
            return
        }
        let preview = polishHandoffPreview
        let displayConcluded = polishHandoffDisplayConcluded
        // A pill the keyboard's early signal parked (#532) is already home, and a timeout
        // has no outcome to report on it. It only releases the voice note alert the
        // parking deferred, before `endPolishHandoff` releases the engine: with
        // Immediately, that release then waits for the alert's window.
        if displayConcluded {
            handoffIsland.endParking(firePendingAlert: true)
        }
        endPolishHandoff(abandonedAs: nil)
        PersistentLog.log(.polishHandoff(
            step: "watchdog",
            outcome: "timeout",
            chars: preview?.count ?? 0
        ))
        if !displayConcluded {
            handoffIsland.endWithResult(
                preview: cleared ? nil : preview, ending: cleared ? .notKept : .result, afterParking: false)
        }
        // It cleans `dictationStatus` too, not only the Island (decision 14). A
        // `ready` nobody consumed is what the next keyboard appearance would restore
        // its state from, and this process has stopped believing anything is in
        // flight.
        //
        // Through the shared rule since #467, which gave the same write to the ending
        // that normally happens. The two conclusions of one hand-off have to leave the
        // same thing behind.
        //
        // No keyboard ever claimed the raw (#881): iOS killed it before the post
        // arrived. Left here, the next keyboard to appear, in any app, would type it.
        // With the paste pill on it goes to the pill instead, and stays on the card.
        // Before the idle post: the keyboard re-reads the pill on that post.
        // One from before "Clear history" is deleted, not offered (`withdraw`).
        let offeredUnclaimed = PendingDictationChannel.current == nil
            && KeyboardFeatureSettings().isPasteTranscriptionEffective
            ? UnclaimedHandoff.withdraw(in: defaults)
            : nil
        if PolishHandoffConclusion.returnsToIdle(from: status) {
            updateStatus(.idle, keepsSharedStatus: newerRequestOutlivesHandoff())
        }
        // And it withdraws the dictation, which is the half that was missing. Telling
        // the user it is over and then typing into their field a few seconds later is
        // a resurrection, and decision 7's principle covers it: a result nobody is
        // waiting for any more may not be inserted. Clearing the record is how that
        // reaches the keyboard — its own run sees the record gone and stops, with no
        // new IPC and no second source of truth.
        //
        // This is the second app-side writer of a record the keyboard otherwise owns;
        // the other is the launch sweep. Both are the app concluding something the
        // keyboard did not.
        if let pending = PendingDictationChannel.current {
            PendingDictationChannel.clear()
            PersistentLog.log(.polishHandoff(
                step: "watchdog", outcome: "withdrawn", chars: pending.raw.count
            ))
        } else if let raw = offeredUnclaimed {
            PersistentLog.log(.polishHandoff(
                step: "watchdog", outcome: "unclaimed-offered", chars: raw.count
            ))
        }
    }
}
