# Should Cohere Nano become the recommended model? Raw tables (#1201 follow-up)

Study asked by Pierre on 2026-12-10. No app code changes; the report and recommendation are in the study's hand-off, this file holds the measurements.

## Setup

- **Machine:** Apple M4 Pro, macOS 27, Swift 6.4.2, 2026-12-10. Every figure below is **Mac**. Speed and memory say nothing about an iPhone.
- **Engines,** with `tools/stt-model-bench` at `99ba10a1` (develop, #1201 merged), release build:
  - **Nano:** `cohere-transcribe-2.0-nano-coreml/q8`, FluidAudio 0.18.6, capped-window recovery on. `nano` has the language forced; `nano-auto` uses Nano's own detection, which is what the app does in "Auto-detect".
  - **Parakeet v3:** FluidAudio 0.18.6. `parakeet-v3` is the first pass only, as in the #1201 bench. `parakeet-v3-retry` adds the app's drift retry (`DriftRetry.run`, #623), which every A14-or-later iPhone runs.
  - **Turbo:** `openai_whisper-large-v3-v20240930_turbo_632MB`, WhisperKit 0.18.0, the app's decoding options. `whisper-turbo` has the language forced. `-trim` adds the app's trailing-silence trim (#932), so **`whisper-turbo-trim` and `whisper-turbo-auto-trim` are the app-faithful rows**; `-auto` means language detection on.
  - **Nemotron 3.5:** language forced to `zh`, zh only.
- **Tool copy:** run from a scratch copy of the tool, not committed. It differs from the repo in four places:
  1. `scored` no longer filters to fr/en;
  2. a `whisper-turbo-auto` variant;
  3. the trailing-silence trim in `WhisperEngine`;
  4. the drift retry behind `parakeet-v3-retry`.

  No change to the repo's tool.
- **Corpus:**
  - [FLEURS](https://huggingface.co/datasets/google/fleurs), CC BY 4.0, revision `70bb2e84`, test split: the first 20 distinct sentences per language for fr, en, zh (`cmn_hans_cn`), ja, ar (`ar_eg`), ko and vi. That is 140 clips, 27.0 min. The zh/ja/ar clips are proposed for dictus-test-voices in getdictus/dictus-test-voices#2.
  - The 4 `pierre/fr` readings of dictus-test-voices, real microphone, 4.5 min.
  - #1201's 56 French clips (`elevenlabs/fr`, `pierre/fr`, `pierre/a-verifier/fr`) for the drift check.
- **Scoring:**
  - The `tokens`/`align` of `tools/closing-phrase-bench/score.py`: lowercase, punctuation stripped, numbers not normalised.
  - zh and ja scored per character (CER).
  - Arabic: diacritics removed, and alef forms (أ إ آ ٱ) and ى folded, on both sides.
  - Pooled over the clips of a set (errors / reference tokens), from the warm pass.
- **Privacy:** no transcript is reproduced here.

## 1. Pooled error rate per set

| Set | metric | clips | nano | nano-auto | parakeet-v3 | parakeet-v3-retry | whisper-turbo | whisper-turbo-trim | whisper-turbo-auto-trim | nemotron |
|---|---|---|---|---|---|---|---|---|---|---|
| fr real mic (pierre/fr, 4 readings) | WER | 4 | 4.3 % (28/646) | — | 12.8 % (83/646) | 8.2 % (53/646) | 8.2 % (53/646) | 7.0 % (45/646) | — | — |
| ar FLEURS | WER | 20 | 4.1 % (17/411) | 4.1 % (17/411) | — | — | 10.0 % (41/411) | 9.2 % (38/411) | 9.5 % (39/411) | — |
| en FLEURS | WER | 20 | 5.7 % (25/438) | — | 5.5 % (24/438) | 5.5 % (24/438) | 5.7 % (25/438) | 5.7 % (25/438) | — | — |
| fr FLEURS | WER | 20 | 6.8 % (40/589) | — | 7.5 % (44/589) | 7.0 % (41/589) | 8.8 % (52/589) | 8.5 % (50/589) | — | — |
| ja FLEURS | CER | 20 | 3.6 % (36/989) | 3.6 % (36/989) | — | — | 5.6 % (55/989) | 5.6 % (55/989) | 6.1 % (60/989) | — |
| ko FLEURS | WER | 20 | 10.4 % (31/297) | 10.4 % (31/297) | — | — | 11.8 % (35/297) | 11.8 % (35/297) | 11.8 % (35/297) | — |
| vi FLEURS | WER | 20 | 4.5 % (26/582) | 4.6 % (27/582) | — | — | 17.4 % (101/582) | 14.8 % (86/582) | 15.1 % (88/582) | — |
| zh FLEURS | CER | 20 | 6.5 % (41/630) | 6.5 % (41/630) | — | — | 8.4 % (53/630) | 6.7 % (42/630) | 8.7 % (55/630) | 15.7 % (99/630) |

Notes:

- **`whisper-turbo` without the trim** adds closing phrases on silence ("谢谢大家", "شكرا", "Cảm ơn các bạn đã theo dõi…"). The app trims that silence, which is why the `-trim` rows are the ones to compare.
- **Turbo returns nothing on `vi-18`** (100 % of that clip) with or without the trim. That single clip is about a third of Turbo's vi errors.
- **`nano-auto`** has the same error count as the forced language on every set, within one token (vi: 27 against 26).

## 2. #1201's French clips: does Parakeet's drift retry close the gap?

| Clip | WER nano | WER parakeet-v3 | WER parakeet-v3-retry |
|---|---|---|---|
| `elevenlabs/fr/fr-01-spoken-punctuation.wav` | 20.0 % | 20.0 % | 20.0 % |
| `elevenlabs/fr/fr-02-appointment-numbers.wav` | 23.1 % | 23.1 % | 23.1 % |
| `elevenlabs/fr/fr-03-shopping.wav` | 0.0 % | 0.0 % | 0.0 % |
| `elevenlabs/fr/fr-04-question-mark.wav` | 15.4 % | 0.0 % | 0.0 % |
| `elevenlabs/fr/fr-long-01-workday-sync-fix.wav` | 1.8 % | 76.8 % | 75.9 % |
| `pierre/fr/fr-01-reading-text-bloc1.wav` | 5.6 % | 24.3 % | 10.3 % |
| `pierre/fr/fr-02-reading-wikipedia-swift-part1.wav` | 0.6 % | 4.2 % | 6.0 % |
| `pierre/fr/fr-03-reading-wikipedia-swift-part2.wav` | 8.5 % | 13.5 % | 11.3 % |
| `pierre/fr/fr-04-reading-wikipedia-swift-part3.wav` | 2.4 % | 4.1 % | 4.1 % |
| **pooled** | **4.2 %** (39/924) | **28.5 %** (263/924) | **25.0 %** (231/924) |

| Drift clip (#1201) | English words nano | parakeet-v3 | parakeet-v3-retry |
|---|---|---|---|
| `elevenlabs/fr/fr-long-01-workday-sync-fix.wav` | 1 | 63 | 58 |
| `pierre/fr/fr-01-reading-text-bloc1.wav` | 2 | 8 | 3 |
| `pierre/fr/fr-03-reading-wikipedia-swift-part2.wav` | 0 | 5 | 2 |
| `pierre/fr/fr-06-streaming-model-notes.wav` | 0 | 24 | 1 |
| `pierre/fr/fr-23-seo-kit-agent.wav` | 1 | 5 | 1 |
| `pierre/fr/fr-24-seo-kit-agent-followup.wav` | 0 | 7 | 0 |
| `pierre/fr/fr-30-android-onboarding-bug.wav` | 1 | 5 | 1 |
| `pierre/fr/fr-37-issue-triage-bot.wav` | 1 | 9 | 2 |
| `pierre/fr/fr-41-competitor-keyboard-test.wav` | 0 | 11 | 0 |
| `pierre/fr/fr-42-two-priorities.wav` | 1 | 17 | 2 |

English words over all 56 clips: {'tvfr-nano': 23, 'tvfr-parakeet-v3': 178, 'tvfr-parakeet-v3-retry': 90}

The retry halves Parakeet's English intrusions (178 → 90) but does not reach Nano (23). It does nothing for the long code-switched TTS clip (75.9 %).

## 3. Mac speed and memory

| Engine | Warm speed (× real time) | Process peak footprint (MB) | Download (MB) |
|---|---|---|---|
| nano | 46 | 175 | 530 |
| nano-auto | 43 | 144 | 530 |
| parakeet-v3 | 153 | 74 | 483 |
| parakeet-v3-retry | 86 | 64 | 483 |
| whisper-turbo-trim | 15 | 389 | 646 |
| whisper-turbo-auto-trim | 14 | 235 | 646 |
| nemotron | 85 | 90 | 665 |

On a Mac the weights the Neural Engine holds are not in the process footprint, so these memory figures understate an iPhone's. The first-load times on the Mac include the download and are not reported.

## 4. Recommendation by device: current rule and proposed rule

Proposed rule:

1. Before A14: Parakeet, unchanged.
2. A language Nano covers (`CohereNanoLanguage.supportedCodes`) on a device inside Nano's gate (A15 or later, 6 GB or more): **Nano**.
3. Otherwise, today's rule.

The proposal applies only once Nano leaves Experiments.

| iPhone | Chip | RAM | fr/en/de/es/it/pt/nl/pl/el: now → proposed | zh/ja/ko/vi/ar: now → proposed | Other Parakeet languages (ru, uk, sv…) |
|---|---|---|---|---|---|
| XS, XS Max / XR | A12 | 4 / 3 GB | Parakeet → Parakeet | Parakeet → Parakeet | Parakeet |
| 11, 11 Pro, 11 Pro Max / SE 2 | A13 | 4 / 3 GB | Parakeet → Parakeet | Parakeet → Parakeet | Parakeet |
| 12 mini, 12 | A14 | 4 GB | Small → Small | Small → Small | Small |
| 12 Pro, 12 Pro Max | A14 | 6 GB | Parakeet → Parakeet | Small → Small | Parakeet |
| 13 mini, 13, SE 3 | A15 | 4 GB | Parakeet → Parakeet | Small → Small | Parakeet |
| 13 Pro, 13 Pro Max, 14, 14 Plus | A15 | 6 GB | Parakeet → **Nano** | Turbo → **Nano** | Parakeet |
| 14 Pro, 14 Pro Max, 15, 15 Plus | A16 | 6 GB | Parakeet → **Nano** | Turbo → **Nano** | Parakeet |
| 15 Pro, 15 Pro Max | A17 Pro | 8 GB | Parakeet → **Nano** | Turbo → **Nano** | Parakeet |
| 16, 16 Plus, 16 Pro, 16 Pro Max, 16e | A18 / A18 Pro | 8 GB | Parakeet → **Nano** | Turbo → **Nano** | Parakeet |
| 17, 17 Pro, 17 Pro Max, Air | A19 / A19 Pro | 8 / 12 GB | Parakeet → **Nano** | Turbo → **Nano** | Parakeet |

RAM is the marketed figure, which `DeviceCapabilities` reads by rounding up. A15 or later is hardware family 14 or above. iPads follow the same predicates.

## 5. Per-clip rates (%)

`—` means not run on that clip (Parakeet: fr/en only; Nemotron: zh only; the auto runs: zh/ja/ar/ko/vi).

| Clip | Length | metric | nano | nano-auto | parakeet-v3 | parakeet-v3-retry | whisper-turbo | whisper-turbo-trim | whisper-turbo-auto-trim | nemotron |
|---|---|---|---|---|---|---|---|---|---|---|
| `fleurs/fr/fr-01-fleurs-1987.wav` | 10.2 s | WER | 0.0 | — | 0.0 | 0.0 | 0.0 | 0.0 | — | — |
| `fleurs/fr/fr-02-fleurs-1690.wav` | 23.4 s | WER | 0.0 | — | 0.0 | 0.0 | 1.8 | 3.5 | — | — |
| `fleurs/fr/fr-03-fleurs-1857.wav` | 8.3 s | WER | 24.0 | — | 20.0 | 20.0 | 16.0 | 16.0 | — | — |
| `fleurs/fr/fr-04-fleurs-1913.wav` | 10.2 s | WER | 11.5 | — | 11.5 | 11.5 | 26.9 | 26.9 | — | — |
| `fleurs/fr/fr-05-fleurs-2004.wav` | 8.3 s | WER | 8.0 | — | 8.0 | 8.0 | 16.0 | 16.0 | — | — |
| `fleurs/fr/fr-06-fleurs-1853.wav` | 7.2 s | WER | 5.6 | — | 11.1 | 11.1 | 11.1 | 11.1 | — | — |
| `fleurs/fr/fr-07-fleurs-1929.wav` | 8.4 s | WER | 0.0 | — | 7.7 | 7.7 | 11.5 | 11.5 | — | — |
| `fleurs/fr/fr-08-fleurs-1980.wav` | 11.6 s | WER | 29.2 | — | 29.2 | 29.2 | 33.3 | 29.2 | — | — |
| `fleurs/fr/fr-09-fleurs-1696.wav` | 7.7 s | WER | 0.0 | — | 0.0 | 0.0 | 0.0 | 0.0 | — | — |
| `fleurs/fr/fr-10-fleurs-1729.wav` | 14.8 s | WER | 0.0 | — | 4.4 | 4.4 | 6.7 | 6.7 | — | — |
| `fleurs/fr/fr-11-fleurs-1685.wav` | 8.1 s | WER | 3.2 | — | 9.7 | 6.5 | 3.2 | 3.2 | — | — |
| `fleurs/fr/fr-12-fleurs-1940.wav` | 14.4 s | WER | 5.9 | — | 5.9 | 5.9 | 5.9 | 5.9 | — | — |
| `fleurs/fr/fr-13-fleurs-1805.wav` | 10.2 s | WER | 17.6 | — | 23.5 | 23.5 | 17.6 | 17.6 | — | — |
| `fleurs/fr/fr-14-fleurs-1855.wav` | 11.6 s | WER | 11.4 | — | 8.6 | 8.6 | 17.1 | 17.1 | — | — |
| `fleurs/fr/fr-15-fleurs-1724.wav` | 10.7 s | WER | 26.3 | — | 5.3 | 5.3 | 5.3 | 5.3 | — | — |
| `fleurs/fr/fr-16-fleurs-1843.wav` | 13.7 s | WER | 8.3 | — | 4.2 | 4.2 | 4.2 | 4.2 | — | — |
| `fleurs/fr/fr-17-fleurs-1937.wav` | 27.6 s | WER | 3.1 | — | 4.6 | 1.5 | 3.1 | 1.5 | — | — |
| `fleurs/fr/fr-18-fleurs-1912.wav` | 7.8 s | WER | 4.2 | — | 4.2 | 4.2 | 4.2 | 4.2 | — | — |
| `fleurs/fr/fr-19-fleurs-1882.wav` | 14.3 s | WER | 3.3 | — | 10.0 | 10.0 | 10.0 | 6.7 | — | — |
| `fleurs/fr/fr-20-fleurs-1742.wav` | 10.1 s | WER | 0.0 | — | 0.0 | 0.0 | 0.0 | 0.0 | — | — |
| `fleurs/en/en-01-fleurs-1904.wav` | 10.6 s | WER | 5.3 | — | 36.8 | 36.8 | 5.3 | 5.3 | — | — |
| `fleurs/en/en-02-fleurs-1675.wav` | 8.8 s | WER | 9.5 | — | 4.8 | 4.8 | 9.5 | 9.5 | — | — |
| `fleurs/en/en-03-fleurs-1950.wav` | 11.5 s | WER | 6.1 | — | 0.0 | 0.0 | 6.1 | 6.1 | — | — |
| `fleurs/en/en-04-fleurs-1728.wav` | 5.8 s | WER | 6.7 | — | 6.7 | 6.7 | 6.7 | 6.7 | — | — |
| `fleurs/en/en-05-fleurs-1972.wav` | 4.3 s | WER | 0.0 | — | 0.0 | 0.0 | 0.0 | 0.0 | — | — |
| `fleurs/en/en-06-fleurs-1938.wav` | 11.4 s | WER | 0.0 | — | 0.0 | 0.0 | 0.0 | 0.0 | — | — |
| `fleurs/en/en-07-fleurs-1876.wav` | 10.8 s | WER | 6.2 | — | 6.2 | 6.2 | 0.0 | 0.0 | — | — |
| `fleurs/en/en-08-fleurs-1914.wav` | 7.0 s | WER | 6.2 | — | 0.0 | 0.0 | 6.2 | 6.2 | — | — |
| `fleurs/en/en-09-fleurs-1846.wav` | 11.0 s | WER | 18.2 | — | 18.2 | 18.2 | 18.2 | 18.2 | — | — |
| `fleurs/en/en-10-fleurs-1806.wav` | 9.9 s | WER | 0.0 | — | 0.0 | 0.0 | 0.0 | 0.0 | — | — |
| `fleurs/en/en-11-fleurs-1776.wav` | 4.8 s | WER | 20.0 | — | 13.3 | 13.3 | 20.0 | 20.0 | — | — |
| `fleurs/en/en-12-fleurs-1729.wav` | 11.3 s | WER | 5.3 | — | 2.6 | 2.6 | 5.3 | 5.3 | — | — |
| `fleurs/en/en-13-fleurs-1855.wav` | 10.9 s | WER | 10.3 | — | 0.0 | 0.0 | 3.4 | 3.4 | — | — |
| `fleurs/en/en-14-fleurs-1919.wav` | 11.3 s | WER | 9.1 | — | 9.1 | 9.1 | 13.6 | 13.6 | — | — |
| `fleurs/en/en-15-fleurs-1802.wav` | 5.7 s | WER | 0.0 | — | 0.0 | 0.0 | 0.0 | 0.0 | — | — |
| `fleurs/en/en-16-fleurs-1711.wav` | 15.6 s | WER | 0.0 | — | 2.9 | 2.9 | 2.9 | 2.9 | — | — |
| `fleurs/en/en-17-fleurs-1685.wav` | 13.9 s | WER | 0.0 | — | 7.1 | 7.1 | 0.0 | 0.0 | — | — |
| `fleurs/en/en-18-fleurs-1992.wav` | 8.6 s | WER | 10.5 | — | 5.3 | 5.3 | 10.5 | 10.5 | — | — |
| `fleurs/en/en-19-fleurs-2005.wav` | 5.4 s | WER | 0.0 | — | 0.0 | 0.0 | 0.0 | 0.0 | — | — |
| `fleurs/en/en-20-fleurs-1982.wav` | 10.1 s | WER | 5.6 | — | 5.6 | 5.6 | 11.1 | 11.1 | — | — |
| `fleurs/zh/zh-01-fleurs-1906.wav` | 10.4 s | CER | 8.7 | 8.7 | — | — | 0.0 | 0.0 | 0.0 | 4.3 |
| `fleurs/zh/zh-02-fleurs-2006.wav` | 8.3 s | CER | 4.8 | 4.8 | — | — | 14.3 | 4.8 | 4.8 | 9.5 |
| `fleurs/zh/zh-03-fleurs-1883.wav` | 13.9 s | CER | 3.3 | 3.3 | — | — | 3.3 | 3.3 | 30.0 | 23.3 |
| `fleurs/zh/zh-04-fleurs-1852.wav` | 15.4 s | CER | 5.3 | 5.3 | — | — | 6.7 | 6.7 | 6.7 | 5.3 |
| `fleurs/zh/zh-05-fleurs-1734.wav` | 12.9 s | CER | 0.0 | 0.0 | — | — | 0.0 | 0.0 | 0.0 | 3.2 |
| `fleurs/zh/zh-06-fleurs-1890.wav` | 13.7 s | CER | 13.8 | 13.8 | — | — | 3.4 | 3.4 | 10.3 | 24.1 |
| `fleurs/zh/zh-07-fleurs-1721.wav` | 15.2 s | CER | 0.0 | 0.0 | — | — | 10.7 | 3.6 | 3.6 | 39.3 |
| `fleurs/zh/zh-08-fleurs-1869.wav` | 15.5 s | CER | 17.8 | 17.8 | — | — | 26.7 | 20.0 | 20.0 | 35.6 |
| `fleurs/zh/zh-09-fleurs-1805.wav` | 7.6 s | CER | 13.0 | 13.0 | — | — | 17.4 | 17.4 | 17.4 | 26.1 |
| `fleurs/zh/zh-10-fleurs-1965.wav` | 6.8 s | CER | 3.4 | 3.4 | — | — | 0.0 | 0.0 | 0.0 | 6.9 |
| `fleurs/zh/zh-11-fleurs-1903.wav` | 7.3 s | CER | 0.0 | 0.0 | — | — | 0.0 | 0.0 | 0.0 | 2.6 |
| `fleurs/zh/zh-12-fleurs-1953.wav` | 5.0 s | CER | 5.9 | 5.9 | — | — | 0.0 | 0.0 | 0.0 | 11.8 |
| `fleurs/zh/zh-13-fleurs-1830.wav` | 6.4 s | CER | 7.7 | 7.7 | — | — | 7.7 | 7.7 | 7.7 | 19.2 |
| `fleurs/zh/zh-14-fleurs-1910.wav` | 5.1 s | CER | 11.1 | 11.1 | — | — | 11.1 | 11.1 | 11.1 | 27.8 |
| `fleurs/zh/zh-15-fleurs-1902.wav` | 7.0 s | CER | 4.0 | 4.0 | — | — | 0.0 | 0.0 | 0.0 | 12.0 |
| `fleurs/zh/zh-16-fleurs-1874.wav` | 18.4 s | CER | 10.4 | 10.4 | — | — | 12.5 | 12.5 | 14.6 | 14.6 |
| `fleurs/zh/zh-17-fleurs-1763.wav` | 15.0 s | CER | 3.0 | 3.0 | — | — | 12.1 | 6.1 | 9.1 | 24.2 |
| `fleurs/zh/zh-18-fleurs-1837.wav` | 14.0 s | CER | 0.0 | 0.0 | — | — | 15.0 | 10.0 | 12.5 | 5.0 |
| `fleurs/zh/zh-19-fleurs-1905.wav` | 7.6 s | CER | 12.9 | 12.9 | — | — | 12.9 | 12.9 | 12.9 | 29.0 |
| `fleurs/zh/zh-20-fleurs-1772.wav` | 9.2 s | CER | 5.0 | 5.0 | — | — | 0.0 | 0.0 | 0.0 | 0.0 |
| `fleurs/ja/ja-01-fleurs-1828.wav` | 10.4 s | CER | 0.0 | 0.0 | — | — | 0.0 | 0.0 | 0.0 | — |
| `fleurs/ja/ja-02-fleurs-1834.wav` | 14.2 s | CER | 0.0 | 0.0 | — | — | 0.0 | 0.0 | 0.0 | — |
| `fleurs/ja/ja-03-fleurs-1813.wav` | 12.8 s | CER | 12.7 | 12.7 | — | — | 14.1 | 14.1 | 18.3 | — |
| `fleurs/ja/ja-04-fleurs-1869.wav` | 12.5 s | CER | 12.7 | 12.7 | — | — | 10.9 | 7.3 | 10.9 | — |
| `fleurs/ja/ja-05-fleurs-1744.wav` | 12.1 s | CER | 12.5 | 12.5 | — | — | 12.5 | 12.5 | 12.5 | — |
| `fleurs/ja/ja-06-fleurs-1731.wav` | 7.0 s | CER | 0.0 | 0.0 | — | — | 4.8 | 4.8 | 4.8 | — |
| `fleurs/ja/ja-07-fleurs-1910.wav` | 8.9 s | CER | 6.7 | 6.7 | — | — | 10.0 | 10.0 | 10.0 | — |
| `fleurs/ja/ja-08-fleurs-1771.wav` | 13.0 s | CER | 0.0 | 0.0 | — | — | 3.1 | 3.1 | 3.1 | — |
| `fleurs/ja/ja-09-fleurs-1764.wav` | 9.5 s | CER | 2.6 | 2.6 | — | — | 2.6 | 2.6 | 2.6 | — |
| `fleurs/ja/ja-10-fleurs-2003.wav` | 9.7 s | CER | 10.5 | 10.5 | — | — | 10.5 | 10.5 | 10.5 | — |
| `fleurs/ja/ja-11-fleurs-1980.wav` | 11.9 s | CER | 0.0 | 0.0 | — | — | 4.3 | 0.0 | 4.3 | — |
| `fleurs/ja/ja-12-fleurs-1822.wav` | 14.0 s | CER | 4.5 | 4.5 | — | — | 4.5 | 4.5 | 4.5 | — |
| `fleurs/ja/ja-13-fleurs-1837.wav` | 15.1 s | CER | 0.0 | 0.0 | — | — | 0.0 | 0.0 | 0.0 | — |
| `fleurs/ja/ja-14-fleurs-1736.wav` | 10.1 s | CER | 0.0 | 0.0 | — | — | 0.0 | 0.0 | 0.0 | — |
| `fleurs/ja/ja-15-fleurs-1942.wav` | 18.3 s | CER | 1.8 | 1.8 | — | — | 3.6 | 7.3 | 3.6 | — |
| `fleurs/ja/ja-16-fleurs-1733.wav` | 18.6 s | CER | 0.0 | 0.0 | — | — | 0.0 | 2.4 | 2.4 | — |
| `fleurs/ja/ja-17-fleurs-1916.wav` | 18.3 s | CER | 0.0 | 0.0 | — | — | 17.7 | 17.7 | 17.7 | — |
| `fleurs/ja/ja-18-fleurs-1701.wav` | 11.9 s | CER | 2.3 | 2.3 | — | — | 6.8 | 6.8 | 6.8 | — |
| `fleurs/ja/ja-19-fleurs-1848.wav` | 12.4 s | CER | 1.9 | 1.9 | — | — | 1.9 | 1.9 | 1.9 | — |
| `fleurs/ja/ja-20-fleurs-1775.wav` | 11.8 s | CER | 6.1 | 6.1 | — | — | 4.1 | 4.1 | 4.1 | — |
| `fleurs/ar/ar-01-fleurs-1993.wav` | 8.2 s | WER | 0.0 | 0.0 | — | — | 13.3 | 13.3 | 13.3 | — |
| `fleurs/ar/ar-02-fleurs-1730.wav` | 14.2 s | WER | 26.7 | 26.7 | — | — | 23.3 | 23.3 | 23.3 | — |
| `fleurs/ar/ar-03-fleurs-1995.wav` | 16.0 s | WER | 0.0 | 0.0 | — | — | 8.3 | 8.3 | 12.5 | — |
| `fleurs/ar/ar-04-fleurs-1942.wav` | 10.7 s | WER | 0.0 | 0.0 | — | — | 0.0 | 0.0 | 0.0 | — |
| `fleurs/ar/ar-05-fleurs-1740.wav` | 8.3 s | WER | 0.0 | 0.0 | — | — | 8.3 | 8.3 | 8.3 | — |
| `fleurs/ar/ar-06-fleurs-1771.wav` | 14.8 s | WER | 0.0 | 0.0 | — | — | 0.0 | 0.0 | 0.0 | — |
| `fleurs/ar/ar-07-fleurs-1976.wav` | 12.5 s | WER | 23.5 | 23.5 | — | — | 41.2 | 41.2 | 41.2 | — |
| `fleurs/ar/ar-08-fleurs-1795.wav` | 23.8 s | WER | 5.6 | 5.6 | — | — | 11.1 | 8.3 | 8.3 | — |
| `fleurs/ar/ar-09-fleurs-1947.wav` | 6.4 s | WER | 7.7 | 7.7 | — | — | 23.1 | 23.1 | 23.1 | — |
| `fleurs/ar/ar-10-fleurs-1680.wav` | 10.9 s | WER | 0.0 | 0.0 | — | — | 13.6 | 13.6 | 13.6 | — |
| `fleurs/ar/ar-11-fleurs-2000.wav` | 11.8 s | WER | 0.0 | 0.0 | — | — | 3.7 | 3.7 | 3.7 | — |
| `fleurs/ar/ar-12-fleurs-1714.wav` | 11.4 s | WER | 0.0 | 0.0 | — | — | 9.5 | 4.8 | 4.8 | — |
| `fleurs/ar/ar-13-fleurs-1667.wav` | 12.2 s | WER | 0.0 | 0.0 | — | — | 14.3 | 9.5 | 9.5 | — |
| `fleurs/ar/ar-14-fleurs-1778.wav` | 6.0 s | WER | 0.0 | 0.0 | — | — | 10.0 | 10.0 | 10.0 | — |
| `fleurs/ar/ar-15-fleurs-1934.wav` | 11.6 s | WER | 0.0 | 0.0 | — | — | 0.0 | 0.0 | 0.0 | — |
| `fleurs/ar/ar-16-fleurs-1973.wav` | 18.5 s | WER | 0.0 | 0.0 | — | — | 0.0 | 0.0 | 0.0 | — |
| `fleurs/ar/ar-17-fleurs-1833.wav` | 10.4 s | WER | 0.0 | 0.0 | — | — | 0.0 | 0.0 | 0.0 | — |
| `fleurs/ar/ar-18-fleurs-1703.wav` | 7.4 s | WER | 7.7 | 7.7 | — | — | 7.7 | 7.7 | 7.7 | — |
| `fleurs/ar/ar-19-fleurs-1688.wav` | 11.2 s | WER | 3.8 | 3.8 | — | — | 15.4 | 15.4 | 15.4 | — |
| `fleurs/ar/ar-20-fleurs-1791.wav` | 7.1 s | WER | 0.0 | 0.0 | — | — | 0.0 | 0.0 | 0.0 | — |
| `fleurs/ko/ko-01-fleurs-1883.wav` | 12.5 s | WER | 28.6 | 28.6 | — | — | 14.3 | 14.3 | 14.3 | — |
| `fleurs/ko/ko-02-fleurs-1929.wav` | 10.8 s | WER | 20.0 | 20.0 | — | — | 40.0 | 40.0 | 40.0 | — |
| `fleurs/ko/ko-03-fleurs-1701.wav` | 8.9 s | WER | 27.3 | 27.3 | — | — | 27.3 | 27.3 | 27.3 | — |
| `fleurs/ko/ko-04-fleurs-2000.wav` | 12.5 s | WER | 0.0 | 0.0 | — | — | 0.0 | 0.0 | 0.0 | — |
| `fleurs/ko/ko-05-fleurs-1801.wav` | 12.1 s | WER | 13.3 | 13.3 | — | — | 13.3 | 13.3 | 13.3 | — |
| `fleurs/ko/ko-06-fleurs-1662.wav` | 9.9 s | WER | 13.3 | 13.3 | — | — | 26.7 | 13.3 | 13.3 | — |
| `fleurs/ko/ko-07-fleurs-1705.wav` | 13.6 s | WER | 23.1 | 23.1 | — | — | 15.4 | 15.4 | 15.4 | — |
| `fleurs/ko/ko-08-fleurs-1959.wav` | 7.0 s | WER | 0.0 | 0.0 | — | — | 0.0 | 0.0 | 0.0 | — |
| `fleurs/ko/ko-09-fleurs-1715.wav` | 18.9 s | WER | 4.3 | 4.3 | — | — | 13.0 | 13.0 | 13.0 | — |
| `fleurs/ko/ko-10-fleurs-1907.wav` | 4.8 s | WER | 0.0 | 0.0 | — | — | 0.0 | 0.0 | 0.0 | — |
| `fleurs/ko/ko-11-fleurs-1850.wav` | 17.7 s | WER | 0.0 | 0.0 | — | — | 5.9 | 5.9 | 5.9 | — |
| `fleurs/ko/ko-12-fleurs-1702.wav` | 12.5 s | WER | 14.3 | 14.3 | — | — | 14.3 | 14.3 | 14.3 | — |
| `fleurs/ko/ko-13-fleurs-1826.wav` | 8.8 s | WER | 25.0 | 25.0 | — | — | 25.0 | 25.0 | 25.0 | — |
| `fleurs/ko/ko-14-fleurs-1743.wav` | 22.4 s | WER | 6.9 | 6.9 | — | — | 13.8 | 13.8 | 13.8 | — |
| `fleurs/ko/ko-15-fleurs-1993.wav` | 13.6 s | WER | 18.2 | 18.2 | — | — | 0.0 | 0.0 | 0.0 | — |
| `fleurs/ko/ko-16-fleurs-1829.wav` | 11.2 s | WER | 0.0 | 0.0 | — | — | 0.0 | 0.0 | 0.0 | — |
| `fleurs/ko/ko-17-fleurs-1992.wav` | 13.3 s | WER | 30.8 | 30.8 | — | — | 23.1 | 23.1 | 23.1 | — |
| `fleurs/ko/ko-18-fleurs-1742.wav` | 10.3 s | WER | 0.0 | 0.0 | — | — | 0.0 | 15.4 | 15.4 | — |
| `fleurs/ko/ko-19-fleurs-1849.wav` | 13.3 s | WER | 0.0 | 0.0 | — | — | 0.0 | 0.0 | 0.0 | — |
| `fleurs/ko/ko-20-fleurs-1709.wav` | 9.4 s | WER | 0.0 | 0.0 | — | — | 0.0 | 0.0 | 0.0 | — |
| `fleurs/vi/vi-01-fleurs-1886.wav` | 11.3 s | WER | 0.0 | 0.0 | — | — | 0.0 | 0.0 | 0.0 | — |
| `fleurs/vi/vi-02-fleurs-1978.wav` | 7.3 s | WER | 6.2 | 6.2 | — | — | 12.5 | 12.5 | 12.5 | — |
| `fleurs/vi/vi-03-fleurs-1738.wav` | 10.0 s | WER | 8.0 | 8.0 | — | — | 12.0 | 12.0 | 12.0 | — |
| `fleurs/vi/vi-04-fleurs-1764.wav` | 11.2 s | WER | 0.0 | 0.0 | — | — | 0.0 | 0.0 | 0.0 | — |
| `fleurs/vi/vi-05-fleurs-1689.wav` | 14.9 s | WER | 0.0 | 0.0 | — | — | 8.1 | 8.1 | 8.1 | — |
| `fleurs/vi/vi-06-fleurs-1675.wav` | 10.0 s | WER | 8.3 | 8.3 | — | — | 16.7 | 16.7 | 16.7 | — |
| `fleurs/vi/vi-07-fleurs-1715.wav` | 22.6 s | WER | 5.8 | 5.8 | — | — | 9.6 | 9.6 | 9.6 | — |
| `fleurs/vi/vi-08-fleurs-2006.wav` | 8.4 s | WER | 0.0 | 0.0 | — | — | 4.3 | 4.3 | 4.3 | — |
| `fleurs/vi/vi-09-fleurs-1665.wav` | 13.7 s | WER | 10.7 | 14.3 | — | — | 28.6 | 28.6 | 28.6 | — |
| `fleurs/vi/vi-10-fleurs-1819.wav` | 16.4 s | WER | 7.0 | 7.0 | — | — | 11.6 | 11.6 | 11.6 | — |
| `fleurs/vi/vi-11-fleurs-1787.wav` | 9.3 s | WER | 3.7 | 3.7 | — | — | 22.2 | 11.1 | 18.5 | — |
| `fleurs/vi/vi-12-fleurs-1884.wav` | 10.0 s | WER | 7.1 | 7.1 | — | — | 3.6 | 3.6 | 3.6 | — |
| `fleurs/vi/vi-13-fleurs-1792.wav` | 11.5 s | WER | 4.3 | 4.3 | — | — | 13.0 | 8.7 | 8.7 | — |
| `fleurs/vi/vi-14-fleurs-1828.wav` | 10.7 s | WER | 0.0 | 0.0 | — | — | 3.8 | 3.8 | 3.8 | — |
| `fleurs/vi/vi-15-fleurs-1938.wav` | 13.9 s | WER | 0.0 | 0.0 | — | — | 0.0 | 0.0 | 0.0 | — |
| `fleurs/vi/vi-16-fleurs-1693.wav` | 12.3 s | WER | 6.9 | 6.9 | — | — | 6.9 | 6.9 | 6.9 | — |
| `fleurs/vi/vi-17-fleurs-1957.wav` | 6.6 s | WER | 0.0 | 0.0 | — | — | 82.4 | 17.6 | 17.6 | — |
| `fleurs/vi/vi-18-fleurs-1722.wav` | 11.5 s | WER | 3.4 | 3.4 | — | — | 100.0 | 100.0 | 100.0 | — |
| `fleurs/vi/vi-19-fleurs-1843.wav` | 15.3 s | WER | 7.7 | 7.7 | — | — | 15.4 | 15.4 | 15.4 | — |
| `fleurs/vi/vi-20-fleurs-1933.wav` | 12.2 s | WER | 6.1 | 6.1 | — | — | 24.2 | 24.2 | 24.2 | — |
| `pierre/fr/fr-01-reading-text-bloc1.wav` | 85.2 s | WER | 5.6 | — | 24.3 | 10.3 | 7.5 | 11.2 | — | — |
| `pierre/fr/fr-02-reading-wikipedia-swift-part1.wav` | 61.3 s | WER | 0.6 | — | 4.2 | 6.0 | 3.0 | 3.0 | — | — |
| `pierre/fr/fr-03-reading-wikipedia-swift-part2.wav` | 67.5 s | WER | 8.5 | — | 13.5 | 11.3 | 20.6 | 9.2 | — | — |
| `pierre/fr/fr-04-reading-wikipedia-swift-part3.wav` | 58.2 s | WER | 2.4 | — | 4.1 | 4.1 | 2.4 | 2.4 | — | — |

## 6. iPhone test kit ("the Mac plays, the iPhone listens")

In `iphone-plan/`:

- `play.sh`: plays a playlist one clip per keypress, with a chime when to stop the dictation.
- `playlist-{fr,zh,ja,ar}.txt`
- `notes_to_rows.py`: turns the dictated Apple Notes note and the app's exported log into bench rows.
- `score_multi.py`: WER/CER per engine and language, with the same normalisation as above.

The step-by-step plan is in the study's hand-off.

## 7. Addendum (2026-12-10): de, es, it, pt, nl, pl, el

The European languages both Nano and Parakeet cover, left unmeasured above. Same Mac, same tool copy (`scored` unfiltered, the app's drift retry behind `parakeet-v3-retry`), FluidAudio 0.18.6, warm pass, same scoring (no Arabic or CJK rule applies here).

- **Corpus:** FLEURS revision `70bb2e84`, test split, the first 20 distinct sentences of `de_de`, `es_419`, `it_it`, `pt_br`, `nl_nl`, `pl_pl`, `el_gr`. 140 clips, 27.5 min. Not added to dictus-test-voices.

| FLEURS | clips | nano | parakeet-v3 | parakeet-v3-retry (app) |
|---|---|---|---|---|
| de | 20 | **3.3 %** (15/450) | 4.0 % (18/450) | 4.0 % (18/450) |
| es | 20 | 2.5 % (12/479) | **2.1 %** (10/479) | **2.1 %** (10/479) |
| it | 20 | 3.1 % (15/490) | **2.9 %** (14/490) | **2.9 %** (14/490) |
| pt | 20 | **3.5 %** (19/545) | 4.8 % (26/545) | 4.8 % (26/545) |
| nl | 20 | **5.9 %** (26/442) | 8.4 % (37/442) | 8.4 % (37/442) |
| pl | 20 | **5.8 %** (19/325) | 8.9 % (29/325) | 8.9 % (29/325) |
| el | 20 | **7.1 %** (35/495) | 33.7 % (167/495) | 34.5 % (171/495) |
| pooled | 140 | **4.4 %** (141/3226) | 9.3 % (301/3226) | 9.5 % (305/3226) |

- **es and it:** a tie. Nano is 2 and 1 errors behind, within the noise of 20 clips.
- **Greek:** Parakeet's output stays in Greek script (16 Latin letters in 20 clips), so this is not the drift #623 retries. It drops word endings, final `-ς` above all ("όλου του άντρε" for "όλους τους άνδρες"). The retry does not fix it, and is 4 tokens worse.
- **The retry:** it fired on 20 of 140 decodes and changed nothing in de, es, it, pt, nl or pl.
- **Mac speed (× real time):** nano 43, parakeet-v3 167, parakeet-v3-retry 114.

## 8. Addendum (2026-12-10): real voice against ElevenLabs on the same 30 sentences

30 FLEURS sentences (10 each zh, ja, ar, 8 to 18 s in the real voice) read by ElevenLabs `eleven_multilingual_v2`, one take, one male voice per language (Zen, Goriasu, Faris), generated by Titus. Clips proposed in getdictus/dictus-test-voices#3. Each sentence is scored twice, on its `fleurs/` real-voice clip and on the synthetic clip, against the same FLEURS reference.

- **Engines, set as the app for these languages:** `nano-auto` (Nano, language left to the model); `whisper-turbo-auto` and `whisper-small-auto` (WhisperKit 0.18.0, language detection on, trailing-silence trim #932). Same tool copy as above, with a `-auto` variant for Small. Mac, warm pass.
- **Scoring:** as in section 1 (CER for zh and ja; WER with diacritics removed and alef folded for ar).
- These are new runs, so the real-voice figures on these 30 clips can differ from the 20-clip pools of section 1, which include other sentences.

| Set | metric | Nano real | Nano TTS | Turbo real | Turbo TTS | Small real | Small TTS |
|---|---|---|---|---|---|---|---|
| zh | CER | 7.2 % (26/363) | 18.5 % (67/363) | 9.1 % (33/363) | 20.7 % (75/363) | 12.9 % (47/363) | 21.2 % (77/363) |
| ja | CER | 5.6 % (27/483) | 8.1 % (39/483) | 8.1 % (39/483) | 7.0 % (34/483) | 13.3 % (64/483) | 11.2 % (54/483) |
| ar | WER | 5.6 % (12/215) | 6.5 % (14/215) | 11.6 % (25/215) | 7.4 % (16/215) | 23.3 % (50/215) | 13.5 % (29/215) |

- **Mac speed (× real time):** nano-auto 37, Turbo 12, Small 10.
- **zh synthesis:** Nano and Turbo make the same tone errors on the Zen voice (潮汐 → 抄袭, 拉力 → 拉理/拉里, 2011 → 儿另一一), so the zh TTS figures measure that voice's Mandarin more than the models.

Per clip (%, CER for zh and ja, WER for ar):

| Clip | voice | nano-auto | whisper-turbo-auto | whisper-small-auto |
|---|---|---|---|---|
| tts-ar-01 | TTS | 6.7 | 6.7 | 20.0 |
| tts-ar-01 | real | 0.0 | 13.3 | 40.0 |
| tts-ar-02 | TTS | 30.0 | 26.7 | 30.0 |
| tts-ar-02 | real | 26.7 | 23.3 | 30.0 |
| tts-ar-03 | TTS | 0.0 | 0.0 | 0.0 |
| tts-ar-03 | real | 0.0 | 12.5 | 12.5 |
| tts-ar-04 | TTS | 0.0 | 0.0 | 33.3 |
| tts-ar-04 | real | 0.0 | 0.0 | 16.7 |
| tts-ar-05 | TTS | 0.0 | 0.0 | 8.3 |
| tts-ar-05 | real | 0.0 | 8.3 | 0.0 |
| tts-ar-06 | TTS | 3.4 | 3.4 | 6.9 |
| tts-ar-06 | real | 0.0 | 0.0 | 3.4 |
| tts-ar-07 | TTS | 17.6 | 29.4 | 29.4 |
| tts-ar-07 | real | 23.5 | 41.2 | 41.2 |
| tts-ar-08 | TTS | 0.0 | 0.0 | 9.1 |
| tts-ar-08 | real | 0.0 | 13.6 | 36.4 |
| tts-ar-09 | TTS | 0.0 | 0.0 | 0.0 |
| tts-ar-09 | real | 0.0 | 3.7 | 25.9 |
| tts-ar-10 | TTS | 0.0 | 4.8 | 4.8 |
| tts-ar-10 | real | 0.0 | 4.8 | 28.6 |
| tts-ja-01 | TTS | 4.4 | 2.2 | 6.7 |
| tts-ja-01 | real | 0.0 | 0.0 | 4.4 |
| tts-ja-02 | TTS | 2.2 | 0.0 | 2.2 |
| tts-ja-02 | real | 0.0 | 0.0 | 4.3 |
| tts-ja-03 | TTS | 11.3 | 11.3 | 16.9 |
| tts-ja-03 | real | 12.7 | 14.1 | 26.8 |
| tts-ja-04 | TTS | 14.5 | 12.7 | 16.4 |
| tts-ja-04 | real | 12.7 | 7.3 | 25.5 |
| tts-ja-05 | TTS | 15.6 | 6.2 | 9.4 |
| tts-ja-05 | real | 12.5 | 12.5 | 12.5 |
| tts-ja-06 | TTS | 0.0 | 6.7 | 6.7 |
| tts-ja-06 | real | 6.7 | 10.0 | 13.3 |
| tts-ja-07 | TTS | 4.6 | 6.2 | 3.1 |
| tts-ja-07 | real | 0.0 | 3.1 | 4.6 |
| tts-ja-08 | TTS | 2.6 | 0.0 | 17.9 |
| tts-ja-08 | real | 2.6 | 2.6 | 17.9 |
| tts-ja-09 | TTS | 10.5 | 5.3 | 7.9 |
| tts-ja-09 | real | 10.5 | 10.5 | 10.5 |
| tts-ja-10 | TTS | 11.3 | 12.9 | 19.4 |
| tts-ja-10 | real | 0.0 | 17.7 | 8.1 |
| tts-zh-01 | TTS | 8.7 | 0.0 | 17.4 |
| tts-zh-01 | real | 8.7 | 0.0 | 17.4 |
| tts-zh-02 | TTS | 14.3 | 19.0 | 14.3 |
| tts-zh-02 | real | 4.8 | 4.8 | 14.3 |
| tts-zh-03 | TTS | 30.0 | 36.7 | 40.0 |
| tts-zh-03 | real | 3.3 | 13.3 | 13.3 |
| tts-zh-04 | TTS | 8.0 | 17.3 | 10.7 |
| tts-zh-04 | real | 5.3 | 6.7 | 8.0 |
| tts-zh-05 | TTS | 6.5 | 0.0 | 6.5 |
| tts-zh-05 | real | 0.0 | 0.0 | 6.5 |
| tts-zh-06 | TTS | 24.1 | 17.2 | 17.2 |
| tts-zh-06 | real | 13.8 | 10.3 | 13.8 |
| tts-zh-07 | TTS | 25.0 | 32.1 | 42.9 |
| tts-zh-07 | real | 0.0 | 3.6 | 14.3 |
| tts-zh-08 | TTS | 26.7 | 31.1 | 31.1 |
| tts-zh-08 | real | 17.8 | 20.0 | 17.8 |
| tts-zh-09 | TTS | 10.4 | 14.6 | 10.4 |
| tts-zh-09 | real | 10.4 | 14.6 | 8.3 |
| tts-zh-10 | TTS | 42.4 | 36.4 | 36.4 |
| tts-zh-10 | real | 3.0 | 9.1 | 24.2 |
