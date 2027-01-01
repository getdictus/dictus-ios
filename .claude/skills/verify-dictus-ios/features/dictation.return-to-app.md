# Return to the app you were typing in

- **ID:** `dictation.return-to-app`
- **Tier:** Gratuit (Free)
- **Targets:** DictusApp + DictusKeyboard
- **Screens:** none of its own (overlay over `app.home`, not captured) — see [screens.md](screens.md)

## Sub-features

- `return.swipe-back`: After a cold start from the keyboard, an overlay tells the user to swipe back to the app they were typing in.
- `return.auto-return`: Where the host app is recognised, Dictus returns to it by itself after the dictation.
  On an ordinary cold start it opens the host app once recording has started, or at 250 ms at the latest. When the cold start's audio session is recovering (first activation refused, typically `'msrv'` after an audio server reset, #853), it holds the foreground instead (`hostReturn … holding reason=audioSessionRecovering`) and opens on recording (`via=recording`), on a failure (`via=failed`) or at 10 s (`via=holdCeiling`; 5 s before #899 added the late-reset wait). Meanwhile the overlay title reads « Préparation du micro… » instead of « Dictée en cours ».

## How to get to it (user POV)

1. With Dictus closed, tap the mic in the Dictus keyboard.
2. Dictus opens; swipe back (or wait for auto-return) to the app you were typing in.

## Driving it with axe + Argent

The cold start is reachable: run the `dictation.keyboard` recipe and capture the screen after `kbd mic` (`evidence.sh after-mic`). Without a model the app answers with the failure before any overlay, so only the hand-off half is shown.

```bash
.claude/skills/verify-dictus-ios/scripts/drive.sh wait-log '<APP> coldStartURLReceived isColdStart=true' 20 "$M"
```

## Gotchas

- **Not drivable in the simulator:** whether the return lands in the right host app, and the Spotlight/arbiter cases (#23). Device only; the simulator's host detection is not the phone's.
- The overlay needs a successful dictation start, i.e. a model.
- **Device drawing (#1185, #1380):** each new reading of the window logs `diagnosticProbe component=WindowShapeReader … action=windowShapeReported details=size=… radii=… insets=… scene=…`. Four zero radii on a screen with a bottom inset are treated as unread and estimated, so the drawing keeps rounded corners. Before the first reading the drawing uses SwiftUI's estimate, whose insets are read outside `.ignoresSafeArea()`: read inside, they were zero and the first frame was a square with no Dynamic Island. In the simulator that is one frame of the fade-in, so film the cold start (`simctl io … recordVideo`) and read it frame by frame; a screenshot misses it. Reachable without the keyboard: launch DictusApp, open Safari, `xcrun simctl openurl <udid> "dictus://dictate?source=keyboard"`, accept « Ouvrir dans « Dictus » ? ».
- **#853 in the simulator, title only:** a Debug build refuses every activation with `'msrv'` for a window after the first one when `debugSimulateAudioServerResetMs` is set in the app's own defaults (`xcrun simctl spawn <udid> defaults write <app data container>/Library/Preferences/com.pivi.dictus.plist debugSimulateAudioServerResetMs -int 2500`, after `dictus.modelReady` and `dictus.hasCompletedOnboarding` via `drive.sh set-default`). The overlay then reads « Préparation du micro… » (captured 2026-10-28, under the microphone permission prompt, which was refused so nothing recorded). Safari has no return scheme, so the held return itself (`holding reason=audioSessionRecovering`) is not reached there.
- **#899 late reset in the simulator:** add `debugSimulateAudioServerResetPostMs` next to the window (same plist): `debugSimulateAudioServerResetMs -int 5800` and `debugSimulateAudioServerResetPostMs -int 6000` refuse with `'msrv'` past the 3 s reset wait and then post `mediaServicesWereResetNotification`. Kill DictusApp, tap the mic, and right after `<APP> coldStartFlagSet active=true` run `xcrun simctl spawn <udid> notifyutil -p com.pivi.dictus.statusChanged`: on a device the keyboard is expected to be suspended behind DictusApp and to refresh on return (not measured), while in the simulator it keeps running and its 5 s watchdog drops `requested` before the late reset unless it has read `coldStartActive` (15 s grace). Expect `sessionActivationAwaitedLateReset … reset=true keyboardWaiting=true`, `coldStartRetryAfterMediaServicesReset waitedMs=… failedAttempts=3`, `audioEngineStarted`, overlay « Préparation du micro… » then « Dictée en cours ». Leaving with « ◀ Safari » (35, 39) pt during the wait ends in « La dictée n’a pas pu démarrer. Touchez à nouveau le micro. ». Evidence: `docs/agents/evidence/899/`. With Safari's suggestions open the keyboard sits higher: tap the mic pill at (357, 559) pt if `kbd mic` types a letter.
- **Device only (#853):** the held return and a real audio server reset during a cold start, which nobody can trigger on demand. A reset that lands after DictusApp has left the foreground must end in « La dictée n’a pas pu démarrer. Touchez à nouveau le micro. » with `engineStartSkipped appState=background` in the log, never a `dictationFailed error=engine.start failed`.
- **#899 cancel tapped while DictusApp was suspended:** each mic tap writes a request id (`dictus.keyboardRequestID`) and each ✕ records the id it was tapped on (`dictus.cancelledRequestID`). When the next tap's URL resumes DictusApp, a cancel aimed at a replaced request that no live dictation still serves is ignored (`<APP> … action=cancelIgnored details=reason=superseded cancelled=<old> latest=<new>`) and the new dictation goes on. Before, it was honoured and wrote `idle` over the new `requested`: the keyboard dropped to idle about one second after the URL and the parked start ended with `coldStartRetry keyboardStatus=idle`. A cancel whose dictation is still recording, transcribing or preparing its microphone is honoured as before. Since #1457 the keyboard giving up on a recording (`dictationStateReconciled`) records the id too, so the next tap survives it; a recording started in the app, which no id names, is ended by either cancel, but a transcription started there or a retry is not ended by an out-of-date one. Simulator replay: launch DictusApp, open Safari, `kill -STOP <pid>`, write `dictus.cancelRequested -bool YES` and `dictus.keyboardRequestID` / `dictus.cancelledRequestID -string OLD1` in the App Group plist, `xcrun simctl spawn <udid> notifyutil -p com.pivi.dictus.cancelRecording`, tap the mic, `kill -CONT <pid>` 0.8 s later. Expect `cancelIgnored … reason=superseded cancelled=OLD1`, then `<KBD> statusChanged from=requested to=failed` (no model) and never `from=requested to=idle`.
