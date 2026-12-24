# Proofs for #1370 (issue #1367)

Before: `develop` at 63e2b59a4. After: 0bafb9db5. Debug builds, 2026-12-23 and 24.

Simulators, one at a time: iPad Air 11" (M4) and iPhone 17, iOS 26.5, slimmed with simslim, French, keyboards Apple AZERTY, Apple QWERTY, Emoji, Dictus (no Full Access). Host: Safari's address field.

Steps on the iPad:
1. Apple's AZERTY keyboard docked, pinched in until it floats (`1-apple-floating.png`).
2. Long press on the globe, « Dictus » (`2-globe-menu.png`).
3. Four seconds later (`3-after-switch.png`). Before: Dictus has crashed and Apple's QWERTY keyboard is up (`before/crash.log`). After: Dictus floats; `after/3b-typed.png` shows three taps on v, o, b.
4. Apple's keyboard docked again, then Dictus: `4-docked-portrait.png`, `5-docked-landscape.png`. The letters are capitals before and small after because the field was empty before and held text after.

`6-iphone.png`: the keyboard area has 0 pixels of difference between before and after.

`after/grid-trace.log`: the grid's successive sizes during the switch, from a build of the same fix with temporary log lines.

## Second run, on f4165f8b5 (after the review)

Folder `f4165f8b5/`. 2026-12-24, iPad Air 11" (M4) simulator, iPadOS 26.5 (23F77), same setup and same steps 1 to 4. Before: `develop` at 93ac68611, the commit merged into the branch. After: f4165f8b5.

- `before/`: Dictus crashes on the switch (`crash.log`: negative size {-0.1, 71}, SIGABRT) and Apple's QWERTY keyboard comes up.
- `after/`: Dictus floats with all its keys, no crash; `3b-typed.png` shows taps on v, o, b. Docked captures: same key layout as the first run, compared by eye.
- `test-red.log`: `KeyGridWidthTests` with the deferred reload removed (`red.diff`). Both tests fail: every row ends at 10 pt instead of 320, and none of the 40 taps types its key.
- `test-green.log`: the same tests on f4165f8b5 unchanged. Both pass.

The iPhone was not captured again on this head.
