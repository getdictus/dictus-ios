# Proofs for #1336

Simulators, portrait, French keyboard, Full Access on, voice note waiting, Safari test page as the host app.
Before = develop at 26fba91f5. After = fix/1336-toolbar-accent-halo. Same script on both.
`honey` is the yellow Pro accent, `blue` is the brand colour (no Pro accent).

Largest difference from the keyboard background, out of 255, before → after:

| Device | Halo, light | Halo, dark | Band, light | Band, dark |
|---|---|---|---|---|
| iPhone 17, iOS 26.5 | 22 blue, 23 honey → 1 | 0 → 0 | 0 → 0 | 0 → 0 |
| iPhone 17, iOS 27.2 | 0 → 0 | 0 → 0 | 6 → 0 | 5 → 0 |
| iPad Air 11" M3, iOS 26.5 | 14 → 0 | 0 → 0 | 0 → 0 | 0 → 0 |
| iPad Air 11" M3, iOS 27.2 | 1 → 0 | 0 → 0 | 0 → 0 | 0 → 0 |

## Reproduced and fixed
- Grey rectangular halo around ☰ (iOS 26.5, light, any accent): `iphone-*.png`, `ipad-*.png`.
- Pale band under the toolbar (iPhone, iOS 27.2, light and dark): `iphone27-*.png`.

## Reproduced and NOT changed by the fix
- Yellow blurred rectangle around ☰ (iPad, iOS 27.2): `ipad27-notes-like-page.png`. The page imitates Notes: a list on the left with a yellow selected row behind the toolbar. The colour is that row, seen through the iOS keyboard glass. It is the same before and after in light and dark with the yellow accent, and it also shows with the blue accent (before build, light).
- Apple's keyboard lets app colours through too: `app-colour-behind-dictus.png`, `app-colour-behind-apple.png`. In the last picture of `ipad27-notes-like-page.png` Apple's shorter keyboard does not cover the yellow row, so that picture does not show it.

## Not reproduced
- The full-width band on iPad. Tried: iOS 26.5 and 27.2, light and dark, blue and honey, and the Notes-like page on 27.2. Not tried: landscape, floating keyboard, other iPad sizes, the real Notes app, a physical iPad.
