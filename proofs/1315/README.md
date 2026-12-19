# iPad keyboard K3 — declared height verification (#1310, #166)

Feature branch `feature/1310-ipad-keyboard-k3` at `41e17f1c`, based on `develop` at `f5136ccf`.
Captured on iOS 27.2 simulators (French, light mode, Safari native iPad host), one slimmed simulator at a time, deleted after capture. Published on `proofs/1315` for [PR #1315](https://github.com/getdictus/dictus-ios/pull/1315).

## Measured heights (grid / declared total = grid + 52 pt)

| iPad simulator | Model | Screen (pt) | Before K3 (grid / total) | After K3 (grid / total) | Hot rotation |
| --- | --- | --- | --- | --- | --- |
| iPad Pro 13" (M5) | `iPad17,4` | 1032 × 1376 | 384 / 436 (P) · 476 / 528 (L) | **284 / 336 (P) · 360 / 412 (L)** | 336 ↔ 412 (clean) |
| iPad Air 11" (M4) | `iPad16,9` | 820 × 1180 | 314 / 366 (P) · 398 / 450 (L) | **284 / 336 (P) · 368.2 / 420.2 (L)** | 336 ↔ 420.2 (clean) |
| iPad mini (A20 Pro, unknown DeviceKit) | `iPad19,2` | 756 × 1158 | 384 / 436 (P) · 308 / 360 (L) | **286 / 338 (P) · 373.5 / 425.5 (L)** | 338 ↔ 425.5 (clean) |

## Files

- `pro13/`: `1-fresh-portrait.png`, `2-hot-to-landscape.png`, `3-hot-to-portrait.png`, `4-fresh-landscape.png`, `heights.log`
- `air11/`: `2-hot-to-landscape.png`, `3-hot-to-portrait.png`, `4-fresh-landscape.png`, `heights.log`
- `mini/`: `2-hot-to-landscape.png`, `3-hot-to-portrait.png`, `4-fresh-landscape.png`, `heights.log`
