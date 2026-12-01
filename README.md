# Proofs: voice notes go back to the app, read by the downloaded model

Simulator: iPhone 17, iOS 26.5, slimmed (simslim), Debug build of the PR branch, created for the run and
deleted after it (`verify-dictus-ios`). Pro trial active, voice notes on, voice-note language on automatic
detection (the default), keyboard language `fr`. The audio is fictional, synthesised on the Mac with `say`,
copied into Files › On My iPhone and shared to Dictus from Files.

- (a) and (b): build `bdb50df1` (the two reverts). Parakeet v3 downloaded and picked.
- (c) and (d): build `23ae8510` (reverts + the #1093/#1095 port). It differs from the PR head only by
  one doc comment. Apple's model picked on the Models screen.

No iOS simulator ships Apple's speech model, so the Debug-simulator-only `SimulatorHostRecognizer` (#1036)
asks a throwaway helper on the Mac (127.0.0.1:47811, not committed) running macOS's own `SpeechTranscriber`,
the seam #1093 used. For (d), the App Group was put in the "nothing downloaded" state
(`dictus.modelReady = false`, `dictus.downloadedModels = []`), the state a user who picked Apple at
onboarding without a download is in (#1065): the Models screen does not let the last model be deleted.

| Case | Files | What it shows |
|---|---|---|
| (a) Dictus killed, Parakeet picked | `a-dictus-killed.mp4`, `a-01-result-in-dictus.png` | The share sheet opens Dictus, which transcribes the note: `engine=PK`. |
| (b) Dictus open, Parakeet picked | `b-dictus-open.mp4`, `b-01-after-share.png` | The app, alive behind Files, takes the note at once (`accepted`, `warm`); Files stays on screen: `engine=PK`. |
| (c) Apple picked, Parakeet downloaded | `c-00-models-apple-picked.png`, `c-apple-picked-parakeet-downloaded.mp4`, `c-01-card-parakeet.png` | A Spanish note is read by Parakeet (`downloadedModelOverApple=parakeet-tdt-0.6b-v3`, `engine=PK`): "Hola, te mando este mensaje para confirmar la cena del sábado en casa de mamá. Llevo el postre." |
| (d) Apple picked, nothing downloaded | `d-apple-picked-no-model.mp4`, `d-01-card-apple-assumed.png` | The same Spanish note is read by Apple's model in French (`engine=AP lang=fr assumed=true`) and the card says "Transcrit en français, votre langue de dictée. Le modèle d'Apple ne détecte pas la langue." with the link to the voice-note language. |

`log.txt`: the `dictus_debug.log` lines of each case.

Not shown here: an iPhone (real voices, WhatsApp, memory, a cold Core ML cache compiling on the Neural
Engine), and the Live Activity.
