# Proofs for #1406 (#1355, K4b), head `af0b45a0`

iPadOS 27.2 and iOS 27.2 simulators. "before" on the iPhone 17 is develop `904e79600`.

- `ipad13-*`, `ipad11-*`, `mini-*`: the docked keyboard, French unless the name says `en` or `de`.
- `*-recording`: the recording panel. Its status was written by the test; nothing was recorded.
- `ipad13-float-*`: floating then docked, twice, in Safari's address field.
- `dock-*`: the same drag onto the bottom edge with Apple's keyboard, develop and this branch.
- `iphone17-*-before/after`: full size. They differ only by the blinking text caret (6 × 78 px).
- `logs/`: what the scripts printed; `trackpad-and-iphone17.txt` also holds the runs behind #1404. In `ipad13.txt`, "NO PANEL" and the first floating run are faults of the scripts, run again in `ipad13-panel-and-mini.txt` and `ipad13-float-docked-twice.txt`.
