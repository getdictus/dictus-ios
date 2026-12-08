# CodeRabbit's key-plane remark on #1162 (`KeyboardView.swift:1450`)

The remark: with « Disposition iPhone Duo » on, a hot rotation of the open Duo re-presents the keyboard, `viewWillAppear` → `updateTheme` → `calculateRows()` runs with no window, `keyPlaneSlots()` falls back to `UIScreen.main` (the cover), and nothing recomputes the plane once the view has a window, while the height keeps the open posture.

**Real.** iPhone Duo simulator (`iPhone19,4`, iOS 27.2 24B91016s), both Duo switches on.

| Folder | Build | What |
| --- | --- | --- |
| `plane-probe/` | previous head `03e445e1` plus a temporary log in `keyPlaneSlots()` (`planeProbe`, never committed) | Folded fresh, hot unfold, three hot round trips open upright ↔ open turned, hot fold, open upright fresh then a hot rotation, open turned fresh then a hot rotation; number row off and on |
| `plane-fix/` | `a196d0b2` (the fix) | The same steps |
| `duo-fix-on/`, `duo-fix-off/` | `a196d0b2` | #1162's Duo matrix, switch on and off |
| `i17-fix-on/`, `i17-fix-off/` | `a196d0b2` | #1162's iPhone 17 steps (iOS 27.2 24B8117), both Duo switches on and off |

## Before the fix (`plane-probe/rowoff-01a-hot-rotate-turned.log`)

```
09:18:50.659 orientationMismatchReload built=true current=false source=scene onScreen=true rebuild=transition duoPosture=openUpright>openTurned
09:18:50.666 planeProbe window=true scene=669x951 pitch=59.7 key=46.0 bounds=655x229 fits=true heightPosture=openTurned
09:18:51.022 viewWillAppear_entry … heightConst=281.0
09:18:51.036 planeProbe window=false scene=none pitch=56.0 key=45.0 bounds=655x229 fits=true heightPosture=openTurned
```

The last plane is the cover's (56 pt pitch) on the open panel, and nothing recomputes it. On every hot rotation (`plane-probe/keyscan.txt`):
- to open turned: 45 pt keys from x 7 to 662 (the cover's) instead of Apple's 46 pt from x 18 to 651;
- to open upright: the cover's plane does not fit the 199 pt grid (`fits=false`), so the even grid is drawn, 42.7 pt keys from x 78 to 873, instead of Apple's 39 pt from x 85 to 866.

#1162's first proofs missed it: in that run the re-presentation still read the scene (`orientSource=scene` on the rotation steps). Here it read `lastScene`, the case the remark describes.

## The fix (`a196d0b2`)

`keyPlaneSlots()` reads `KeyboardSceneOrientation.screenSize(seen:)`: its own window's screen when it has one (recorded in the memory), else the last screen a window gave. That is the `KeyboardScreenMemory` the height path reads, so the plane and the height follow one posture. Switch off, nothing reads it. On an ordinary iPhone the plane's size class depends on the screen's long side only, so whichever screen is read, the plane is the same.

## After

- `plane-fix/keyscan.txt`: all six hot rotations, row off and on, land on Apple's rows (open turned 46 pt, x 18–651; open upright 39 pt, x 85–866).
- `duo-fix-off/keyscan.txt` is identical to the previous head's and to the base's (`../duo-branch-off/`, `../duo-base/`).
- `duo-fix-on/keyscan.txt` differs from the previous head's (`../duo-branch-on/`) on one step, the hot fold from open turned (`rowoff-08`, `rowon-08`). It now draws the folded-and-turned plane a fresh keyboard has there (28.7 pt, x 147–531, as `rowoff-09`), where the previous head kept a stale even grid. Heights are unchanged on every step.
- `i17-fix-off/keyscan.txt` and `i17-fix-on/keyscan.txt` are identical to the previous head's and to the base's (`../i17-*`).

Tools: `tools/duo-plane.sh` (these steps) and `tools/common.sh`; the others are in `../tools/`.
