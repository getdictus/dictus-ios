# Proofs for #1336 on iPad, 2026-12-27

Simulators, portrait, keyboard docked, Full Access on. The app behind the keyboard is a small test app that imitates Notes; all its text is test data. The recording is simulated, no microphone.

- Accent: `honey` is the yellow Pro accent, `blue` is the brand colour (no Pro accent).
- Before: `develop` at 0a78d5501.
- After: build of 15ab372a6, same Swift code as the local fix ececfaa74 (they differ only by one line of `screens.md`). The fix starts from `develop`, so it does **not** contain #1344.

## a) Yellow rectangle around ☰: the app's colour through the iOS glass, not changed

All on iPad Air 11" M3, iOS 27.2, portrait. Dictus is `develop` 0a78d5501.

| File | Row behind the toolbar | Keyboard | Mode | Accent |
|---|---|---|---|---|
| `a-ipad-air11-27.2-yellow-row-light.png` | yellow | Dictus | light | honey |
| `a-ipad-air11-27.2-yellow-row-blue-accent-light.png` | yellow | Dictus | light | blue |
| `a-ipad-air11-27.2-yellow-row-blue-accent-dark.png` | yellow | Dictus | dark | blue |
| `a-ipad-air11-27.2-pink-row-light.png` | pink | Dictus | light | honey |
| `a-ipad-air11-27.2-pink-row-dark.png` | pink | Dictus | dark | honey |
| `a-ipad-air11-27.2-no-row-light.png` | none | Dictus | light | honey |
| `a-ipad-air11-27.2-no-row-dark.png` | none | Dictus | dark | honey |
| `a-ipad-air11-27.2-apple-keyboard-yellow-row-light.png` | yellow | Apple | light | n/a |
| `a-ipad-air11-27.2-apple-keyboard-yellow-row-dark.png` | yellow | Apple | dark | n/a |

Apple's keyboard is shorter, so the same row is behind its top band (undo, redo, paste) and not behind its keys.

`a-options-more-opaque-background.png`: same device, honey accent, yellow row. From top to bottom:
1. `develop`, light.
2. Dictus background 50 %, 80 %, then 100 % opaque, light.
3. The same three, dark.
4. Apple's keyboard, light.

The opaque backgrounds are an uncommitted prototype on top of 0a78d5501. The yellow stays in the iOS band above ☰, which Dictus does not draw, and a seam appears between the two.

## c) Shadow of ✕ and ✓ cut flat at the top: fixed locally

Each picture has a "before" line and an "after" line. In each line, from left to right: honey at rest in light, honey recording in light, honey recording in dark, then the same three in blue.

| File | Device | iOS |
|---|---|---|
| `c-iphone17-26.5-before-after.png` | iPhone 17 | 26.5 |
| `c-iphone17-27.2-before-after.png` | iPhone 17 | 27.2 |
| `c-ipad-mini-26.5-before-after.png` | iPad mini | 26.5 |
| `c-ipad-mini-27.2-before-after.png` | iPad mini | 27.2 |

- `c-close-up-before-after.png`: ✕ and ✓ while recording, honey, before on the left and after on the right. From top to bottom: iPhone 26.5 dark then light, iPhone 27.2 dark then light, iPad mini 26.5 dark then light, iPad mini 27.2 dark then light.
- `c-ipad-air11-26.5-pr1344-light.png`: iPad Air 11" M3, iOS 26.5, light, honey, head of #1344 (b817abfdb), without the fix. The shadow is cut there too.

The cut shows on iOS 26.5 in light mode only. On iOS 27.2 the fix also removes the thin dark outline of ✕ and ✓.

These pictures say nothing about the green ring that #1344 adds around ✓: `develop` and the fix do not contain it, and #1344 does not draw it on a docked iPad.

## Not available
- Apple's keyboard over the pink row and over no row: the two captures failed, no keyboard was on screen.
- Yellow row, honey accent, dark, iOS 27.2: no capture. The blue accent one is there.

## Not tried
- The real Notes app (it is not in the simulator), a physical iPad, a real dictation.
- c) in landscape.
- #1344 together with the fix. #1344 alone was only looked at on the iPad Air above; its own pictures are on `proofs/1344`.
- The buttons of the voice note reader, which use the same glass.
