# Proofs for #1201: Cohere Transcribe 2 Nano (#1164)

Not for merge. Evidence for [PR #1201](https://github.com/getdictus/dictus-ios/pull/1201).

Simulator `iris-1164-proof`: iPhone 17, iOS 26.5, French locale, slimmed with simslim.
Debug build of `feature/1164-cohere-nano` at `57ef1657` (both bundles' `DictusBuildInfo.plist`).
Audio: a 5.4 s French sentence synthesized with macOS `say` ("Bonjour, ceci est un test de dictée
avec le modèle Cohere Nano sur le simulateur."), injected with `-DictusDebugInjectAudio`. No room
audio, no third-party recording. The simulator has no Neural Engine: its times are not device times.

| File | What it shows |
|---|---|
| `01-switch-off-models-top.png`, `02-switch-off-models-bottom.png` | Switch off (`-DictusDebugCohereNano NO`): Models lists no Cohere Nano and no Cohere engine paragraph |
| `03-switch-on-models-nano.png` | Switch on: Cohere Nano in "Available", ~529 MB |
| `04-nano-languages.png` | Its language sheet: 14 languages, French, English, Spanish, German first |
| `05-nano-downloading.png` | Download on demand (43 s for 529 MB), then preparation (2.5 s) |
| `06-nano-downloaded.png` | Nano in "Downloaded", selected |
| `07a-app-transcribing.png`, `07b-app-dictation-result.png` | Dictation from the app: exact text, 3.0 s for 5.4 s of audio |
| `08-keyboard-in-safari.png`, `09-keyboard-recording.png`, `10-keyboard-inserted.png` | Same dictation from the Dictus keyboard in Safari (Full Access granted): recorded, transcribed by Nano in the background (3.1 s), inserted |
| `11-experiments-switch-on.png` | Settings → Keyboard → Experiments: the "Cohere Nano model" toggle |
| `dictus-log-excerpt.txt` | App Group log lines for the download, load (`download=false`: local only), language (`engine=CO stt=fr`) and both transcriptions |
| `swift-test-summary.txt` | `cd DictusCore && swift test` at `57ef1657`: 4,730 tests, 4 skipped, 0 failures (4,741 after merging develop) |
| `swiftlint.txt` | `swiftlint lint --strict`: exit 0 |
| `bench-nano-parakeet-turbo.md` | `tools/stt-model-bench` on a Mac (M4 Pro, 24 GB, macOS 27.0): WER, load, speed, memory for Nano, Parakeet v3, Whisper Turbo |
| `bench-fluidaudio-upgrade.md` | Same bench, Parakeet v3 and Nemotron on FluidAudio 0.15.8 vs 0.18.6 |

Local paths in the text files are replaced by `<scratch>` and `<sim-container>`.
