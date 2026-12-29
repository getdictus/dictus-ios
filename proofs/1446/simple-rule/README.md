# PR #1446, simple rule with a save counter: proofs

Code: `e2e9fff79722a782a9d5104aed85d6a5b85ff644`. Before: develop `c81737ec`. Mac, 2026-12-29. The code has changed since, after a second review: see [`review-2`](review-2/), [`review-3`](review-3/), then [`review-4`](review-4/) for the current head. The ones in the parent folder and in `review-1` that show the fix date from the dropped file lock version.

| File | What it shows |
|---|---|
| red-develop-c81737ec.log | the 12 two-copy tests on develop: 27 failures |
| green-targeted.log | 173 dictionary tests on this version, those 12 included: 0 failures |
| full-suite.log | the whole `swift test` run: 5,564 tests, 9 skipped, 0 failures. Result lines only: GitHub refused the full log, taking a test name for a key |
| measures.txt | two real processes, develop (`develop`) and this version (`new`), at each pace: words back, words lost, crossed saves (`over`), fate of each lost word |
| measures-raw.tar.gz | the raw data: for each pass, every change with its start, its end and the words held after it, then the final count |
| measures-run.log | order of the runs, and the load of the Mac after each |
| MeasureProbe.swift.txt, measures-run.sh.txt, measures-all.sh.txt, measures-analyse.py.txt, develop-shim.patch | the probe, how it was run and read, and the lines develop needed to run it |
| cost.log | cost per word, two runs. OLD = develop, NEW = this version |
| fixed-offset-and-format.log | the first trial, then the stored format read both ways. Its « saves are refused » part does not count: macOS had not refused them |
| refused-saves.log | a keyboard whose saves macOS refuses, both versions |
| CostAndFormatProbe.swift.txt, cost-and-format.sh.txt, refused-saves.sh.txt | how the last three were run (the last script also tried `synchronize()`, which did not help and is not in the PR) |

**Reading `measures.txt`.** `0.1`, `0.3` and `1` are the seconds between two changes of one process, on average: each change has a random offset inside its slot, the same for both versions. `burst` has no pause but 0.5 ms. `typed` is a burst where each word is learned by typing it twice. At 1 s, a pass has 90 words learned and 90 deleted instead of 200 and 200. Words are counted in the store before any reload.

**The first trial proves nothing about crossed saves.** In `fixed-offset-and-format.log`, at one change per 0.1 s, the two processes were always half a period apart: their saves never met, hence its zeros.
