# #1057 — Parakeet offered at the end of the onboarding, switch, and recovery after a kill: simulator proofs

PR #1139, head `493e5e5d`. Before = the investigation on
[`proofs/1057-apple-onboarding-autoswitch`](https://github.com/getdictus/dictus-ios/tree/proofs/1057-apple-onboarding-autoswitch)
(develop `4a34f34d`). After = this branch.

## Method

Same as the investigation. Each run is a new `Dictus Verify …` simulator (iPhone 17, iOS 26.5, French,
slimmed), created by `verify-dictus-ios`, Debug build of `493e5e5d`, deleted afterwards. No simulator
ships Apple's speech model, so the Debug-simulator `SimulatorHostRecognizer` talked to a throwaway stub on
`127.0.0.1:47811` (not committed). It reports `fr-FR` installed and answers every `/transcribe` with
« Bonjour, ceci est un test de dictée. ». So it shows which engine runs, not transcription quality.
Parakeet's 483 MB were downloaded for real. To reach the last onboarding screen without walking through
iOS Settings, each run confirms the language (which starts the download behind Apple), then sets
`dictus.onboardingStep = completion` and relaunches. That kill is the one the investigation used, and
#449 adopts the transfer on relaunch.

The filtered logs of each run are `log-proof-<n>.txt`.

## Before / after

| Case | Before (investigation) | After (this PR) |
|---|---|---|
| (1) Choose Parakeet, wait | No question asked. `modelSelected parakeet`, but `speechEngineChoice` stays `apple` and the preload loads Apple (`appWhisperKitLoaded model=apple-speechtranscriber`). Home and Models stay on Apple. [a-04-home](https://github.com/getdictus/dictus-ios/blob/proofs/1057-apple-onboarding-autoswitch/a-04-home.png?raw=true), [a-05-models](https://github.com/getdictus/dictus-ios/blob/proofs/1057-apple-onboarding-autoswitch/a-05-models.png?raw=true) | Last screen asks. Progress, then « Préparation… », then `ParakeetHandoff action=switched trigger=compiled`. The preload loads Parakeet (`appWhisperKitLoaded model=parakeet-tdt-0.6b-v3`). The page says « Parakeet est prêt… ». Home and Models show Parakeet, and the next dictation runs with `engine=PK`. |
| (2) Choose Apple | No choice existed: Parakeet always downloaded | `choice=apple download=cancelled`, `cancelledByUser percent=27`, `modelCleanupPerformed reason=user-cancelled`. Staging and FluidAudio go from 64 MB + 24 MB to 0 B. Home shows « Essayer Parakeet », which can be closed (and stays closed after a relaunch); its button opens Models. |
| (3) Choose Parakeet, app killed during the install | Killed at ~30 %: preparation screen frozen at 26 %, model never adopted, Parakeet under « Disponibles ». [c-02](https://github.com/getdictus/dictus-ios/blob/proofs/1057-apple-onboarding-autoswitch/c-02-models-after-relaunch.png?raw=true), [c-04](https://github.com/getdictus/dictus-ios/blob/proofs/1057-apple-onboarding-autoswitch/c-04-models-after-cold-relaunch.png?raw=true). Killed in 3 s: nothing resumes, [c0](https://github.com/getdictus/dictus-ios/blob/proofs/1057-apple-onboarding-autoswitch/c0-models-after-early-kill.png?raw=true) | Killed at 30 %, reopened 40 min later: the page shows the download at 98 %, resumes, compiles, `switched` 8 s after opening. Staged « complete on disk, no manifest, not registered » (the investigation's case c end state): `ModelRecovery action=adopted reason=filesCompleteNotListed`, then `switched`. Staged « nothing on disk » (killed in 3 s): `ModelRecovery action=restarted reason=userChoseParakeet`, `modelDownloadStarted`, then `switched`. |
| (4) Dictate with Apple during the install | Dictation runs on AP, and nothing switches afterwards. [b-app-03](https://github.com/getdictus/dictus-ios/blob/proofs/1057-apple-onboarding-autoswitch/b-app-03-dictation-result-during-download.png?raw=true), [b-app-06](https://github.com/getdictus/dictus-ios/blob/proofs/1057-apple-onboarding-autoswitch/b-app-06-home-after.png?raw=true) | Recording runs while the compile ends: `deferred reason=dictationActive trigger=compiled`. That dictation is `engine=AP`. After `transcriptionCompleted`: `switched trigger=busyEnded`. The next dictation is `engine=PK`, and Home's tree carries « Parakeet est prêt : Dictus l’utilise maintenant pour dicter. ». |

## (1) Choose « Installer Parakeet » and wait

| Offer | Download | Compile | Switched | Home | Models |
|---|---|---|---|---|---|
| ![](1-01-offer.png) | ![](1-02-download-progress.png) | ![](1-03-preparing.png) | ![](1-04-switched-notice.png) | ![](1-05-home-parakeet.png) | ![](1-06-models-parakeet.png) |

```
15:42:54 AppleEngine action=onboardingDownload plan=parakeetBehindApple("parakeet-tdt-0.6b-v3") handoff=true
15:43:18 ParakeetHandoff action=chosen choice=parakeet state=downloading listed=false
15:43:48 ParakeetHandoff action=switched trigger=compiled
15:43:49 appWhisperKitLoaded model=parakeet-tdt-0.6b-v3
15:44:58 transcriptionStarted model=parakeet-tdt-0.6b-v3
15:44:58 TranscriptionService languageResolution … engine=PK
```

## (2) Choose « Rester sur Apple »

| Home card | Closed | Card's button opens Models |
|---|---|---|
| ![](2-02-home-try-parakeet-card.png) | ![](2-03-home-card-dismissed.png) | ![](2-04-card-opens-models.png) |

```
15:46:42 ParakeetHandoff action=chosen choice=apple download=cancelled
15:46:42 ModelDownload action=cancelledByUser percent=27
15:46:42 modelCleanupPerformed name=parakeet-tdt-0.6b-v3 reason=user-cancelled
15:47:04 ParakeetHandoff action=tryCardDismissed
```

On disk: `DictusModelDownloads` 64 MB and `FluidAudio` 24 MB before the answer, 0 B and 0 files after.

## (3) Choose Parakeet, app killed during the install

| Before the kill (30 %) | Reopened (98 %) | Switched | Staged: adopted | Staged: restart, Apple meanwhile | Staged: restart, switched |
|---|---|---|---|---|---|
| ![](3-01-installing-before-kill.png) | ![](3-02-reopened.png) | ![](3-03-switched.png) | ![](3-04-staged-adopted-switched.png) | ![](3-05-staged-restart-home-apple-meanwhile.png) | ![](3-06-staged-restart-home-switched-notice.png) |

```
15:50:27 modelDownloadProgress percent=30         (xcrun simctl terminate at 15:50:29)
15:53:31 … 16:28:35 appLaunched / appLaunchState state=background   (iOS hands back chunks, app never opened)
16:30:55 resumedAfterRelaunch percent=97          (user opens Dictus)
16:31:00 modelDownloadCompleted
16:31:03 ParakeetHandoff action=switched trigger=compiled
```

iOS handed back one small file per background relaunch, about every 15 minutes, so the app was opened
before the manifest finished. That run therefore goes through #449's adoption, not this PR's recovery.
The recovery's two branches were then reached from a state set by hand on the same device, with the app
stopped. Parakeet unlisted, `activeModel` removed, `speechEngineChoice = apple`,
`parakeetHandoffPending = 1`; and, for the restart, the FluidAudio cache deleted:

```
16:31:33 ModelRecovery action=adopted reason=filesCompleteNotListed trigger=launch deletesFiles=false
16:31:34 ModelDownload action=downloadPhaseSkipped reason=filesOnDisk
16:31:36 ParakeetHandoff action=switched trigger=compiled

16:31:48 ModelRecovery action=restarted reason=userChoseParakeet trigger=launch deletesFiles=false
16:31:48 modelDownloadStarted name=parakeet-tdt-0.6b-v3 size=483MB
16:33:34 ParakeetHandoff action=switched trigger=compiled
```

## (4) Dictate with Apple during the install

| Recording during the download | Still recording after the compile | That dictation (Apple, stub text) | Models after |
|---|---|---|---|
| ![](4-01-recording-during-install.png) | ![](4-02-still-recording-after-compile.png) | ![](4-03-apple-dictation-result.png) | ![](4-04-models-parakeet.png) |

```
16:28:13 dictationStarted fromURL=false
16:29:46 modelCompilationCompleted name=parakeet-tdt-0.6b-v3
16:29:46 ParakeetHandoff action=deferred reason=dictationActive trigger=compiled
16:29:52 transcriptionStarted model=apple-speechtranscriber … engine=AP
16:29:52 transcriptionCompleted words=7
16:29:52 ParakeetHandoff action=switched trigger=busyEnded
16:29:54 appWhisperKitLoaded model=parakeet-tdt-0.6b-v3
16:30:24 transcriptionStarted model=parakeet-tdt-0.6b-v3 … engine=PK
```

## Not shown here

- The keyboard path during the install. Keyboard dictations record in DictusApp and set the same
  `DictationCoordinator.status` the rule reads, but no keyboard dictation was driven in this run.
- The voice-note queue deferral (unit-tested rule; no shared voice note in the simulator).
- Anything about an iPhone: background scheduling, timings, memory.
