# Proofs of PR #1422 (issue #1410)

- `before/`: app code of develop 300c0dfd6 with only the new test added (890eb3108). `after/`: the fix, f9c0e67c2.
- `held-tests.log`: `WordBoundaryStaleSuggestionsTests`, 5 of 7 before, 7 of 7 after.
- `on-screen.txt`: one line per trial, written by `ui.py`. `text=` is what the bar shows one second after the key. "Maintenez le micro pour les modes" is the hint of an empty bar on iPhone.
- `before/ipad13/return-paper.png`: the bug on screen, 1 of 12.
- `after/iphone/app-tests-*.log`: the whole app suite (3 purchase tests timed out, 37 Live Activity tests skipped, for lack of those services on the slimmed simulator), then those groups again. `not-started-*.log`: two runs in which no test started.
- `after/swift-test*.log`: the DictusCore suite, then its one failure (a speed test) run again alone.
