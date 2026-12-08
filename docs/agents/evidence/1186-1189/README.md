# Evidence for #1189 (accent palette, PR 1 of #1186)

Head of the PR: `f95af8e9`. Reference: develop `597250ec`. Both built Debug for the same
simulator: iPhone 17, iOS 26.5, slimmed with `simslim --keep com.apple.remindd`, Xcode 27.2,
French device, status bar fixed at 09:41. Dictus Pro on through the 14-day trial (started
from the trial sheet). Full Access granted in the simulated device's TCC database.

## Files

- `swift-test.txt`: `cd DictusCore && swift test`, full output. **4672 tests, 4 skipped, 0 failures.**
- `build-debug.txt`: the DictusApp Debug simulator build of `f95af8e9` (`** BUILD SUCCEEDED **`),
  its warnings (none in the new files), and the build info of the app and of the keyboard.
- `pixel-diff.txt`: the pixel comparison below.
- 12 captures, resized to 874 px high (`sips -Z 874`). The comparison was made on the
  full-resolution originals (1206 × 2622).

## Captures

Each capture run reinstalls the build (which ends the app and keyboard processes), writes
the App Group keys with `xcrun simctl spawn <udid> defaults write <App Group plist> …`,
launches Dictus (Home), then opens a Reminders title with the Dictus keyboard.

| | develop, switches off | this PR, switches off | this PR, switches on |
|---|---|---|---|
| Home, light | `develop-off-light-home.png` | `pr1-off-light-home.png` | `pr1-on-light-home.png` |
| Home, dark | `develop-off-dark-home.png` | `pr1-off-dark-home.png` | `pr1-on-dark-home.png` |
| Keyboard, light | `develop-off-light-keyboard.png` | `pr1-off-light-keyboard.png` | `pr1-on-light-keyboard.png` |
| Keyboard, dark | `develop-off-dark-keyboard.png` | `pr1-off-dark-keyboard.png` | `pr1-on-dark-keyboard.png` |

"Switches on": `dictus.accent.palette = violet`, `dictus.accent.proPaletteEnabled = YES`,
`dictus.accent.adjustedBlueEnabled = YES`.

## Pixel comparison with develop

`magick compare -metric AE`, fuzz 0:

| | off, light | on, light | off, dark | on, dark |
|---|---:|---:|---:|---:|
| Home | 0 | 0 | 0 | 0 |
| Keyboard | 0 | 0 | 0 | 0 |

Home is compared below the status bar (the back link to the other app comes and goes), with
the "Balayez pour l'historique" chevron masked: it bobs, and two captures of the same
develop build differ there by 242 px. The keyboard is compared on its own area (y ≥ 520 pt),
since the host above it shows a "Remplir" bubble on some runs.

As expected: nothing reads the new files yet, so the stored keys change nothing.
