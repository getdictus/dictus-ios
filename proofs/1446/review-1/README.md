# PR #1446, first review: proofs

> **Outdated.** This is the file lock version of the PR, which was dropped. Current proofs: [`simple-rule`](../simple-rule/).

Code: `3e4fbbb7a7278ef0c17e7e6c8a02c7561aa7ca77`. Before: `11a74364` (reviewed head), and develop `c81737ec` for the race and the format.

| File | What it shows |
|---|---|
| red-11a74364.log | the 6 tests failing on the reviewed head, and the close race: 5 of 400 closings had a write after the activity ended |
| green-targeted.log | the same tests passing, close race 0 of 400, and the older dictionary tests |
| two-process.log | two real processes on a Mac: the race (OLD = develop, NEW), `kill -9` after each write (PREV = 11a74364, NEW), the format both ways |
| cost.log | cost per word and with a full queue |
| mutations.log | four faults put in on purpose (no start time kept, mark write not checked, synchronize not checked, closing that ignores a reopening): 6 tests fail |
| full-suite.log | the whole `swift test` run |
| TwoProcessProbe.swift.txt, two-process.sh.txt | how the two processes were run |
