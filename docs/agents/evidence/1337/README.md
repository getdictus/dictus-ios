# #1337: ✕ and ✓ against ☰ and the mic, reproduced then checked on the fix

**Reproduced: yes.** The same script ran on `develop` `26fba91f` (before) and on the fix `a2d3ba9c` (after).

Conditions: simulators iPhone 17 (402 × 874 pt, @3x) and iPad Pro 13" M5 (1032 × 1376 pt, @2x), iOS 26.5, French, default text size, Full Access on, docked keyboard, Safari's address bar focused, no Smart Mode armed, no voice note waiting.

Steps, for each build: install, show the Dictus keyboard, capture the bar at rest, start a recording, capture it, in light and dark, then turn the device left and capture both again. The recording state was seeded through the App Group (`recording`, 14 s, a fixed waveform): no microphone, no real dictation.

| | ☰ | mic | ✕ | ✓ |
|---|---|---|---|---|
| iPad before, upright and turned | 72 × 46 | 72 × 46 | **56 × 36** | **56 × 36** |
| iPad after, upright and turned | 72 × 46 | 72 × 46 | 72 × 46 | 72 × 46 |
| iPhone before, upright | 56 × 36 | 56 × 36, ring 68 × 48 | 56 × 36 | 56 × 36, **no ring** |
| iPhone before, turned | 56 × 36 | 56 × 36, ring 68 × 48 | 56 × 36, **5.7 pt higher** | 56 × 36, **no ring, 5.7 pt higher** |
| iPhone after, upright and turned | 56 × 36 | 56 × 36, ring 68 × 48 | 56 × 36, same place | 56 × 36, ring 68 × 48, same place |

Sizes in pt, read on the pixels (`measures.txt`). Corner radius is half the height (capsules).
Not covered: a physical device, the floating iPad keyboard (unit test only), other sizes (unit test only).

`*-portrait-*.png`, `*-landscape.png`: the bar, before then after. `full-*.png`: whole screens.

## Checked again on the merged head `62850909`

#1321 moved to `4525bc97` afterwards, so it was merged in with `develop` `df947322`. The same steps were run again on that build ("after" only, same simulator models and iOS): same sizes and same places, see `measures-62850909.txt`. The images above are from `a2d3ba9c`.
Cost of the two font lookups the iPhone now makes on each waveform tick: 1 to 2.4 µs (simulator on an M1, 20,000 rounds, not a physical iPhone).
