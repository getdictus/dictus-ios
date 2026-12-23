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
