# Head eb02205dc1d99ae7eb0c41ccd9f63608b0b9db14 (develop at d787c4dc merged), 2026-12-29

- `bench/`: both lists replayed on this head's keyboard code. Same corpora, taps, models and other dictionaries as on 2026-12-24 (`inputs.sha256`; only the bench binary is new). `word-by-word.txt` has the same results as the published one: 22 cases worse (19 words), 47 better (35 words), 42 other-wrong. `all.sh` is the command.
- `licences/`: "Wikimedia projects" to its last line (`wm-1`, `wm-2`), the SCOWL and Google Books notices, and DM Sans followed by FluidAudio, where the count_1w.txt entry was (`no-count1w`). `entries.txt` lists the 20 entries of the source, all found on the screen.
- `sentences/`: the five sentences of Pierre's test, typed on the real Dictus keyboard (iPhone 17 simulator, iOS 26.5), learned words cleared before each.
- `swift-test-tail.txt`, `app-tests-tail.txt` (WordBoundaryStaleSuggestionsTests and KeyGridWidthTests).
- The script checks are in `../2b0fb8e2f01fc2158469c7be5d1a64b1d9b70398/`: `scripts/curate_en_dictionary.py` is the same file here.
