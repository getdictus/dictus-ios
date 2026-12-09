# Polish after transcription: prior art, bench, and a plan for after 2.2

**Issues:** [#141](https://github.com/getdictus/dictus-ios/issues/141) (faithful local polish),
[#385](https://github.com/getdictus/dictus-ios/issues/385), [#521](https://github.com/getdictus/dictus-ios/issues/521),
[#469](https://github.com/getdictus/dictus-ios/issues/469), [#474](https://github.com/getdictus/dictus-ios/issues/474),
[#270](https://github.com/getdictus/dictus-ios/issues/270), [#455](https://github.com/getdictus/dictus-ios/issues/455),
[#881](https://github.com/getdictus/dictus-ios/issues/881).
**Date:** 2026-12-09. **Scope:** study only. No app code changed. Polish code read on `origin/develop` at `768c86b6`.
**Predecessors:** [`268-second-llm-backend.md`](268-second-llm-backend.md) and
[`268-ane-background-llm.md`](268-ane-background-llm.md). This study assumes their findings and does not repeat them.

Where each figure comes from:

- **[Mac]**: measured for this study on an Apple M4 Pro, 24 GB, macOS 27.0. Mac speed says nothing exact about an iPhone.
- **[field]**: measured on Pierre's iPhone 15 Pro Max and quoted from the tracker or a predecessor study.
- **[source]**: read in a linked file, not checked by us.
- **[estimate]**: arithmetic on the above. The reasoning is written next to it.

## Summary

1. **Neither Hex nor FluidVoice runs an LLM polish on the iPhone.** Hex ships deterministic rules plus a 30 MB
   Core ML tagger (English only), with Apple Intelligence as an experiment that is off by default. FluidVoice's
   local polish models are Mac only and closed. The closest prior art says: rules on the phone, LLM elsewhere.
2. **Today's speech engines already do most of what #141 asked.** Parakeet v3 and Cohere Nano returned
   punctuation and sentence capitals on 17 of 20 raw transcripts [Mac]. What is left is fillers (Nano keeps
   `euh`), stutters, long run-on dictations, and numbers.
3. **Apple Foundation Models (FM) is the least faithful of the candidates that work.** It shifted register
   (`pourquoi je dois` → `pourquoi dois-je`, adds `ne`), translated tech English (`feature` → `fonctionnalité`),
   swapped `Hello` for `Bonjour`, and left a 135-word run-on without one punctuation mark. Dictus's guardrail
   caught 4 of these outputs, not all. Median 1.9 s on the Mac [Mac], p50 1.65 s on device [field].
4. **Qwen3.5-2B (Q4_K_M, llama.cpp) is the best small model here, and it does not fit Dictus as built.**
   18 of 20 outputs passed the guardrail; outside the one ASR-repair input it changed 13 words in all, against
   60 for FM, and it punctuated the run-on (0 → 19 marks). But polish runs in the keyboard (~50 MB, no room) or
   in a backgrounded DictusApp (no GPU, #268): on its CPU an A17 Pro would take an estimated **~20 s** per call
   with the shipping prompt, **~3 to 8 s** with the instructions pre-filled once and cached. The A15 (4 GB) has
   no viable route. Gemma 3 1B is disqualified: it copied the prompt's examples and invented whole sentences.
5. **Recommendation:** keep the LLM polish off by default; make a deterministic rules layer (French included)
   the default free polish; keep FM as an opt-in experiment; decide on a local LLM only after one A17 Pro
   measurement of Qwen3.5-2B on the CPU with cached instructions.

## 1. Prior art on iPhone

Hex and FluidVoice were read by Titus (Hex `dev` at
[`b4d16780`](https://github.com/anomalyco/hex/tree/b4d167802098db1c8cd91184900fb88ff6d7e1a0), FluidVoice `main` at
[`abbf499`](https://github.com/altic-dev/FluidVoice/tree/abbf49907fdbb2a04173c98d86f46d0e6d6b4884)). This section
cites that reading and checks only what it did not establish.

| | Hex (iOS) | FluidVoice |
|---|---|---|
| Repository | [anomalyco/hex](https://github.com/anomalyco/hex), MIT. **Checked: the right repo.** Its description says "mac, windows and linux", but the iOS app is in `ios/` | [altic-dev/FluidVoice](https://github.com/altic-dev/FluidVoice), GPL-3.0. Ideas only, no code copied |
| Polish on the iPhone | **No LLM.** Rules + tagger, in the app only | **None public.** iOS is a TestFlight build with no public code |
| Model | "CleanupTaggerV3.1": Span-CRF on [`jhu-clsp/ettin-encoder-32m`](https://huggingface.co/jhu-clsp/ettin-encoder-32m), Apache-2.0, INT8, 30 MB | Mac: "Fluid 1.1 Ripple" (~600 MB) and "Splash" (~750 MB); weights not published |
| Engine | Core ML, CPU | MLX or llama.cpp, behind `#if PRIVATE_AI_PROVIDER` (private code) |
| Latency, memory | 350 to 1,000 ms per dictation [source] | not published |
| Languages | Tagger: English only. Rules: see below. **French gets spacing and spoken punctuation, no filler rules** | Prompt in English, no language contract |
| Apple Intelligence | An experiment, **off by default** (checked: [`AppleIntelligenceCleanupSettings.swift`](https://github.com/anomalyco/hex/blob/b4d167802098db1c8cd91184900fb88ff6d7e1a0/ios/HEXShared/AppleIntelligenceCleanupSettings.swift)), 2 s budget, falls back to the raw | — |
| Prompt | — | [`SettingsStore.swift` l.1062-1094](https://github.com/altic-dev/FluidVoice/blob/abbf49907fdbb2a04173c98d86f46d0e6d6b4884/Sources/Fluid/Persistence/SettingsStore.swift#L1062-L1094): today a one-line "smallest edits" role; the older prompt below it removes fillers and false starts, converts numbers, applies "scratch that" corrections, expands abbreviations |

Hex files: [`ios/docs/dictation.md`](https://github.com/anomalyco/hex/blob/b4d167802098db1c8cd91184900fb88ff6d7e1a0/ios/docs/dictation.md),
[`ios/HEXMobile/CleanupV3/`](https://github.com/anomalyco/hex/tree/b4d167802098db1c8cd91184900fb88ff6d7e1a0/ios/HEXMobile/CleanupV3),
[`SpokenCleanupRules.swift`](https://github.com/anomalyco/hex/blob/b4d167802098db1c8cd91184900fb88ff6d7e1a0/ios/HEXShared/Formatting/SpokenCleanupRules.swift),
[`FrenchSpacing.swift`](https://github.com/anomalyco/hex/blob/b4d167802098db1c8cd91184900fb88ff6d7e1a0/ios/HEXShared/Formatting/FrenchSpacing.swift),
[`SpokenNumbers.swift`](https://github.com/anomalyco/hex/blob/b4d167802098db1c8cd91184900fb88ff6d7e1a0/ios/HEXShared/Formatting/SpokenNumbers.swift).

Checked in this study:

- `SpokenCleanupRules` covers **Spanish, German and Norwegian only**. Its header says why: on Spanish, the English
  tagger dropped negations ("Te digo que no puedo ir" became "Te puedo ir"), so those languages got word rules
  instead. French has no filler or correction rules in Hex.
- Ideas worth taking, none of them an LLM: hesitation sounds removed anywhere; a filler phrase removed only when
  set off by commas; spoken corrections ("à 3 h, non, à 4 h") resolved only when a same-kind word is found within
  8 words; numbers never converted inside a learned word. FluidVoice adds "scratch that" commands and an explicit
  "do not answer questions" rule, which Dictus's prompts already have.

## 2. Bench

### Inputs

20 raw transcripts, 1,683 words, from [dictus-test-voices](https://github.com/getdictus/dictus-test-voices) at
`331b535`, each clip decoded by **Parakeet v3** (FluidAudio 0.18.6, first pass, no #623 retry) and **Cohere Nano**
(`q8`, language forced) with [`tools/stt-model-bench`](../../tools/stt-model-bench/README.md). The #1164 outputs
were no longer on disk, so they were run again.

| clips | language | why |
|---|---|---|
| 6 of Pierre's spontaneous dictations (`pierre/fr/fr-07, 11, 22, 25, 34, 39`), 9 to 37 s | fr | real speech: fillers, stutters, franglais, one 135-word run-on |
| `elevenlabs/fr/fr-long-01` (72 s, franglais) | fr | Parakeet drifts into pseudo-English on it: the ASR-repair case |
| `elevenlabs/en/en-01`, `en-03`, `en-long-01` | en | numbers, a 72 s update |

Pierre's dictations have no reference transcript, so words are counted **against the raw**, as asked.

### Candidates

All four run through the **same pipeline as the app**, from `DictusCore` at `768c86b6`: `VerbalPunctuationPrepass`
→ `PolishPostpass.encodeForEngine` → engine → `PolishPipeline.transform` (decode, typography, `PolishGuardrail`) →
`PolishPipeline.resolvedOutput`. A guardrail rejection delivers the deterministic floor, as on device. Every model
got the shipping Natural prompt (`PolishNaturalPromptFR` / `EN`) and the shipping user turn.

| candidate | model | engine | licence |
|---|---|---|---|
| floor | none: the prepass + typography the app inserts when polish fails | — | — |
| **rules** | none: floor + hesitation sounds (`euh heu hum bah` / `um uh erm hmm`) + immediate same-word stutters + sentence-start capitals. Never adds a terminal mark. Hex-style, French included | Swift, < 1 ms | — |
| **Apple FM** | Apple's on-device model (~3B, 2-bit QAT [source]) | Foundation Models, `AppleFoundationModelsPolishEngine` as shipped, prewarmed | OS |
| **Qwen3.5-2B** | [`unsloth/Qwen3.5-2B-GGUF`](https://huggingface.co/unsloth/Qwen3.5-2B-GGUF) rev `f6d5376b`, Q4_K_M, 1.28 GB, thinking off | llama.cpp [`b13122`](https://github.com/ggml-org/llama.cpp/releases/tag/b13122), temperature 0 | Apache-2.0 |
| **Gemma 3 1B** | [`unsloth/gemma-3-1b-it-GGUF`](https://huggingface.co/unsloth/gemma-3-1b-it-GGUF) rev `f0b45be0`, Q4_K_M, 806 MB | llama.cpp `b13122`, temperature 0 | Gemma terms |

The Hex tagger was not benched: it is English only, and the question here is French first.
Not benched again because #268 already measured them on the same prompt: `gemma3:4b` (72/72, but 3.4 GB),
`qwen3.5:0.8b` (invented content), Qwen3-1.7B on the Neural Engine (14 s on device).

### Results [Mac]

What reaches the text field, after the guardrail. "Content words dropped" excludes hesitation sounds and
stutters, which the prompt licenses.

| | delivered as polished / rejected by guardrail | words added | content words dropped | inputs with ≥ 1 added or dropped word | punctuation marks (raw 175) | median / p90 ms, Mac |
|---|---|---|---|---|---|---|
| floor (no polish) | — | 0 | 0 | 0/20 | 175 | 0 |
| **rules** | — | 0 | 3 ¹ | 2/20 ¹ | 175 | < 1 |
| **Apple FM** | 16 / 4 | 164 | 163 | 8/20 | 186 | 1,874 / 5,772 |
| **Qwen3.5-2B** (Metal) | 18 / 2 | 144 | 147 | 3/20 | 218 | 1,345 / 3,056 |
| **Gemma 3 1B** (Metal) | 6 / 14 | 147 | 188 | 3/20 | 187 | 896 / 994 |

¹ Each is a stutter split by a filler (`sur euh sur`): removing the filler made it a same-word repeat. The rules
did what they should; the counter calls it a drop.

**The ASR-repair input dominates the totals.** On `fr-long-01` decoded by Parakeet (pseudo-English), FM changed
149 words and Qwen 143. Without it:

| | words added / dropped, 19 inputs | what the changes were |
|---|---|---|
| Apple FM, engine output | 24 / 36 | register shifts, translations, a swapped greeting, numbers (below) |
| Qwen3.5-2B, engine output | 3 / 10 | both `fr-22` outputs rejected by the guardrail (a rephrased question, a dropped `déjà`); 4 words dropped across the two `fr-39` run-ons |
| rules | 0 / 3 ¹ | stutters only |

What each model did, with excerpts (third-party names masked):

- **Fillers and stutters (Nano keeps `euh`).** Rules removed 13 hesitation sounds and 6 stutters. FM removed 2
  in what it delivered, Qwen 4. On Nano's `on fait des des merges`, both models kept the repeat.
- **Run-on dictation.** `fr-39` by Parakeet: 135 words, no punctuation at all. **FM returned it with 0 marks.**
  Qwen added 19 (`Aussi là, moi je vais aller me coucher. Donc moi, ce que j'aimerais que tu fasses…`). Gemma added
  12 but deleted the middle of the text. This is the one input where an LLM clearly beats rules.
- **FM breaks the "preserve" rules of its own prompt.** `pourquoi je dois faire ça` → `pourquoi dois-je faire ça`;
  `j'ai pas envie` → `je n'ai pas envie`; `on fait des merges` → `nous faisons des merges`; `la nouvelle feature
  … ready` → `la nouvelle fonctionnalité … prête`; `Hello [masqué]` → `Bonjour [masqué]`; `from scratch` →
  `à partir de zéro`. The guardrail's `lostWord` check rejected 4 such outputs; `nous faisons` and `Bonjour`
  went through.
- **FM is not deterministic.** 5 of 20 outputs differed between two runs on the same input.
- **Numbers.** FM: `three thirty` → `3:30`. Qwen and rules left it in words. Nano already writes digits
  (`Platform 4`, `9h30`), Parakeet does in French.
- **ASR repair does not work.** On Parakeet's drift (`petit point on my journey`), both FM and Qwen translated the
  pseudo-English word by word: `petit point sur mon voyage`, where the speaker said "sur ma journée". Nano
  transcribed the same clip correctly. Repair belongs to the speech engine (Nano, #623 retry), not to polish.
- **Terminal period (#521).** 17 of 20 raw transcripts already end with `.` `?` or `!`: the speech engine puts it
  there, not polish. FM and Qwen each added one to 2 of the remaining 3. Rules add none.
- **Gemma 3 1B is disqualified.** It answered `Nearly there.` for two English inputs, and replaced Pierre's
  `fr-11` with the prompt's own example sentence (`Je sais pas trop si on doit y aller maintenant. Tu vois ?`). The
  guardrail rejected 14 of 20, so the user would mostly have got the floor. It confirms #268's verdict on this
  model.

### Latency and memory [Mac]

Prompt: the shipping French instructions are ~1,650 tokens, so every call pre-fills 1,430 to 1,960 tokens.

| | prefill | decode | per call (median / max) | memory |
|---|---|---|---|---|
| Apple FM | — | — | 1.9 s / 8.4 s (1,185-char input) | out of process, owned by the OS |
| Qwen3.5-2B, Metal | 1,922 tok/s | 131 tok/s | 1.3 s / 3.3 s | 1.48 GB resident, 282 MB `phys_footprint` |
| Qwen3.5-2B, CPU, 4 threads | 250 tok/s | 78 tok/s | 7.3 to 10.3 s | 2.72 GB resident, 1.51 GB footprint |
| Qwen3.5-2B, CPU, 2 threads | 137 tok/s | 48 tok/s | 13.4 to 18.0 s | 2.72 GB resident, 1.50 GB footprint |
| Gemma 3 1B, Metal | 3,720 tok/s | 182 tok/s | 0.6 to 2.0 s | 0.96 GB resident, 229 MB footprint |
| Gemma 3 1B, CPU, 4 threads | 710 tok/s | 96 tok/s | 2.4 to 2.7 s | 1.50 GB resident, 765 MB footprint |

CPU rows: 3 inputs (128, 411, 1,318 characters). Memory from `/usr/bin/time -l`. On the Mac, Metal buffers are
not counted in `phys_footprint`, so the Metal footprint is a floor.

### iPhone estimate [estimate]

Where polish can run in Dictus today decides the estimate more than the model does:

- **In the keyboard extension** (where polish runs since #361): ~50 MB. No candidate model fits. Out.
- **In DictusApp, backgrounded** (every keyboard dictation): **no GPU** (#268, Finding 1). CPU or Neural Engine only.
- **In DictusApp, in the foreground** (a dictation started in the app, voice notes): GPU allowed.

Method: decode is bound by memory bandwidth, so it scales with bandwidth; prefill is bound by compute, so it
scales with GPU throughput (GPU) or with per-core speed × cores (CPU).

| Qwen3.5-2B, one dictation of ~100 output tokens | A15 (iPhone 13, 4 GB) | A17 Pro (iPhone 15 Pro, 8 GB) |
|---|---|---|
| GPU decode: 131 tok/s × bandwidth ratio (34 or 51 GB/s against 273) | ~16 tok/s | ~24 tok/s |
| GPU prefill: 1,922 tok/s × GPU throughput ratio (~1.2 or ~2.1 TFLOPS against ~8.5) | ~270 tok/s | ~470 tok/s |
| **GPU, foreground only, full prompt** | **~12 s** | **~8 s** |
| GPU, foreground, instructions pre-filled once and cached (only the transcript, ~50 to 450 tokens, per call) | ~6 to 8 s | ~4 to 5 s |
| **CPU, backgrounded** (2 P-cores: Mac 2-thread figures, 137 tok/s prefill and 48 tok/s decode, × ~0.6 for A15, ~0.75 for A17 per-core speed) | not viable: 1.5 GB footprint next to Parakeet on 4 GB | **~20 s** full prompt; **~3 to 8 s** with the cache (0.5 to 4.4 s prefill + ~2.8 s per 100 output tokens) |
| Neural Engine, backgrounded (#268, Qwen3-1.7B, measured on device) | — | 14 s [field] |

Against: FM p50 **1.65 s** on the same A17 Pro class [field], and 12 s for 391 characters, 21 s for 1,015 in real
use [field] — the slowness that made Pierre turn polish off. So with the cache, CPU Qwen on an A17 Pro would be
slower than FM on short dictations and possibly faster on long ones; without it, slower everywhere. The A15 has no
viable route. These figures are arithmetic, not measurements. The one measured local figure on a phone (#268's
14 s, Neural Engine, full prompt) is in the same range as the uncached estimate. The cached CPU figure is the one
this study cannot vouch for: the ×0.75 for a CPU decode that is partly bandwidth-bound, background CPU scheduling
and heat (#268 saw the ANE throttle within 90 s) are all unmeasured.

## 3. Recommendation

1. **Model and engine: none shipped for now; one measurement to buy.** Qwen3.5-2B (Apache-2.0, llama.cpp,
   Q4_K_M, 1.28 GB download) is the candidate to keep: the most faithful output here, and llama.cpp runs it on CPU
   and Metal on iOS. It cannot run in the keyboard, so it would mean polishing in DictusApp before the App Group
   write, on the CPU for keyboard dictations. Before any build: one A17 Pro measurement of that setup
   (backgrounded, CPU, instructions pre-filled once and cached, 10 dictations in a row for heat). Go only if a
   400-character dictation stays under ~5 s. 8 GB iPhones only; never the A15 class.
2. **Default: LLM polish off.** It is off on Pierre's device already; keep it off for everyone. Apple FM stays as
   an opt-in experiment (Hex does the same: off, a short budget, raw on failure). Smart Modes keep FM: they ask
   for a rewrite, and the fidelity bar of this study is not theirs.
3. **Default free polish: deterministic rules, French first.** Hesitation sounds, immediate stutters, sentence
   capitals, French typography, verbal punctuation (the prepass exists). Instant, cannot invent a word, and fixes
   what is still wrong with Nano's and Parakeet's output. Hex's rules are a model for the shape (filler phrases
   only between commas; corrections only with a same-kind word nearby). Run it in DictusApp before the App Group
   write, so no polish handoff is involved.
4. **Run-on dictations without punctuation** are the one case rules cannot fix. Measure how often they still come
   out of Parakeet and Nano before deciding anything; Nano punctuated the same clip (2 marks against 0) but not
   well.

### What each choice settles

| issue | effect of "LLM off by default, rules as the free polish" |
|---|---|
| [#141](https://github.com/getdictus/dictus-ios/issues/141) | **Answered.** The faithful free polish is rules, not an LLM: only rules met "no hallucinated content in 100 % of cases" here. Reshape it into the rules layer, or close it in favour of a new one |
| [#385](https://github.com/getdictus/dictus-ios/issues/385) | **Settled for the default path.** Rules cannot drop a word except a filler or a stutter. Stays open only for opt-in FM |
| [#521](https://github.com/getdictus/dictus-ios/issues/521) | **Settled for polish** (rules never add a terminal mark). The bench shows the final period now comes from the speech engine (17/20), so the question moves there |
| [#469](https://github.com/getdictus/dictus-ios/issues/469) | **Moot by default.** The target election only feeds an LLM prompt. Park with opt-in FM |
| [#474](https://github.com/getdictus/dictus-ios/issues/474) | **Parked.** Prompt work, only useful while an LLM runs; still relevant to Smart Modes |
| [#270](https://github.com/getdictus/dictus-ios/issues/270) | **Not settled.** Smart Modes still run on FM's 4,096-token window |
| [#455](https://github.com/getdictus/dictus-ios/issues/455) | **Not settled.** It is about FM refusals, which Smart Modes still meet |
| [#881](https://github.com/getdictus/dictus-ios/issues/881) | **Narrowed, not fixed.** With polish off and rules in DictusApp, a default dictation never waits on a polish handoff, but Smart Modes still do; the age check is still needed |

## Limits

- 20 inputs, one human speaker, French and English only. Counts like "3 of 20" are observations, not rates.
- The Mac's FM (macOS 27.0) may not be the model version on iOS 26.6 devices.
- Spontaneous dictations have no reference: "added" and "dropped" are against the raw, so a correct repair counts
  as a change.
- llama.cpp `b13122` was a build from the day of the bench. Qwen and Gemma got the FM prompt, written for FM; a
  prompt written for them could do better, and that was not tried.
- No iPhone was used. Section 2's iPhone figures are estimates.
- The harness (a Swift package on `DictusCore` plus a llama.cpp driver) and the transcripts were not committed:
  the corpus is private, and this branch is report only.
