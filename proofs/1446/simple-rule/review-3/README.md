# PR #1446, third review: proofs

Code: `5e38d65ffb15169b8eb57d33acf7c93ad516d720`. Before: `f14abda360e3aded3825dff49b126bc5bf75508f`, the reviewed head. 2026-12-29.

| File | What it shows |
|---|---|
| red-f14abda3.log | the new tests on the reviewed head: 4 tests fail, 8 failures, 186 tests run |
| green-targeted.log | the same 186 tests on this version: 0 failures |
| full-suite.log | the whole `swift test` run, result lines only: 5,578 tests, 9 skipped, 0 failures |
| control-passes.txt | two single passes at 100 ms, to see that nothing moved. They do not replace the 12 passes in `../review-2` |
| ipad-update.log, ipad-update-1-before.png, ipad-update-2-after.png, ipad-update-*.txt | develop `83b328dc` learns two words with capitals, then this version is installed over it: same words, same capitals, same stored lists |
| ipad-cases.log, ipad-learn-*.png | this version, Dictus and Reminders side by side: three words typed twice are in the list |
| ipad-cases.log, ipad-delete-*.png | « zorblax » swiped away with the keyboard up, two other words typed, list reopened: it stays gone, the other two are there |
| ipad-*.sh.txt | how it was run |

The iPad is an iPad Air 11" (M4) simulator on iPadOS 27.2, with windows side by side, not Split View. Both apps were built from a clean tree, and their commit is in the logs. In the update run, « vortzam » was typed too, and develop's keyboard did not learn it.
