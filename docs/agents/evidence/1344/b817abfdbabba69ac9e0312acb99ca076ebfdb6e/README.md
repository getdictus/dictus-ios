# #1344: ✕ and ✓ against ☰ and the mic, on `develop` then on the fix

**Before:** `develop` `0a78d55014a024c32d9d16a92a389766a7619888`, built as is. **After:** `b817abfdbabba69ac9e0312acb99ca076ebfdb6e`, this branch with that `develop` merged in. Same scripts on both.

Conditions: simulators iPhone 17 (402 × 874 pt, @3x) and iPad Pro 13" M5 (1032 × 1376 pt, @2x), iOS 26.5, Debug builds (Xcode 27.2), French, default text size, Full Access on, docked keyboard, Safari's address bar focused, no Smart Mode armed.

Steps: install, show the Dictus keyboard; upright, bar at rest then recording, in light and dark; turned left, the same again. The recording state was seeded through the App Group (`recording`, 14 s, a fixed waveform): no microphone, no real dictation.

| iPhone 17 | ☰ | mic | ✕ | ✓ |
|---|---|---|---|---|
| Upright, before | 56 × 36 | 56 × 36, ring 68 × 48 | 56 × 36, same place | 56 × 36, same place, **no ring** |
| Upright, after | 56 × 36 | 56 × 36, ring 68 × 48 | 56 × 36, same place | 56 × 36, ring 68 × 48, same place |
| Turned, before | 56 × 36, top 164 | 56 × 36, top 164, ring 68 × 48 | 56 × 36, **top 158.3** | 56 × 36, **top 158.3, no ring** |
| Turned, after | 56 × 36, top 164 | 56 × 36, top 164, ring 68 × 48 | 56 × 36, top 164 | 56 × 36, top 164, ring 68 × 48 |

**iPad:** nothing changes. ✕, ✓, ☰ and the mic already measure 72 × 46 pt at the same places on `develop`. After against before, on the keyboard area: upright, 0 px differ (42 px in dark recording, none by more than 3 %). Turned, Safari's page behind the glass was not the same in the two runs (its favourites had loaded), so the opaque parts are compared: the 32 blue waveform bars have the same edges to the pixel, the pills the same size and place, and the bottom 150 pt of the keyboard 0 px of difference.

The keyboard's height does not move: 268 pt upright and 227 turned on the iPhone, 401 and 496 on the iPad, before and after (`total=` in the keyboard's own log).

`measures.txt` holds the raw output. `before-*` and `after-*`: whole screens. `iphone-turned.png`, `iphone-upright.png`, `ipad.png`: the bars side by side.

Not covered: a physical device, a real dictation, large text sizes, other iPhone sizes. The floating iPad keyboard is in [`floating/`](floating/).
On a turned iPhone the backdrop shows through ☰, which blurs its top edge by 1 px (164.3 instead of 164.0).

Order of the side-by-side sheets, top to bottom: light before rest, before recording, after rest, after recording, then the same in dark. `ipad.png`: `develop` left, this branch right.
