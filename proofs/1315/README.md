# iPad keyboard K3 — declared height verification (#1310, #166)

**Verified head: `f85d428d297b85f1cfa08098ecca1dd7b6670671`** (`feature/1310-ipad-keyboard-k3`, with `develop` at `26fba91f`), 22 December 2026, for [PR #1315](https://github.com/getdictus/dictus-ios/pull/1315).

All captures were retaken on this head: K2 (#1313) changed how the keys are drawn after the first set (`41e17f1c`), so the first set no longer showed the current keyboard. The heights did not change. The first set stays in this branch's history (`b3286d84`).

iOS 27.2 simulators, French, light mode, Safari (native iPad host), one slimmed simulator at a time, deleted after capture. The build stamp in the keyboard extension reads `f85d428d2`.

## Heights read from the keyboard's log (grid / declared total = grid + 52 pt)

| iPad simulator | Screen (pt) | Before K3 (grid / total) | On this head (grid / total) | Hot rotation |
| --- | --- | --- | --- | --- |
| iPad Pro 13" (M5) | 1032 × 1376 | 384 / 436 (P) · 476 / 528 (L) | **284 / 336 (P) · 360 / 412 (L)** | 336 ↔ 412 |
| iPad Air 11" (M4) | 820 × 1180 | 314 / 366 (P) · 398 / 450 (L) | **284 / 336 (P) · 368.2 / 420.2 (L)** | 336 ↔ 420.2 |
| iPad mini (A20 Pro, unknown to DeviceKit) | 756 × 1158 | 384 / 436 (P) · 308 / 360 (L) | **286 / 338 (P) · 373.5 / 425.5 (L)** | 338 ↔ 425.5 |

"Before K3" was measured on 19 December, not remeasured here. A hot rotation and a fresh open give the same keyboard on screen.

## Files

`pro13/`, `air11/` and `mini/` each hold `1-fresh-portrait.png`, `2-hot-to-landscape.png`, `3-hot-to-portrait.png`, `4-fresh-landscape.png` and `heights.log`.

## Not covered here

Globe-key cycling (#166), Split View, the floating keyboard and iPhone-only (compatibility) apps were not captured. Floating and compatibility heights are covered by `PadGridHeightTests`; the rest needs a physical iPad.

Under heavy load on the Mac (load average above 200), iOS gave up on opening the extension on the mini and fell back to Apple's keyboard; the crash reports hold only system frames (`ExtensionFoundation`). On a quieter Mac it opened first time, and those are the captures kept.
