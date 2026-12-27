# #1344: the floating iPad keyboard, on `develop` then on the PR

**Before:** `develop` `0a78d55014a024c32d9d16a92a389766a7619888`. **After:** `b817abfdbabba69ac9e0312acb99ca076ebfdb6e`. Debug builds, the same two as the docked evidence.

Conditions: one simulator, iPad Air 11" (M3), 820 × 1180 pt @2x, iOS 26.5, upright, light mode, French, default text size, Full Access on, Safari's address bar focused. Apple's keyboard was pinched in (`axe gesture pinch`), then Dictus chosen from the globe menu. The app was then replaced by the other build on the same simulator: the keyboard came back floating at the same place. The recording state was seeded through the App Group: no microphone, no real dictation.

| Size in pt | ☰ / ✕ | mic / ✓ | ring | top of the pills |
|---|---|---|---|---|
| Before, at rest | 56 × 36 | 56 × 36 | 68 × 48 (mic) | 574.5 |
| Before, recording | 56 × 36 | 56 × 36 | **none** | 574.5 |
| After, at rest | 56 × 36 | 56 × 36 | 68 × 48 (mic) | 574.5 |
| After, recording | 56 × 36 | 56 × 36 | 68 × 48 (✓) | 574.5 |

- **The bar does not move**, before or after: ✕ is on ☰ (left 267.5), ✓ on the mic (left 502.5), at the same height.
- **The ✓ ring is whole on its four sides** and lies exactly on the mic's: left 496.5, top 568.5. Its top is 3 pt under the panel's top edge.
- **The panel keeps its size and place**: 333 × 427 pt on screen, iPadOS's band included, in all six captures. The keyboard itself is 320 × 366 pt (its own log, at rest).
- **The waveform is unchanged**: while recording, only ✓ and its ring differ from `develop`; elsewhere in the panel 8 px differ, by 1 level out of 255.

`floating.png`: before at rest and recording, then after at rest and recording. `before-*`, `after-*`: whole screens (`rest2` is the bar once the recording is over). `measures.txt`: raw output of `floatm.py` and `fdiff.py`.

Not covered: dark mode, landscape, the mini and the 13", a physical iPad, a real dictation.
