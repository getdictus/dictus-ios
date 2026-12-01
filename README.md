# #1057 / #1070: does Dictus switch to Parakeet by itself after an Apple-route onboarding?

**Answer: no, in every case tested.** At the end of the download `activeModel` becomes
`parakeet-tdt-0.6b-v3` and `modelSelected name=parakeet-tdt-0.6b-v3` is logged, but
`speechEngineChoice` stays `apple`, so every dictation keeps running on Apple's engine
(`engine=AP`). Home reads « Modèle actif · Apple (sur l'appareil) ». On Models, Apple stays
highlighted and Parakeet sits under « Téléchargés » without the highlight. Nothing tells the
user: no message, no toast. `parakeetHandoffPending = true` stays set, and nothing reads it
(`DictusCore/ParakeetHandoff.swift`: "The switch itself is a later change").

Case (c) also turned up a separate problem. When the app is killed mid-download, iOS finishes
the transfer in the background, but nothing compiles or registers the model afterwards.
Parakeet's files sit on disk while the app shows it as not downloaded.

## Setup

- develop `4a34f34d` (Merge PR #1133), Debug build, Xcode 27.2. Each case runs on a new
  `Dictus Verify …` simulator (iPhone 17, iOS 26.5, French), created by `verify-dictus-ios` and
  deleted afterwards. The microphone is pre-granted.
- No iOS simulator ships Apple's speech model. The Debug-simulator `SimulatorHostRecognizer`
  therefore talked to a throwaway stub on `127.0.0.1:47811`, not committed. The stub reported
  `fr-FR` as installed and answered every `/transcribe` with the fixed text « Bonjour, ceci est
  un test de dictée. ». It proves which engine runs, not the quality of the transcription.
  The recorded audio is a `say` clip at the App Group root (`app-test-audio.wav`).
- Parakeet is recommended because the simulator reports the Mac's 24 GB of RAM.
- The keyboard mic does nothing useful while the onboarding is unfinished: it logs
  `micTapOpensOnboarding` and opens the app. The download (483 MB) took 33 to 82 s here,
  less than it takes to walk the remaining onboarding steps. So cases (b) and (c) tap
  Continuer, wait for 10 %, then set `dictus.hasCompletedOnboarding = YES`, which relaunches
  the app. The relaunch adopts the transfer (`modelDownloadSessionRestored tasks=2 models=1`,
  `resumedAfterRelaunch`), and the dictation then happens with the download still running.

## (a) No dictation during the download: not switched

`a-01-language-apple.png` (route line), `a-02-popup.png` (« Vous pouvez déjà dicter »),
`a-04-home.png`, `a-05-models.png`

```
13:57:49 AppleEngine action=onboardingRoute route=apple(languageCode: "fr", needsInstall: false) … modelReady=false
13:57:49 AppleEngine action=onboardingDownload plan=parakeetBehindApple("parakeet-tdt-0.6b-v3") handoff=true
13:57:49 modelDownloadStarted name=parakeet-tdt-0.6b-v3 size=483MB
13:57:49 modelSelected name=apple-speechtranscriber
13:59:11 modelDownloadCompleted name=parakeet-tdt-0.6b-v3
13:59:11 modelPrewarmStarted name=parakeet-tdt-0.6b-v3
13:59:13 modelCompilationCompleted name=parakeet-tdt-0.6b-v3 duration=2722ms
13:59:13 modelSelected name=parakeet-tdt-0.6b-v3
13:59:13 modelLoadStateChanged from=idle to=loading reason=selectModel-proactive
13:59:14 appWhisperKitLoaded model=apple-speechtranscriber          <- the "preload" loads Apple, not Parakeet
14:01:03 transcriptionStarted model=apple-speechtranscriber          (dictation after the end)
14:01:03 TranscriptionService languageResolution … engine=AP
```

App Group afterwards: `activeModel = parakeet-tdt-0.6b-v3`, `modelReady = 1`,
`speechEngineChoice = apple`, `parakeetHandoffPending = 1`. No `notAdoptedAsActive` line.

## (b) Keyboard: Apple dictation from Safari during the download: not switched

`b-kbd-03-kbd-dictation-inserted-during-download.png`, `b-kbd-05-models-after.png`,
`b-kbd-06-home-after.png`

```
14:18:40 modelDownloadProgress percent=10
14:18:42 appLaunched / modelDownloadSessionRestored tasks=2 models=1 / resumedAfterRelaunch percent=5
14:19:01 modelDownloadProgress percent=40
14:19:02 transcriptionStarted model=apple-speechtranscriber            (keyboard dictation 1, Safari)
14:19:02 TranscriptionService languageResolution … engine=AP
14:19:42 modelDownloadCompleted name=parakeet-tdt-0.6b-v3
14:19:42 ModelPrewarm action=deferredUntilForeground reason=appInBackground
14:19:59 transcriptionStarted model=apple-speechtranscriber            (keyboard dictation 2, compile still pending)
14:19:59 TranscriptionService languageResolution … engine=AP
14:20:03 ModelPrewarm action=resumedInForeground waitedMs=20167          (user opens Dictus)
14:20:07 modelCompilationCompleted duration=3916ms
14:20:07 modelSelected name=parakeet-tdt-0.6b-v3
14:20:07 appWhisperKitLoaded model=apple-speechtranscriber
```

App Group: same as (a). No `notAdoptedAsActive` line.

## (b) App: Apple dictation from Home during the download: not switched

`b-app-02-recording.png`, `b-app-03-dictation-result-during-download.png`,
`b-app-05-models-after.png`, `b-app-06-home-after.png`

```
14:24:11 modelDownloadSessionRestored tasks=2 models=1 / resumedAfterRelaunch percent=5
14:24:21 dictationStarted fromURL=false        (Home mic, download at 40-50 %)
14:24:28 transcriptionStarted model=apple-speechtranscriber
14:24:28 TranscriptionService languageResolution … engine=AP
14:24:38 modelDownloadCompleted name=parakeet-tdt-0.6b-v3
14:24:41 modelCompilationCompleted duration=2759ms
14:24:41 modelSelected name=parakeet-tdt-0.6b-v3
14:24:41 appWhisperKitLoaded model=apple-speechtranscriber
14:25:01 transcriptionStarted model=apple-speechtranscriber   engine=AP    (dictation after the end)
```

The keyboard and the app behave the same. Neither path changes the outcome, because
`prewarmEpoch` is captured after the transfer and only an expired launch-preload deadline
bumps the epoch. A dictation never does.

## (c) App killed during the download: transfer finishes in the background, model never adopted

`c-01-models-before-kill.png` (31 %), `c-02-models-after-relaunch.png` (preparation screen
frozen at 26 %), `c-03-preparation-after-90s.png`, `c-04-models-after-cold-relaunch.png`
(Parakeet under « Disponibles »)

```
14:26:39 modelDownloadProgress percent=30
14:26:40 (xcrun simctl terminate)
14:26:47 appLaunched / modelDownloadSessionRestored tasks=2 models=1
14:26:48 appLaunchState state=background          <- iOS relaunched Dictus in the background to hand back chunks
14:26:48 … 14:33:26 modelDownloadChunk …            (13 chunks over 6.5 min, app never opened; last: Preprocessor weight.bin)
                                                    no modelDownloadCompleted, no ModelPrewarm, no modelSelected
14:40:05 appDidBecomeActive                         (user opens Dictus: nothing resumes; preparation screen stuck at 26 %, no line in 3.5 min)
14:43:44 appLaunched (cold, foreground)
14:43:45 modelDownloadSessionRestored tasks=0 models=0
14:43:46 appWhisperKitLoaded model=apple-speechtranscriber
```

On disk: `Library/Application Support/FluidAudio/Models/parakeet-tdt-0.6b-v3` holds 469 MB,
and the staging folder is empty. App Group: no `activeModel`, no `modelReady`,
`speechEngineChoice = apple`, `parakeetHandoffPending = 1`. The verdict is not switched, and
the download is neither resumed nor restarted. The bytes arrived, but the app does not know
it has the model. Apple keeps dictating, so the user can still dictate. A tap on the Parakeet
card would start a new download that skips the files already on disk; not measured here.

### Variant: killed in the first 3 s (still listing files)

`c0-models-after-early-kill.png`: `modelDownloadStarted` at 14:15:26, relaunch at 14:15:29,
`modelDownloadSessionRestored tasks=0 models=0`. Nothing resumes, and Parakeet shows under
« Disponibles ».

### Variant: relaunched mid-onboarding, then Continuer pressed again

Seen once by accident. The app exited ~1 s after being sent to the background during the
onboarding; the simulator wrote no crash report and the cause was not established. The
onboarding then reopened on the language step (`onboardingStep` is still `language` while
the popup is up). A second Continuer, with Parakeet now ready, logged
`onboardingRoute route=downloadedModel … modelReady=true`, wrote
`speechEngineChoice = model` and cleared `parakeetHandoffPending`. **This is the only path
that ended on Parakeet**, and it took a second Continuer from the user.
