# #1057 — proofs for PR #1139

## Card « Utiliser » + Models after Non (current) — 2026-12-01 night

From Pierre's test of build 59. Head `27e7bc83` (cases a, b, c′ on `27e7bc83`; c and d on `7715360d`,
which differs only by the cancel fix of `27e7bc83`). Fresh `verify-dictus-ios` simulators (iPhone 17,
iOS 26.5, French, slimmed), Apple stub on `127.0.0.1:47811` (not committed), Parakeet downloaded for
real; the last onboarding step reached as below (`dictus.onboardingStep = completion` + relaunch).
Logs: `log-v4-*.txt`. `SMOKE PASS commit=27e7bc83`.

### (a) Oui while the download is running

| Oui → existing preparation screen | Final screen after the switch |
|---|---|
| ![](v4-a-01-oui-preparation-screen.png) | ![](v4-a-02-final-after-switch.png) |

```
21:54:07 ParakeetHandoff action=chosen choice=yes model=parakeet-tdt-0.6b-v3 state=downloading listed=false
21:54:20 modelDownloadCompleted
21:54:23 ParakeetHandoff action=switched model=parakeet-tdt-0.6b-v3 trigger=compiled
21:54:24 appWhisperKitLoaded model=parakeet-tdt-0.6b-v3
```

### (b) Oui, app killed at ~20 %, reopened 20 s later

| Before the kill | Reopened: resumes (38 %) | Final screen after the switch |
|---|---|---|
| ![](v4-b-01-oui-before-kill.png) | ![](v4-b-02-reopened-resumes.png) | ![](v4-b-03-final-after-switch.png) |

```
21:55:44 modelDownloadProgress percent=20            (xcrun simctl terminate right after)
21:56:08 ModelDownload action=resumedAfterRelaunch percent=32
21:56:08 ParakeetHandoff action=skipped reason=modelNotReady trigger=foreground
21:57:13 modelDownloadCompleted
21:57:16 ParakeetHandoff action=switched model=parakeet-tdt-0.6b-v3 trigger=compiled
21:57:17 appWhisperKitLoaded model=parakeet-tdt-0.6b-v3
```

### (c) Non, then « Utiliser Parakeet v3 » on the card while it downloads

| Home card | « Utiliser » → existing preparation screen | Home after the switch (card gone) |
|---|---|---|
| ![](v4-c-01-home-card-use.png) | ![](v4-c-02-use-preparation-screen.png) | ![](v4-c-03-home-after-switch.png) |

```
21:47:30 modelDownloadProgress percent=30
21:47:36 ParakeetHandoff action=chosen choice=useFromCard model=parakeet-tdt-0.6b-v3 state=downloading listed=false
21:48:37 modelDownloadCompleted
21:48:40 ParakeetHandoff action=switched model=parakeet-tdt-0.6b-v3 trigger=compiled
21:48:42 appWhisperKitLoaded model=parakeet-tdt-0.6b-v3
```

Card tree before: `Essayer Parakeet v3`, `Plus précis que le modèle d’Apple.`, `Utiliser Parakeet v3`.

### (c′) Non, then « Utiliser » once the model is ready: immediate switch + info line

| Home card, model ready | Right after « Utiliser » |
|---|---|
| ![](v4-c2-01-home-card-model-ready.png) | ![](v4-c2-02-immediate-switch-notice.png) |

```
21:52:45 ParakeetHandoff action=chosen choice=useFromCard model=parakeet-tdt-0.6b-v3 state=ready listed=true
21:52:45 ParakeetHandoff action=switched model=parakeet-tdt-0.6b-v3 trigger=card
21:52:47 appWhisperKitLoaded model=parakeet-tdt-0.6b-v3
```

Home's tree after: `Parakeet v3` (active model), `Parakeet v3 est prêt : Dictus l’utilise maintenant pour dicter.`, no card.

### (d) Non, then Models while it downloads: no full screen, nothing selected by itself, tap selects

| Models while downloading (row progress only) | Ready: under « Téléchargés », Apple still selected | Tap on Parakeet: selected | Home |
|---|---|---|---|
| ![](v4-d-01-models-downloading-no-fullscreen.png) | ![](v4-d-02-models-ready-not-selected.png) | ![](v4-d-03-tap-selects.png) | ![](v4-d-04-home-after-select.png) |

```
21:43:46 modelDownloadProgress percent=20             (Models open: no full-screen preparation)
21:45:29 modelCompilationCompleted name=parakeet-tdt-0.6b-v3
21:45:29 appWhisperKitLoaded model=apple-speechtranscriber    (Apple stays the engine; no `switched` line)
21:45:46 modelSelected name=parakeet-tdt-0.6b-v3       (tap on the row)
21:45:48 appWhisperKitLoaded model=parakeet-tdt-0.6b-v3
```

Before this change (build 59, Pierre's test): the full-screen preparation screen came up on Models
during that download and closed on « ready » with Apple still active.

---

## v3 design (current) — Pierre, 2026-12-01 evening

Head `6902b514` (Debug build). Fresh `verify-dictus-ios` simulators (iPhone 17, iOS 26.5, French,
slimmed), Apple's model through the throwaway stub on `127.0.0.1:47811` (not committed),
Parakeet's 483 MB downloaded for real. The last onboarding step is reached by setting
`dictus.onboardingStep = completion` and relaunching, as in every earlier section; that kill is
adopted by #449. Logs: `log-v3-a.txt` … `log-v3-d.txt`.

The start of the onboarding is develop's again: the recommended model downloads at the language
step, with develop's line and popup.

| Language step (as develop) | Popup (as develop) | Last step: the question |
|---|---|---|
| ![](v3-a-01-language-step-as-develop.png) | ![](v3-a-02-popup-as-develop.png) | ![](v3-a-03-question.png) |

### (a) Oui, download already finished

| Final screen right after Oui | Home | Models |
|---|---|---|
| ![](v3-a-04-final-after-oui.png) | ![](v3-a-05-home-parakeet.png) | ![](v3-a-06-models-parakeet-active.png) |

```
19:45:49 AppleEngine action=onboardingDownload plan=parakeetBehindApple("parakeet-tdt-0.6b-v3") handoff=true
19:45:50 modelDownloadStarted name=parakeet-tdt-0.6b-v3 size=483MB            (language step)
…        modelCompilationCompleted (while on the keyboard step)
19:47:08 ParakeetHandoff action=chosen choice=yes model=parakeet-tdt-0.6b-v3 state=ready listed=true
19:47:08 ParakeetHandoff action=switched model=parakeet-tdt-0.6b-v3 trigger=choice
19:47:09 appWhisperKitLoaded model=parakeet-tdt-0.6b-v3
```

### (b) Oui, download in progress → the existing preparation screen

| Oui → preparation screen | Compile | Final screen after the switch |
|---|---|---|
| ![](v3-b-01-oui-preparation-screen.png) | ![](v3-b-02-oui-preparation-compile.png) | ![](v3-b-03-final-after-switch.png) |

```
19:49:00 ParakeetHandoff action=chosen choice=yes model=parakeet-tdt-0.6b-v3 state=notDownloaded listed=false
19:49:47 modelDownloadCompleted
19:49:50 modelCompilationCompleted duration=3125ms
19:49:50 ParakeetHandoff action=switched model=parakeet-tdt-0.6b-v3 trigger=compiled
19:49:51 appWhisperKitLoaded model=parakeet-tdt-0.6b-v3
```

`state=notDownloaded` because the relaunch used to reach the last step came a second after
`modelDownloadStarted`, before a manifest existed, so the preparation page started the download
itself (its existing behaviour when nothing is moving).

**Same screen, reached from Models** (tapping Small on the Models tab of run (c)): it is
`ModelLoadingOverlay` in both places. The onboarding variant's last line differs and Models adds
« Annuler le téléchargement », as on develop.

| From the onboarding's Oui | From Models |
|---|---|
| ![](v3-b-01-oui-preparation-screen.png) | ![](v3-compare-models-preparation-screen.png) |

### (c) Non

| Final screen after Non | Home card | Models, download still running | Models, downloaded and inactive |
|---|---|---|---|
| ![](v3-c-01-final-after-non.png) | ![](v3-c-02-home-card.png) | ![](v3-c-03-models-still-downloading.png) | ![](v3-c-04-models-downloaded-inactive.png) |

```
19:51:29 ParakeetHandoff action=chosen choice=no model=parakeet-tdt-0.6b-v3 state=downloading listed=false
19:51:33 … 19:51:44 modelDownloadProgress percent=30 … 50        (the download goes on)
19:52:04 modelCompilationCompleted name=parakeet-tdt-0.6b-v3
19:52:04 appWhisperKitLoaded model=apple-speechtranscriber         (Apple still dictates)
         no `ParakeetHandoff action=switched` line
```

Home's tree: `Apple (sur l’appareil)`, `Essayer Parakeet v3`, `Plus précis que le modèle d’Apple.`

### (d) Oui, app killed during the download, reopened

| Before the kill (~30 %) | Reopened: the preparation resumes (38 %) | Final screen after the switch |
|---|---|---|
| ![](v3-d-01-oui-before-kill.png) | ![](v3-d-02-reopened-resumes.png) | ![](v3-d-03-final-after-switch.png) |

```
         (xcrun simctl terminate at 19:54:00, relaunch 20 s later; times in UTC as the log)
19:54:20 appLaunched
19:54:20 ModelDownload action=resumedAfterRelaunch percent=32
19:54:21 ParakeetHandoff action=skipped reason=modelNotReady trigger=foreground
19:54:47 modelDownloadCompleted
19:54:50 ParakeetHandoff action=switched model=parakeet-tdt-0.6b-v3 trigger=compiled
19:54:51 appWhisperKitLoaded model=parakeet-tdt-0.6b-v3
```

`scripts/simulator-smoke-test.sh`: `SMOKE PASS commit=6902b514`.

---

> **Everything below is SUPERSEDED** by the v3 design above: v1 (automatic switch) and v2 (offer screen
> with its own progress bar, then « nothing downloads before Installer Parakeet ») were replaced after
> Pierre's device test of builds 57/58. Kept for the record.

## (superseded) v2 — Parakeet offered at the end of the onboarding, switch, and recovery after a kill

PR #1139, head `493e5e5d`. Before = the investigation on
[`proofs/1057-apple-onboarding-autoswitch`](https://github.com/getdictus/dictus-ios/tree/proofs/1057-apple-onboarding-autoswitch)
(develop `4a34f34d`). After = this branch.

> **Update (head `b171d121`, commits `1df5bf0f` + `b171d121`):** the language step no longer downloads
> anything. Parakeet's download now starts at « Installer Parakeet ». Cases (1)–(4) below were run on
> `493e5e5d`, where the download still started at the language step; section (5) is the run on the new
> code. « Rester sur Apple » now keeps a Parakeet that is already complete, installed but inactive.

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

## (5) Nothing downloads before « Installer Parakeet »; copy changes (commit `1df5bf0f`)

Fresh `verify-dictus-ios` simulator, Debug build of `1df5bf0f`, French, Apple stub, same method. The
language step is confirmed, the run waits 15 s on the next step, then jumps to the last screen as above.

| Language step, fr | Language step, en | After Continuer: no popup | Last screen: nothing downloaded yet | Download started by « Installer Parakeet » | Switched |
|---|---|---|---|---|---|
| ![](5-01-language-step-fr.png) | ![](5-02-language-step-en.png) | ![](5-03-after-confirm-no-popup-fr.png) | ![](5-04-offer-nothing-downloaded-yet.png) | ![](5-05-download-started-by-install.png) | ![](5-06-switched.png) |

```
17:34:41 AppleEngine action=onboardingRoute route=apple(languageCode: "fr", needsInstall: false) …
17:34:41 AppleEngine action=onboardingOffer plan=parakeetBehindApple("parakeet-tdt-0.6b-v3") offered=true download=none
         (no modelDownloadStarted / modelDownloadProgress / modelDownloadTaskState line until the next one)
17:35:14 ParakeetHandoff action=chosen choice=parakeet state=notDownloaded listed=false
17:35:14 modelDownloadStarted name=parakeet-tdt-0.6b-v3 size=483MB
17:35:49 modelDownloadCompleted
17:35:52 ParakeetHandoff action=switched trigger=compiled
17:35:53 appWhisperKitLoaded model=parakeet-tdt-0.6b-v3
```

Before (`493e5e5d` and earlier): `AppleEngine action=onboardingDownload plan=parakeetBehindApple(…) handoff=true`
followed at once by `modelDownloadStarted` at the language step, then the popup « Vous pouvez déjà
dicter / Dictus télécharge Parakeet… en arrière-plan » ([1057 investigation a-02-popup](https://github.com/getdictus/dictus-ios/blob/proofs/1057-apple-onboarding-autoswitch/a-02-popup.png?raw=true)).
After: no popup on Apple's route. The next step is « Activez le clavier ».

| Text | Before | After |
|---|---|---|
| Language step, fr | La reconnaissance vocale d’Apple pour votre langue, intégrée à iOS : vous pouvez dicter tout de suite. Dictus télécharge Parakeet (~483 Mo), plus précis, en arrière-plan. Modifiable dans Modèles. | La reconnaissance vocale d’Apple pour votre langue, intégrée à iOS : vous pouvez dicter tout de suite. À la fin, Dictus vous proposera Parakeet (~483 Mo), plus précis. Modifiable dans Modèles. |
| Language step, en | Apple's speech recognition for your language, built into iOS: you can dictate at once. Dictus downloads Parakeet (~483 MB), more accurate, in the background. You can change it in Models. | Apple's speech recognition for your language, built into iOS: you can dictate at once. At the end, Dictus will offer you Parakeet (~483 MB), more accurate. You can change it in Models. |
| Popup (Apple's route) | « Vous pouvez déjà dicter » / « Dictus télécharge Parakeet (~483 Mo), plus précis, en arrière-plan. Ça va plus vite si Dictus reste ouvert. » | Removed: nothing downloads, so there is nothing to keep open. Today's route keeps « Gardez Dictus ouvert ». |
| Home card, fr | Plus précis que le modèle d’Apple, et il fonctionne hors connexion. L’installation prend environ 2 minutes. | Plus précis que le modèle d’Apple. L’installation prend environ 2 minutes. |
| Home card, en | More accurate than Apple's model, and it works offline. Installing it takes about 2 minutes. | More accurate than Apple's model. Installing it takes about 2 minutes. |

| Home card, fr | Home card, en |
|---|---|
| ![](5-07-home-card-fr.png) | ![](5-08-home-card-en.png) |

The two card captures come from a state set by hand on the same simulator after the switch
(`speechEngineChoice = apple`, `parakeetOffer = declined`): they show the text, not the decline flow,
which case (2) shows. The English captures use `-AppleLanguages (en)` (card) and an English device
(language step).

« Rester sur Apple » with Parakeet already complete (`b171d121`) is covered by unit tests
(`ModelRecoveryTests.testDeclinedCompleteNotRegisteredIsAdoptedNotDeleted`,
`testDeclinedPartialIsDeletedNotResumed`, `ParakeetHandoffTests.testStayingOnAppleNeverSwitchesEvenWithParakeetReady`),
not driven here. With the new flow, Parakeet can only be complete at that answer on an install an older
build started.
