# Proofs for #1172 (iPad layout foundation, #1168)

Proof-only branch, never merged. Captures at half resolution, landscape upright.

- Build: Debug, Xcode 27.2, iOS 27.2 runtime. `before` = develop `d526f3bf`, `after` = `77ef00c7`.
- Devices: iPhone 17, iPad Pro 13-inch (M5), iPad mini (A20 Pro), created for the run (`fix783pr2-*`), slimmed with simslim, deleted after.
- Seed: fresh install; onboarding captured at its language step (« Commencer » through the carousel); then `dictus.hasCompletedOnboarding` and `dictus.debugProEntitlementForced` set, the reverse trial started from its announcement, then Home, Models, Settings and the Pro hub (Réglages → Dictus Pro).
- Driven by a throwaway XCUITest runner outside the repo (`XCUIDevice.shared.orientation`, taps, `XCUIScreen` captures).
- iPad flip: local throwaway edit, `TARGETED_DEVICE_FAMILY = "1,2"` for DictusApp's two configurations, reverted after the build, never committed.

## Naming

`<device>-<variant>-<before|after>-<screen>-<orientation>.png`

| Variant | What |
| --- | --- |
| `iphone17-…` | iPhone 17, no flip |
| `pro13-noflip-…` | today's iPad build (iPhone app in a compatibility window), portrait |
| `pro13-fill-…`, `mini-fill-…` | flip, window full screen (window controls → Zoom → « Remplir »): Pro 13 1032 × 1376 / 1376 × 1032 pt, mini 756 × 1158 / 1158 × 756 pt |
| `pro13-half-…` | flip, Pro 13 landscape, left half (« Gauche »): 683 × 1032 pt |

## Results

| | before vs after |
| --- | --- |
| iPhone 17, 5 screens | 0 pixels differ on each (`magick compare -metric AE`, full-resolution captures) |
| Today's iPad, 5 screens | 0, except Home 606 px, all inside the animated swipe-up chevron (43 × 21 px box) |
| Flip, full screen | content capped at 672 pt and centred, background full width |
| Flip, half tile (683 pt) | capped: 5.5 pt margin each side |

The first iPhone `before` run differed from `after` by 839 px (onboarding) and 5856 px (Home), and from a second `before` run by exactly as much (animation phase: chevron, glass edges). The `iphone17-before-*` files here are that second run.
