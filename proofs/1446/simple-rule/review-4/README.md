# PR #1446, fourth review: proofs

Code: `634bb03a10a9c293977c60701f66e9a6f3b67c15`. Before: `5e38d65ffb15169b8eb57d33acf7c93ad516d720`, the reviewed head. Mac, 2026-12-29.

| File | What it shows |
|---|---|
| red-5e38d65f.log | the new tests on the reviewed head: 3 tests fail, 12 failures, 189 tests run. The first install control passes |
| green-targeted.log | the same 189 tests on this version: 0 failures |
| full-suite.log | the whole `swift test` run, result lines only: 5,581 tests, 9 skipped, 0 failures |

Not run again on this head: the measures, the iPad simulator and the app build. The last ones are in `../review-3` (`5e38d65f`).
