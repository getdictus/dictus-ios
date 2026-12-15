# Proofs for #1263 (refs #1261)

Simulator iPhone 17, iOS 27.2 (24B8117), Xcode 27.2, slimmed with simslim. The Dictus keyboard in French, in Rappels (« Nouveau rappel »).

## Same taps, before and after

`before-*` is develop `5815fd5e`, `after-*` is `f158b100`. Both runs replay the same taps, listed in `taps.tsv` (keyboard coordinates in points, one row per tap). The final texts are in `texts/before.tsv` and `texts/after.tsv`.

| typed | before | after |
|---|---|---|
| `tu visualises` | Tu visualisée | Tu visualises |
| `vous visualisez` | Vous visualisée | Vous visualisez |
| `visualisee` + space | Visualiser | Visualisée |

In `visualisee`, the last e is tapped at x = 116.08 instead of the key's centre, 102.25: 0.35 of a key toward the r. That is the off-centre tap the decoder rule is about.

## Smoke test, iOS 27.2

`smoke-ios27.2/`: **SMOKE PASS** on `f158b100`, clean tree, with a copy of `scripts/simulator-smoke-test.sh` kept outside the repo.

- `script.diff` is the whole difference. On this runtime, Settings names the « Clavier » row `com.apple.settings.general.keyboard` instead of `Keyboard`. The copy waits for the new identifier, and finds the repo by a fixed path because it does not live in it.
- `unpatched-step6-failure.png`: the tracked script on the same device and commit. It stops at step 6, on Settings' root screen, because no element with the identifier `Keyboard` ever appears. The keyboard is not involved yet.
- `report.txt`, `evidence.log` (the keyboard → app → keyboard chain from the App Group log), `full-access.png` and `keyboard.png` come from the passing run.
