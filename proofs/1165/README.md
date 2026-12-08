# Proofs for #1163 (iPad close cross, welcome carousel)

Proof-only branch, never merged. Captures at half resolution; landscape shots rotated upright from the framebuffer, except the two `carousel-rotations-mid-turn` strips, which are raw frames.

- Build: Debug, Xcode 27.2, iOS 27.2 runtime. `before` = develop `d526f3bf`, `after` = this PR's head (`5367a05a` code).
- Devices: iPad Pro 13-inch (M5), iPad mini (A20 Pro), iPhone 17, created for the run, slimmed with simslim, deleted after.
- Driven by a throwaway XCUITest runner (outside the repo): `XCUIDevice.shared.orientation` for rotations, the Pro screen opened with `dictus://open?source=keyboard&intent=pro` after the trial was started from its announcement (trial hub, then « Continuer avec Dictus Pro » for the paywall), one tap on each cross.

## Close cross (`<device>-<hub|paywall>-<orientation>-<before|after>.png`)

| | before | after |
| --- | --- | --- |
| Cross position | top left, under the window controls (« ••• ») | top right |
| Tap on the cross closes the screen (XCUITest) | 0 of 8 (2 iPads × hub, paywall × portrait, landscape) | 8 of 8 |
| iPhone 17, hub and paywall | cross top left | identical: 0 pixels differ (`compare -metric AE`) |

## Carousel

- `pro13-carousel-launched-landscape-then-portrait-before.png`: app launched in landscape, swipe to page 2, rotate to portrait: the carousel rests between pages (« me sans réseau. » and « Da » at the edges). Seen once in 14 rotations on `before` (20 plain rotations and 3 window resizes on `before` did not show it).
- `*-carousel-launched-landscape-then-portrait-after.png`: same steps on `after`, on a page. 14 of 14 settles on a page across both iPads (`*-carousel-rotations-mid-turn-after.png`: six rotations each fired while the automatic page turn was sliding).
