# Evidence for #1191 (dynamic accent tokens, PR 2 of #1186)

Head of the PR: `ed1c1e5d` (on top of #1189's `f95af8e9`). Reference: develop `597250ec`.
iPhone 17 simulator, iOS 26.5, slimmed with `simslim --keep com.apple.remindd`, Xcode 27.2,
French device, status bar fixed at 09:41. Dictus Pro on through the 14-day trial. Full
Access granted in the simulated device's TCC database (rows for `com.pivi.dictus` and
`com.pivi.dictus.keyboard`, service `kTCCServiceKeyboardNetwork`).

## Files

- `swift-test.txt`: `cd DictusCore && swift test`, full output. **4672 tests, 4 skipped, 0 failures.**
- `build-debug.txt`, `build-release.txt`: the DictusApp simulator builds (Debug of this PR;
  Release of develop and of this PR), build info of the app and the keyboard, keyboard binary size.
- `pixel-diff.txt`: every pixel comparison, retakes and capture noise included.
- `samples.txt`: the colours read at the mic, Home's download button, the logo and the
  paywall's icon tile, and the mic of the Release keyboard in each memory run.
- `memory.tsv`: the keyboard's `phys_footprint` per run (the PR body has the table).
- `cap.sh`, `cappw.sh`, `cmp.sh`, `mem.sh`: the scripts that made all of the above.
- Captures resized to 874 px high (`sips -Z 874`); every comparison and colour reading
  was made on the full-resolution originals (1206 × 2622).

## Captures

Each capture reinstalls the build (which ends the app and keyboard processes, so the keyboard
is opened after the colour change), writes the App Group keys with
`xcrun simctl spawn <udid> defaults write <App Group plist> …`, launches Dictus (Home), then
opens a Reminders title with the Dictus keyboard. "Pro colour" means
`dictus.accent.palette = <colour>` and `dictus.accent.proPaletteEnabled = YES`; "adjusted"
means `dictus.accent.adjustedBlueEnabled = YES` alone.

| | Light | Dark |
|---|---|---|
| Keyboard, Bleu (Pro colour blue) | `blue-light-keyboard.png` | `blue-dark-keyboard.png` |
| Keyboard, Violet | `violet-light-keyboard.png` | `violet-dark-keyboard.png` |
| Keyboard, Sarcelle | `teal-light-keyboard.png` | `teal-dark-keyboard.png` |
| Home, Bleu | `blue-light-home.png` | `blue-dark-home.png` |
| Home, Violet | `violet-light-home.png` | `violet-dark-home.png` |
| Home, Sarcelle | `teal-light-home.png` | `teal-dark-home.png` |
| Keyboard, adjusted blue | `adjusted-light-keyboard.png` | `adjusted-dark-keyboard.png` |
| Home, adjusted blue | `adjusted-light-home.png` | `adjusted-dark-home.png` |
| Keyboard, switches off | `off-light-keyboard.png` | `off-dark-keyboard.png` |
| Home, switches off | `off-light-home.png` | `off-dark-home.png` |
| Paywall, switches off | `off-light-paywall.png` | `off-dark-paywall.png` |
| Paywall, Violet | `violet-light-paywall.png` | `violet-dark-paywall.png` |
| develop: keyboard, Home, paywall | `develop-off-light-*.png` | `develop-off-dark-*.png` |

## Switches off: pixel comparison with develop

ImageMagick `compare -metric AE`, fuzz 0, full resolution:

| | Light | Dark |
|---|---:|---:|
| Home, switches off | 0 | 0 |
| Home, Pro colour blue | 0 | 0 |
| Keyboard, switches off | 0 | 0 |
| Keyboard, Pro colour blue | 0 | 0 |
| Paywall, switches off | 0 | 0 |

- Home is compared below the status bar with the bobbing "Balayez pour l'historique"
  chevron masked; the paywall with its glass close button masked; the keyboard on its own
  area (y ≥ 520 pt). Two captures of the same develop build differ in exactly those masked
  places and nowhere else (`pixel-diff.txt`, last section).
- Dark "switches off" is the retake: in the final pass that run's keyboard came up on
  Apple's QWERTY keyboard (the Dictus keyboard was not back yet after the reinstall), and its
  Home differed by 77 px. Both retakes of this PR and both retakes of develop give 0.
- Over the whole session, 3 of the 13 Home captures of this PR with the switches off or the
  Pro colour blue differed from develop by 77 to 141 px, all inside the selected tab's glass
  in the tab bar and by 1/255 at most; every retake of the same state gave 0. None of the 6
  develop captures showed it. Recorded here as seen.

## Colours, by pixel

`scripts/sample_pixels.py` of the study (5 × 5 median), points in pt:

| Capture | Mic (340, 558) | Home button (186, 386) | Logo bar (201, 215) |
|---|---|---|---|
| develop, light and dark | `#3D7EFF` | `#3D7EFF` | `#4985F6` |
| switches off, light and dark | `#3D7EFF` | `#3D7EFF` | `#4985F6` |
| Bleu, light and dark | `#3D7EFF` | `#3D7EFF` | `#4985F6` |
| Violet, light | `#6932CC` | `#6932CC` | `#4985F6` |
| Violet, dark | `#9871FF` | `#9871FF` | `#4985F6` |
| Sarcelle, light | `#006078` | `#006078` | `#4985F6` |
| Sarcelle, dark | `#1596B7` | `#1596B7` | `#4985F6` |
| Adjusted blue, light | `#0D4DCA` | `#0D4DCA` | `#4985F6` |
| Adjusted blue, dark | `#4886FF` | `#4886FF` | `#4985F6` |

Every value is exactly the palette's (`palette.csv`, `AccentPalette`). The logo does not move.
On the paywall the icon tile's logo bar reads `#5791FA`/`#3A78F2` on develop and off, and
`#5890F9`/`#3B76F1` (light), `#5991FA`/`#3D77F2` (dark) in violet: the paywall's own glow
around the tile follows the accent and tints its edge by 1–3/255; the tile stays blue.

## Memory

See `memory.tsv` and the PR body. Release builds; the mic of the first appearance of each
run is in `samples.txt`: blue for develop and for this PR on the App Store path (a Release
simulator build records `appStore`), violet `#6932CC` for the runs that record `testFlight`.
