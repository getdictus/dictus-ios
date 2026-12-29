# PR #1446, head 8d678c2b96c6b3e82a0571aa7f36250d9faef0ea: proofs

Base really tested: develop `17e7fe0b9f7e94ea4d3c049922fbf73b55d79538`. Mac, 2026-12-29.

| File | What it shows |
|---|---|
| full-suite.log | the whole `swift test` run, result lines only: 5,633 tests, 9 skipped, 0 failures |
| app-test.log | `WordBoundaryStaleSuggestionsTests` on the iPad simulator: 7 tests, 0 failures |
| ipad-trial.log | the iPad simulator run, with the stored lists after each step. The STOP line is the script failing to open a new reminder; the run then goes on by hand, on the same simulator and the same data |
| update-1-before.png | develop app (`38ae51c5b`, same git tree as `17e7fe0b`): three learned words |
| update-2-after.png | this head installed over it: the same three words |
| delete-2-swiped.png | keyboard up, `zorblax` swiped away in the list |
| delete-3-keyboard-again.png | keyboard opened again, the two other words typed |
| delete-4-list.png | list opened again: `zorblax` is still gone |

The measures were not run again: see `../simple-rule`.
