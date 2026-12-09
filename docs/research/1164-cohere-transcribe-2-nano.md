# Cohere Transcribe 2 Nano on iPhone (#1164)

**Issue:** [#1164](https://github.com/getdictus/dictus-ios/issues/1164). **Date:** 2026-12-08.
**Scope:** study only. No product code; the measurement tool is
[`tools/stt-model-bench`](../../tools/stt-model-bench/README.md).

Where each figure comes from:

- **[Mac]**: measured for this study on an Apple M4 Pro, 24 GB, macOS 27.0, Core ML on the
  Neural Engine. Speed and memory measured on a Mac say nothing exact about an iPhone.
- **[source]**: read in a linked file, not checked by us.
- No figure here was measured on an iPhone or a simulator. The simulator has no Neural
  Engine, so it would add nothing to the Mac's text and mislead on speed.

## Summary

- **The Core ML path exists today, through the library we already use.** FluidAudio
  [v0.18.6](https://github.com/FluidInference/FluidAudio/releases/tag/v0.18.6) (released
  2026-12-08) runs Nano through `CoherePipeline(model: .transcribe2Nano)`, with
  FluidInference's conversion. Dictus is on FluidAudio 0.15.8, so it would take a
  library upgrade.
- **French: Nano makes about half Whisper Small's errors on our recordings** (4.2 % against
  7.7 % WER [Mac]), and stays at 1.8 % on the long French clip where Parakeet's first
  pass drifts into English. English: all three within 1.4 %.
- **Nano does not return a language, but the language is one decoder step away.** Reading
  the decoder's prediction at the language slot of its prompt picked the right language
  on all 71 clips of the corpus, five languages, 0.9 to 107 s [Mac]. This is our probe,
  not a documented output.
- **Recommendation: add Nano as an extra option, not a replacement, once two things are
  done:** the FluidAudio upgrade, and the iPhone measurement below. Details at the end.

## 1. Core ML builds and licences

| build | source | size | runs in | licence |
|---|---|---|---|---|
| Upstream weights | [CohereLabs/cohere-transcribe-2.0-nano](https://huggingface.co/CohereLabs/cohere-transcribe-2.0-nano) rev `5c711e69` | 450M parameters | PyTorch, vLLM | Apache 2.0 [source] |
| **FluidInference `q8`** | [FluidInference/cohere-transcribe-2.0-nano-coreml](https://huggingface.co/FluidInference/cohere-transcribe-2.0-nano-coreml) rev `e662d2c9`, conversion code in [model-lab](https://github.com/Alex-Wengg/model-lab/tree/main/models/cohere-transcribe-2.0-coreml) | 505 MB downloaded: INT8 encoder 345 MB + FP16 decoder 160 MB, compiled `.mlmodelc` [Mac] | FluidAudio ≥ 0.18.6, iOS 17 / macOS 14 [source] | Apache 2.0 |
| FluidInference `f16` | same repo | 685 MB encoder + 160 MB decoder [source] | same | Apache 2.0 |
| Hex | [anomalyco/hex#3548](https://github.com/anomalyco/hex/pull/3548), release [`ios-cohere-nano-v1`](https://github.com/anomalyco/hex/releases/tag/ios-cohere-nano-v1) | 417,967,250 B zip (INT8, token embeddings as an external mmap'd file), compiled on the phone [source] | Hex's own runtime, iOS 18+ [source] | Hex code MIT (`LICENSE` at merge commit `f1e4d663`, Christopher Langton); weights Apache 2.0 |

- **FluidAudio support:** merged in [FluidAudio#1234](https://github.com/FluidInference/FluidAudio/pull/1234),
  shipped in v0.18.6. Language forced or detected (`language: nil`), verbatim or clean
  transcripts, 35 s windows with sliding-window stitching beyond. FluidInference reports
  26/28 upstream test clips token-identical to the PyTorch model [source].
- **Other builds** on Hugging Face (about ten community Core ML uploads, MLX, ONNX, GGUF)
  were not evaluated: none is published with a runtime we already ship.
- **Reuse:** this study reuses no Hex code. It read Hex's keyboard gating
  (`ios/HEXShared/CohereNanoModelStore.swift`, `ios/HEXKeyboard/KeyboardCohereNano.swift`)
  for section 4. If Dictus ever takes Hex code, it keeps Hex's MIT notice. Taking
  FluidAudio's path instead needs no Hex code at all.

## 2. Measurements

13 clips of [dictus-test-voices](https://github.com/getdictus/dictus-test-voices) at `331b535`,
every French and English clip with a reference transcript:

- French (9, 924 reference words): `elevenlabs/fr/fr-01` to `fr-04` (TTS, 4 to 5 s),
  `elevenlabs/fr/fr-long-01-workday-sync-fix` (TTS, 72 s, franglais),
  `pierre/fr/fr-01` to `fr-04` (Pierre reading, real microphone, 58 to 85 s).
- English (4, 281 words): `elevenlabs/en/en-01` to `en-03`, `elevenlabs/en/en-long-01-workday-retry-fix`.

Engines, each in its own process:

- Nano: FluidAudio 0.18.6, `q8`, language forced to the clip's.
  Nano-auto: the same, with the language left to the model.
- Parakeet v3: FluidAudio 0.15.8 as in the app, the first pass of `ParakeetEngine.transcribe`.
  The app's drift retry (#623) is **not** run.
- Whisper: `openai_whisper-small`, which `ModelInfo.recommendedIdentifier` offers where
  Parakeet does not fit, with the app's `DecodingOptions`, language forced.

Every text goes through `NonSpeechMarkers.spokenText`, then the same normalisation as
`tools/closing-phrase-bench/score.py`: lowercase, punctuation removed, numbers not
normalised.

### WER [Mac]

| language | clips | Nano | Nano, auto language | Parakeet v3 (1st pass) | Whisper Small |
|---|---|---|---|---|---|
| fr | TTS short (4) | 14.0 % | 14.0 % | 10.0 % | 12.0 % |
| fr | TTS long, franglais (1) | **1.8 %** | 1.8 % | 82.9 % | 3.9 % |
| fr | Pierre reading (4) | **4.3 %** | 4.3 % | 12.5 % | 8.7 % |
| fr | **all (9)** | **4.2 %** | 4.2 % | 29.8 % | 7.7 % |
| en | TTS short (3) | 7.9 % | 7.9 % | 5.3 % | 2.6 % |
| en | TTS long (1) | 0.4 % | 0.4 % | 0.4 % | 0.4 % |
| en | **all (4)** | 1.4 % | 1.4 % | 1.1 % | 0.7 % |

- Parakeet's 82.9 % is the drift into pseudo-English on French (« petit point on my
  journey ») that the app's #623 retry exists for. Without that clip Parakeet's French is
  12.5 % on Pierre's readings, still three times Nano's.
- The short TTS clips are 4 to 5 s and say punctuation aloud (« virgule », « point
  d'interrogation »). Nano turns « virgule » into a comma, which the reference counts as
  an error. Short-clip rates rest on 38 to 50 words: one word is 2 to 3 points.
- Nano writes numbers as digits: « au 14 mars à 9h30, salle 212 », « vers 14h »,
  « Platform 4 ». Relevant to #1068 (Parakeet writes « mille soixante-cinq »), not
  measured beyond these clips.
- Auto language gives the same text as forced language on all 13 clips.

### Download, load, speed, memory [Mac]

| | Nano | Parakeet v3 | Whisper Small |
|---|---|---|---|
| download | 505 MB | 469 MB on disk (catalogue: 483 MB) | 479 MB on disk (catalogue: 486 MB) |
| first launch: download + Core ML preparation | 65 s | 85 s | 70 s |
| later launch: load | 0.2 s | 0.1 s | 3.4 s |
| 4 s clip, warm | 0.14 s | 0.07 s | 0.24 s |
| 85 s clip, warm | 1.8 s | 1.3 s | 3.1 s |
| speed, all 13 clips, warm | 43× real time | 89× | 29× |
| footprint after load | 18 MB | 29 MB | 60 MB |
| peak during a decode, clips ≤ 35 s | 161 MB | 56 MB | 368 MB |
| peak during a decode, any clip | 200 MB | 60 MB | 406 MB |

`phys_footprint`, sampled every 10 ms. On a Mac the weights Core ML gives the Neural
Engine do not appear in the process footprint, so these are a floor for an iPhone, not a
prediction. The first-launch row includes the download, so it depends on the network.

## 3. Language detection

- **Nano returns no language.** The model card says so: with `language=None` « the model
  does not return the predicted language label » [source], and FluidAudio's
  `TranscriptionResult` has no language field [source: v0.18.6 `CoherePipeline.swift`].
- **The probe:** the prompt is `▁ <|startofcontext|> <|startoftranscript|> <|pnc|>
  <|verbatim|> <|xx|>`. Feeding it up to `<|verbatim|>` and reading the decoder's logits
  gives the model's prediction for the language slot (`languageProbe` in the bench):
  one encoder pass, which the transcription does anyway, and five decoder steps.

| clips [Mac] | right | median probability of the pick |
|---|---|---|
| French, 56 (incl. 47 of Pierre's spontaneous dictations, 0.9 to 107 s) | 56/56 | 1.00 |
| English, 4 | 4/4 | 1.00 |
| German, Spanish, Mandarin, 11 | 11/11 | 1.00 |
| of which under 4 s, 13 | 13/13 | 1.00 |

On every clip the language token was also the top token of the whole 16,384-token
vocabulary. Limits: TTS voices and one human speaker, one language per clip, no
genuinely mixed recording. The card warns that auto mode is weaker under 4 s [source];
on our 13 short clips the probe was not.

- **#1124 (« Langues » statistic):** the probe can give a per-dictation language without
  guessing from text, but only for dictations Nano transcribes; Parakeet and Whisper
  users would still need the text-based guess. It relies on behaviour Cohere does not
  document, so it needs a regression check on each model update.
- **#1068:** is about numbers written as words, not language. Nano's digits (above) are
  the relevant finding there.

## 4. Fit in Dictus

- **Keyboard round trip:** unchanged. Dictus transcribes in DictusApp, not in the
  keyboard, so Nano would run where Parakeet runs. Hex, by contrast, runs Nano inside its
  keyboard, but only on iPhones with 8 GB or more, and its code cites a 131 MB keyboard
  limit on 6 GB iPhones as the reason [source: `CohereNanoModelStore.swift`]. Nano in the
  Dictus keyboard is out of the question with the ~50 MB budget the keyboard keeps.
- **Background:** Nano runs `.cpuAndNeuralEngine` for both models
  (`CoherePipeline.defaultEncoderComputeUnits`) [source], the compute units Parakeet
  already uses from a backgrounded DictusApp. Not measured backgrounded.
- **Long dictations:** 35 s windows, stitched with a 5 s overlap. The long clips (72 to
  85 s) came out whole.
- **Devices:** FluidInference's build declares iOS 17, Dictus's minimum. Which Neural
  Engine generations run the INT8 encoder well, and whether pre-A14 iPhones (Parakeet
  runs on their CPU since #963) can run it at all, is unknown. Hex keeps it to iOS 18 and
  needs 1,000 MiB free to load it in its app [source].
- **Upgrade cost:** FluidAudio 0.15.8 → 0.18.6 touches Parakeet and Nemotron too. That
  upgrade is its own PR with its own Parakeet regression run on device.

## 5. What an iPhone has to measure

Before any product decision, on a Dictus Debug build or a test-only harness like
`tools/ane-harness`, on an iPhone 15 Pro (8 GB), an iPhone 13 (4 GB, A15) and one A14:

1. First load after download and a later cold load, in seconds.
2. `phys_footprint` and `os_proc_available_memory()` after load and at the peak of a
   decode of a 30 s and a 90 s dictation, with Parakeet unloaded.
3. Seconds per 30 s and 90 s dictation, foreground, then with DictusApp backgrounded and
   the keyboard in front (the real path).
4. Whether Core ML places the encoder on the Neural Engine (`MLComputePlan`), per device.
5. The same French dictations with Parakeet (with the #623 retry), Nano and Whisper Small.

The bench's `languageProbe` and its timing code can be lifted as they are.

## Recommendation

**Extra option, not a replacement, and not before the FluidAudio upgrade and the iPhone
run above.**

- For: in French, our main language, Nano halves Whisper Small's errors and avoids
  Parakeet's English drift on our recordings, at the same download size. It brings
  zh, ja, ko, vi, ar to a fast model, and a language signal for #1124.
- Not a replacement yet: 13 clips is a small sample, Parakeet is twice as fast and uses
  a third of the memory [Mac], and nothing about Nano is measured on an iPhone, in the
  background, or on 4 GB devices.
- Not « wait »: the path is the library we ship and its licence is Apache 2.0; the only
  thing to wait for is our own measurement.
