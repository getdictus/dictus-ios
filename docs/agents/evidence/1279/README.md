# #1279 — the space-bar trackpad at Apple's pace (PR #1282)

Evidence for « Trackpad : vitesse d'Apple » (Réglages → Expériences, App Group key
`dictus.keyboard.trackpadApplePace`, Debug launch argument `-DictusDebugTrackpadApplePace YES`).
Off by default on every build.

Measured 2026-12-16 on an iPhone 17 simulator (iOS 27.2, Xcode 27), keyboard in French, in the #950
study's host (`ProbeHost`, a native `UITextView`). Each gesture is an XCTest press-and-drag
(`XCUICoordinate`) at a nominal speed, from the study's runner (`proofs/1169`). The text is the
study's:

```
Première ligne du texte.
Deuxième ligne, un peu plus longue que la première.
Troisième ligne.
Quatrième ligne du champ de test.
```

Builds:

- **Apple**: the system keyboard, same script.
- **Before**: `origin/develop` at the branch point (7364c3b1).
- **Off**: this branch with the switch off.
- **On**: this branch with the switch on (code identical to the PR head; only markdown changed after).

## Speed: 80 pt to the right from offset 25, in characters

| Speed | Apple | Before | Off | On | On vs Apple |
| --- | --- | --- | --- | --- | --- |
| 150 pt/s | +12 | +11 | +11 | +12 | 0 % |
| 400 pt/s | +19 | +13 | +13 | +19 | 0 % |
| 1,000 pt/s | +27 | +18 | +18 | +28 | +3.7 % |
| 2,000 pt/s | +34 | +18 | +19 | +34 | 0 % |

The #950 study measured Apple 12 / 20 / 27 / 34 and Dictus 11 / 13 / 18 / 19 with the same script.
Criterion: within 15 % of Apple at every speed. Met.

Up and down keep develop's gain (develop already matched Apple's vertical):

| Gesture | Apple | Before | Off | On |
| --- | --- | --- | --- | --- |
| 60 pt up at 150 pt/s, from offset 25 | 67 | 67 | 67 | 67 |
| 60 pt up at 1,000 pt/s | 24 (row 1) | 50 | 50 | 12 (row 1) |

Runs: `runs/{apple,before,off,on}-speed/` (`results.jsonl` with the caret after each gesture and
the caret log during it, `script.json`, a PNG after each gesture).

## The slant: 60 pt left and 30 pt up from the end of the text (offset 140)

| Run | Apple | Before / Off | On |
| --- | --- | --- | --- |
| 1 | 93 | 76 | 93 |
| 2 | 93 | 76 | 93 |
| 3 | 93 | 76 | 93 |

93 is the end of « Troisième ligne. », one row up, as on Apple's. 76 is the end of the line
above it: develop goes up two rows. Criterion: the slant ends on Apple's line. Met.

Runs: `runs/{apple,off,on}-slant/`.

## The study's six-gesture script (one gesture after the other, caret after each)

| Gesture | Apple | Before | Off | On |
| --- | --- | --- | --- | --- |
| g1 100 pt left, slow | 127 | 127 | 127 | 127 |
| g2 45 pt up | 76 | 76 | 76 | 76 |
| g3 25 pt up | 33 | 33 | 33 | 33 |
| g4 120 pt right, flick in 0.15 s | 67 | 61 | 61 | 73 |
| g5 70 pt down | 136 | 130 | 130 | 101 |
| g6 slant up-left | 93 | 76 | 76 | 77 |

g4 on overshoots Apple's 67: the flick reaches the end of the wrapped row, and Dictus flows into
the next row where Apple's stops at the row end. That comes from Hex's text model (a wrapped row
continues into the next), which one-line fields need. Not in scope here, a follow-up. g5 and g6 start from g4's caret, so they differ
too; g6 still ends on the row of Apple's.

Runs: `runs/{apple,before,off,on}-six/` (with a video each).

## Why develop read a slower speed than the finger's

The Debug trace (`traces/`, the keyboard's `os.Logger`, subsystem `com.pivi.dictus`, category
`trackpad`) shows the 2,000 pt/s drag on develop:

```
trackpad move pace=hex t=716.7 dt=716.7 dx=33.7 dy=0.0 path=2 speed=47 gain=1.01 offset=3
trackpad move pace=hex t=733.3 dt=16.7 dx=36.3 dy=0.0 path=3 speed=2180 gain=2.70 offset=14
trackpad event samples=4 t=[750.0,750.0,750.0,766.7]
trackpad move pace=hex t=750.0 dt=16.7 dx=10.0 dy=0.0 path=4 speed=600 gain=1.58 offset=2
trackpad move pace=hex t=750.0 dt=0.0 dx=0.0 dy=0.0 path=1 speed=0 gain=1.00 offset=0
```

- The first move after the hold measures its speed from the touch-down, 716 ms earlier: 47 pt/s
  and a gain of 1, for 34 of the drag's 80 pt.
- Samples with the same timestamp reset the path, so the next move reads 0.
- And even read right, Hex's gain (1.12 / 1.38 / 2.0 / 2.6 at 150 / 400 / 1,000 / 2,000 pt/s) is
  under Apple's effective gain on this text (1.22 / 1.86 / 2.67 / 3.37, from the body font's
  widths of « Deuxième ligne, un peu plus longue que la première. »).

The same drag at Apple's pace:

```
trackpad move pace=apple t=716.7 dt=716.7 dx=33.7 dy=0.0 path=2 speed=2020 gain=3.46 offset=14
trackpad move pace=apple t=733.3 dt=16.7 dx=36.3 dy=0.0 path=3 speed=2180 gain=3.57 offset=18
trackpad move pace=apple t=750.0 dt=16.7 dx=10.0 dy=0.0 path=4 speed=600 gain=2.18 offset=2
trackpad move pace=apple t=750.0 dt=0.0 dx=0.0 dy=0.0 path=4 speed=600 gain=2.18 offset=0
```

`trace-before.log` also holds earlier runs from before the `pace=` field existed.

## The switch

`experiments-trackpad-apple-pace.png`: Réglages → Expériences, « Trackpad : vitesse d'Apple » on.

`experiments-header-on-trackpad.png` (2026-12-18, PR head after the merge of #1302 and the review fixes): the switch is the page's first, under its header « Désactivées par défaut. Ces fonctions peuvent changer ou disparaître. »

## The final code (2026-12-22, fb93b6b5: develop 26fba91f merged, all review fixes)

iPhone 17 simulator, iOS 26.5, Dictus keyboard, switch on, same `ProbeHost` text field. Each
gesture holds the space bar 0.7 s, then drags (`axe drag`). `runs/on-final/`: `video.mp4`,
`trackpad-mid-drag.png` (the keys go blank while the space bar is a trackpad), `trace.log` (every
move reads `pace=apple`), `gestures.sh`.

| Gesture | Caret | Result |
| --- | --- | --- |
| 80 pt left with 8 pt of upward drift, in 0.08 s | 140 to 118 | stays on its line (vertical gain 0.50) |
| 45 pt straight up | 118 to 76 | changes line |
| 80 pt right, in 0.08 s | 25 to 46 | stays on its line |
| 60 pt left and 30 pt down, slow | 46 to 73 | goes down one line |

The reviews' exact 120 Hz sequences are replayed in `TrackpadPaceTests`, not here: `axe` does not
control the sampling.

## Harness

`harness/`: the #950 study's XCUITest runner (`probe/`, from `proofs/1169`) and the scripts
around it. `run.sh <test> <outdir> <bundle id> <script>` needs `XCTESTRUN` (the built Probe
`.xctestrun`) and `UDID`; `measure-host.sh` and `pace.sh` take the simulator from their `U=`
line. `widths.swift` computes the body font's character offsets used for Apple's effective gain.

## Not measured

- Safari: the study measured in a web page too. Serving one needs a local HTTP server, which can
  raise a macOS firewall prompt on this shared machine, so it was left out. The `UITextView` host
  is the study's main measurement.
- A real iPhone: the feel is the device test in the PR.
