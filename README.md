# Proofs for #1439: the accent tests on an iPad Air 11"

Tests only, no keyboard code changes. Simulators on iOS 26.5, no physical device.

| File | What it shows |
|---|---|
| `1-base-43b6afac.log` | The two red tests on untouched develop: 3 failures on iPad Air 11", 0 on iPhone 17 |
| `2-cause-trace.log` | Finger, key and accent cells for each move; same iPad, only the grid's height changes |
| `3-timeout-cause.txt` | The cell test's waits, windows left on screen or hidden, and main-thread samples |
| `4-after-whole-class.log` | Whole `KeyGridWidthTests` after the fix: iPad Air 11", iPad mini, iPhone 17 |
| `5-after-x5.log` | The two accent tests, 5 times on each of the three simulators |
| `6-cell-test-x20.md` | The cell test 20 times, before and after, with duration and load of each run |
| `7-broken-on-purpose.log` | Three temporary breakages of the keyboard, each caught by its test, and their diff |
| `real-keyboard/*.jsonl` | The same gestures on the real Dictus keyboard and on Apple's |
| `real-keyboard/*-menu.png` | The accent menu of « e », Dictus and Apple |

## Seen on the way, not changed: Apple's accent rows are taller

iPad Air 11" upright, docked, AZERTY, first row. A selected accent is about 53 pt high on Apple's keyboard and
24 pt on ours (measured on the two captures). A slide straight up to 84 pt above the middle of « e » types « é » on
Apple's and « ė » on ours; 30 pt above the key, one key to the left, « ę » on Apple's and « ê » on ours.
Each keyboard types the accent it draws under the finger.
Apple 2 passes, Dictus 3. In Apple's first pass the first hold opened no menu and typed « e »; cause not looked for.
