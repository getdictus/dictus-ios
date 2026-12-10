# #1218 — swipe trail: Apple's grey instead of the accent blue

iPhone 17 simulator created for this run, iOS 27.2 (Xcode 27.2), slimmed with `simslim`, English (US) device, a `<textarea>` served from the Mac in Safari. Every capture is a full-size `simctl io screenshot` (1206×2622, sRGB), taken while the finger is still down (`axe draw`, 2 s stroke, shot at 1.2 s or 1.75 s).

- Apple: the system English keyboard.
- Dictus before: `develop` at `99ba10a1`.
- Dictus after: `8c302761` (PR #1219), the sha the keyboard's `DictusBuildInfo.plist` printed.

## Sheets

- `sheet.png`: the letter rows, light then dark, Apple / Dictus before / Dictus after, 1 px = 1 screen px.
- `sheet-zoom.png`: the trail itself, 2× nearest neighbour.

## Captures

| | light | dark |
|---|---|---|
| Apple, a word swiped | `apple-light.png` | `apple-dark.png` |
| Apple, straight along the top row (over the glyphs) | `apple-light-row.png` | `apple-dark-row.png` |
| Dictus before | `dictus-before-light.png`, `dictus-before-light-row.png` | `dictus-before-dark.png`, `dictus-before-dark-row.png` |
| Dictus after | `dictus-after-light.png`, `dictus-after-light-row.png` | `dictus-after-dark.png`, `dictus-after-dark-row.png` |

## How the colour was read

Both trails are a flat translucent fill, so each pixel is `observed = α·C + (1−α)·background`. The same trail over several known backgrounds gives one linear equation per background and channel: two backgrounds fix `α` and `C`, a third checks the fit. `tools/classes.py` takes a capture and the same screen without the trail, keeps the pixels whose 5×5 neighbourhood is flat in both (no edge, no anti-aliasing), groups them by background, takes each group's median and fits the line per channel. `tools/measure.py` does the same from hand-picked points, 5×5 median each.

| Keyboard | Background → trail | Solved colour | α | Residual |
|---|---|---|---|---|
| Apple light | (255,255,255) → (216,218,221); (226,227,232) → (199,201,208); (0,0,0) → (63,65,68) | (157.8, 162.3, 170.7) | 0.399–0.400 | ≤ 0.44 |
| Apple dark | (87,87,87) → (123,125,129); (55,55,55) → (107,109,113); (255,255,255) → (206,208,213) | (158–159, 162–163, 171) | 0.500–0.506 | 0 |
| Dictus before light | (255,255,255) → (174,201,255); (226,227,232) → (157,185,242); (0,0,0) → (26,53,107) | (62, 127, 255) | 0.42 | ≤ 0.19 |
| Dictus before dark | (61,61,61) → (158,158,158); (55,55,55) → (155,155,155) | (255, 255, 255) | 0.50 | 0 |
| Dictus after light | (255,255,255) → (216,218,221); (226,227,232) → (199,201,208); (0,0,0) → (63,65,68) | (157.8, 162.3, 170.7) | 0.40 | ≤ 0.44 |
| Dictus after dark | (61,61,61) → (110,111,116); (55,55,55) → (107,108,113) | (159, 161, 171) | 0.50 | 0 |

The method finds the code's own values back: before, #3D7EFF = (61,126,255) at 42% read as (62,127,255) at 0.42; after, #9EA2AB = (158,162,171) at 40% / 50%.

## Gap to Apple (`tools/de.py`, CIEDE2000)

Light: Dictus's keyboard grey and white keys are Apple's to the level, so the pixels compare directly. Dark: the keyboard background is shared (55,55,55); Dictus's keys are (61,61,61) against Apple's (87,87,87), so the last row composites both colours over Apple's key.

| Mode | Background | Apple | Before | ΔE00 before | After | ΔE00 after | Δ RGB after |
|---|---|---|---|---|---|---|---|
| light | white key | (216,218,221) | (174,201,255) | 16.8 | (216,218,221) | 0.00 | (0,0,0) |
| light | keyboard (226,227,232) | (199,201,208) | (157,185,242) | 16.2 | (199,201,208) | 0.00 | (0,0,0) |
| light | black glyph | (63,65,68) | (26,53,107) | 18.0 | (63,65,68) | 0.00 | (0,0,0) |
| dark | keyboard (55,55,55) | (107,109,113) | (155,155,155) | 17.2 | (107,108,113) | 0.97 | (0,−1,0) |
| dark | Apple's key (87,87,87), computed | (123,125,129) | (171,171,171) | 15.4 | (122,124,129) | 0.67 | (−1,−1,0) |

One grey for both modes: Apple's dark solve lands one level above its light one on R and G, inside the rounding of an 8-bit screenshot at α = 0.5 (±2 levels on `C`). A ΔE00 under 1 is below what an eye separates.

## Not in scope

Apple's trail is a comet (wide at the finger, tapering to a point); Dictus keeps Hex's 6 pt round stroke and its 0.45 s tail. Only the colour changes here.
