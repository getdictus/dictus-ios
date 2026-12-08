# Evidence for #1162 (#1158)

Not product code. Proofs for PR #1162, the iPhone Duo grid heights behind « Hauteurs iPhone Duo ».

Builds: Debug, simulator SDK 27.2, ad hoc signed. Base `c776fa85` (#1161 + #1160 merged, no #1158) and branch `e3496b18`; each folder's `build.txt` is the keyboard bundle's `DictusBuildInfo.plist`. The pushed head `03e445e1` adds only the verification map.

| Folder | Device | What |
| --- | --- | --- |
| `i17-base/`, `i17-branch-off/`, `i17-branch-on/` | iPhone 17, iOS 27.2 (24B8117) | Fresh portrait, hot to landscape, hot to portrait, fresh landscape, warm portrait after landscape, warm landscape after portrait; number row off and on. `on` = both Duo switches on |
| `i16e-*` | iPhone 16e, iOS 27.2 (24B8117) | The same 12 steps |
| `duo-base/`, `duo-branch-off/`, `duo-branch-on/` | iPhone Duo (`iPhone19,4`), iOS 27.2 (24B91016s) | Folded fresh, hot unfold, hot rotate to turned and back, hot fold, open upright fresh, open turned fresh, hot fold from turned, folded turned fresh, hot unfold from folded turned; `on` adds the switch turned off then on again with the keyboard re-shown. Number row off and on |
| `duo-apple/` | iPhone Duo | Apple's French AZERTY, fresh in each posture |
| `video/` | iPhone Duo, switch on | `duo-on-unfold-rotate__inner.mp4` (inner panel: unfold, turn, turn back, 17 s), `duo-on-fold__cover.mp4` (cover: fold, unfold, fold, 20 s). Recorded in each panel's framebuffer orientation, so they play sideways, as the #785 study's did |
| `bench954-*.md` | iPhone 16e | The #954 in-process bench, `run.sh --langs fr`, base and branch |

Each step has a 3× screenshot (`.png`) and its log lines (`.log`: `computeKbHeight`, `duoGridHeight`, `orientationMismatchReload … duoPosture=`, the probe's keyboard frames). `keyscan.txt` lists each screenshot's key rows in points (the #785 study's `keyscan`).

Results:
- `i17-base/keyscan.txt` = `i17-branch-off/keyscan.txt` = `i17-branch-on/keyscan.txt`, and the same for `i16e-*` (`diff` empty).
- `duo-base/keyscan.txt` = `duo-branch-off/keyscan.txt` (`diff` empty).
- Open upright and open turned: `duo-branch-on` rows at Apple's x and y (`duo-apple`).

Key files:
- Open turned, fresh, switch on: `duo-branch-on/rowoff-07-open-turned-fresh.png` against `duo-base/rowoff-07-open-turned-fresh.png` and `duo-apple/07-open-turned.png`.
- Open upright, hot unfold, switch on: `duo-branch-on/rowoff-02-hot-unfold-upright.png` against `duo-base/rowoff-02-hot-unfold-upright.png` and `duo-apple/06-open-upright.png`.
- Back to today's heights with the switch off: `duo-branch-on/rowoff-11-open-turned-switch-off.png`.

Tools (`tools/`): the drivers (`iphone.sh`, `duo.sh`, `apple.sh`, `common.sh`), `scan.sh` (keyscan on every screenshot), `mkdev.sh` and `kblist.sh` (a simulator with Dictus or Apple's keyboard first, written while it is shut down), `frame.swift` (a frame out of a video). `kbprobe.swift` is #1160's, `hinge.m` and `keyscan.swift` the #785 study's, unchanged.
