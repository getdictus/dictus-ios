# PR #1446, second review: proofs

Code: `f14abda360e3aded3825dff49b126bc5bf75508f`. Before: `e2e9fff79722a782a9d5104aed85d6a5b85ff644`, the reviewed head. Mac, 2026-12-29.

| File | What it shows |
|---|---|
| red-e2e9fff7.log | the new tests on the reviewed head: 6 tests fail, 19 failures, 180 tests run |
| green-targeted.log | the same 180 tests on this version: 0 failures |
| full-suite.log | the whole `swift test` run, result lines only: 5,572 tests, 9 skipped, 0 failures |
| measures.txt | two real processes, `prev` = e2e9fff7 and `new` = this version, run side by side: burst, burst with words typed twice, 100 ms |
| measures-raw.tar.gz | the raw data of these runs |
| measures-run.log | order of the runs, and the load of the Mac after each. No other heavy job ran in between |
| measures-run.sh.txt, measures-all.sh.txt, measures-analyse.py.txt | how they were run and read. The probe is `../MeasureProbe.swift.txt`, with the same seeds |

300 ms, 1 s, the cost per word and the format read both ways were not run again: their figures, in the parent folder, are from `e2e9fff7`.
