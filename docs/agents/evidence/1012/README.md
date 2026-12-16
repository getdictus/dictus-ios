# #1012: the keyboard's local language model, switch off then on

**Filmed SHA: `83b09a75`** (`83b09a7596a8da946cb0af234563f393808557a8`), the head of
`feature/996-llm-rerank` (PR #1012). Both bundles' `DictusBuildInfo.plist` give
`GitCommitSHA = 83b09a75`. Earlier takes at `39e2df5c` and `c954f90e` (after merging `develop`)
showed the same; this one replaces them.

Simulator: iPhone 17, **iOS 27.2 (24B8117)**, slimmed (simslim), Debug build with
llama.cpp (`tools/keyboard-lm/build-llama.sh`). Dictus keyboard added with Full Access,
bilingual fr + en (the default), autocorrect on. Model:
`qwen2.5-0.5b-instruct-q4_k_m.gguf` (sha256 `74a4da8c…d7a9db`) copied into the App Group's
`keyboard-lm/` folder.

**Why iOS 27.2 and not 26.5:** on the iOS 26.5 runtime (23F77), Réglages → Général →
Clavier stays blank (`PreferencesPluginError 0`), so the keyboard can be neither added
nor given Full Access. Every measurement and capture here is on 27.2.

Typing is driven by `axe` taps at the Dictus key centres (`tools/keyboard-lm/sim-type.py`).
`axe` can't go faster than about one tap per second here, whatever the pause asked for:
slower than a typist, never faster. The pace a typist uses is measured in the bench
instead (`--key-pause-ms`, table below).

| File | What it shows |
|---|---|
| `1012-switch-off-then-on.mp4` | 3 min 23 s, 440 × 960, one take, not edited. Dictus › Réglages › Expériences, « Modèle de langue local » off. Rappels: `J'ak fini et je vais au ` in French, then `See you at the ` in English. Back in Dictus, the switch is turned on. Rappels again, same two sentences. |
| `01-switch-off.png` | « Modèle de langue local » off (the default). |
| `02-off-fr.png` | Switch off: `J'ak ` becomes **`J'au`**. Bar after `au `: moins, cours, milieu. |
| `03-off-en.png` | Switch off, English: bar after `the `: same, end, time. |
| `04-switch-on.png` | « Modèle de langue local » on. |
| `05-on-fr.png` | Switch on: `J'ak ` becomes **`J'ai`**. Bar after `au `: moins, cours, milieu, the same as off: the model's words didn't make the top 3 there. |
| `06-on-en.png` | Switch on, English: bar after `the `: **next, office, conference**, the model's words. |
| `memory-footprint.tsv` | The keyboard's `phys_footprint`, 3 passes, from `tools/keyboard-lm/sim-memory.sh`. |

The keyboard's log for the "on" French take: `language model
qwen2.5-0.5b-instruct-q4_k_m.gguf: loaded in 487 ms`.

## `8b6f7856`: the model read from `Library/keyboard-lm/`, after merging `develop` (2026-12-16)

No new video and no new capture: the screens are the same as the take above. The log is in
`log-8b6f7856.txt`.

Build: Debug with llama.cpp, both bundles' `DictusBuildInfo.plist` give `GitCommitSHA = 8b6f7856`,
and the keyboard's `DictusKeyboard.debug.dylib` has `_llama_decode`. Simulator: a new iPhone 17,
iOS 27.2 (24B8117), slimmed, Dictus keyboard with Full Access. The model is **only** in the App
Group's `Library/keyboard-lm/` (491,400,032 bytes); `keyboard-lm/` at the root does not exist. That
is where `devicectl` can put it on an iPhone (#996, `7c09bc68`).

| | switch off | switch on |
|---|---|---|
| `J'ak ` | **`J'au`** (`winner="au"`) | **`J'ai`** (`winner="ai"`), after `language model qwen2.5-0.5b-instruct-q4_k_m.gguf: loaded in 546 ms` |
| bar after `See you at the ` | same, end, time | 3 takes: same, end, time twice, then **next, office, conference** |

In English the model has 50 ms for the bar's next words (`KeyboardLanguageModel.nextWordsBudget`);
past that the bar keeps the n-gram's words, as it is built to. Two takes of three went past it
here, each on a keyboard that had just loaded the model again (`axe` reopens the reminder for every
take). The take at `83b09a75` above got the model's words in one take.

`develop`'s #1261 still holds with the switch on: `Tu visualises et elle est visualisee ` became
`Tu visualises et elle est visualisée ` (`visualises` kept, `visualisee` → `visualisée` by
`branch=accent`).

## Measurements (simulator on a Mac: never a device number)

Memory at `b8c47e34`, the bench at `39e2df5c`. Since then the branch added notes, merged
`develop` (its 17 commits change no line of the model's path: two comments about the 177 MB
limit in `TextPredictionEngine.swift` and the bench), and let `KeyboardLanguageModel` take its
callback queue and deadline scheduler from the caller, with the same defaults as before, so the
tests can drive them (`83b09a75`).

**Memory**, the keyboard process, 3 passes (`memory-footprint.tsv`):

| reading | footprint | peak |
|---|---|---|
| at rest, switch off | 31.7 to 32.0 MB | ≤ 32.8 MB |
| 40 keys, switch off | 32.1 to 32.4 MB | ≤ 32.9 MB |
| model loaded | 71.7 to 72.3 MB | ≤ 73.4 MB |
| 40 keys, switch on | 76.5 to 76.9 MB | ≤ 77.4 MB |

Against the 177 MB measured on an iPhone 15 Pro Max (#992): 99.6 MB (56 %) of margin at
this build's peak, 91.3 MB (52 %) at the worst peak seen on this branch (85.7 MB, the build
before the bilingual fix). The simulator applies no memory limit, and the limit varies by iPhone.

**Time per keystroke**, #954 bench, 6 corpora, 3,988 taps, keys back to back:

| | off | on, 15 / 50 ms |
|---|---|---|
| all keys p50 / p95 | 0.18 / 2.26 ms | 0.26 / 18.21 ms |
| space p50 / p95 | 0.12 / 1.03 ms | 0.13 / 17.96 ms |

**`J'ak` → `J'ai` at 15 ms**, fr-pierre-device, with a gap between keys:

| gap | `J'au` fixed | `J'as` fixed |
|---|---|---|
| 0 ms | 0 of 1 | 0 of 1 |
| 100 ms | 2 of 3 | 0 of 3 |
| 150 ms | 3 of 3 | 3 of 3 |
| 250 ms | 3 of 3 | 3 of 3 |

Back to back, the smallest budget that keeps it: 60 ms in 3 of 4 replays, 100 ms in 3 of 3
(all keys p95 62.6 ms, space p95 1.1 ms). Details: `docs/research/996-llm-rerank/README.md`
on the PR branch.

## Smoke test

`SMOKE PASS commit=83b09a75 device=1A87146B-… runtime=iOS-27-2 iPhone-17` (and earlier `SMOKE PASS` at `c954f90e` and `39e2df5c`), all 11 steps, on a
slimmed iPhone 17 iOS 27.2 device created for the run and deleted after it.

The committed `scripts/simulator-smoke-test.sh` taps iOS 26.5's Settings identifiers, and
26.5 can't open the Keyboard page (above). On 27.2 the committed script stops at step 6:
`tapping id 'com.apple.settings.general' never reached id 'Keyboard'`, because 27.2 renamed
the row. So the pass is from a copy of the script, unchanged for anyone else, that differs
by two lines:

```diff
-tap_until id com.apple.settings.general id Keyboard
-tap_until id Keyboard id KEYBOARDS
+tap_until id com.apple.settings.general id com.apple.settings.general.keyboard
+tap_until id com.apple.settings.general.keyboard id KEYBOARDS
```

(and `REPO_ROOT` set to the worktree, since the copy lived outside it). Run with
`DICTUS_SMOKE_RUNTIME=com.apple.CoreSimulator.SimRuntime.iOS-27-2` and
`DICTUS_SMOKE_DEVICE_NAME="Dictus Smoke 27.2"`. The permanent `Dictus Smoke` (26.5) was not touched.
