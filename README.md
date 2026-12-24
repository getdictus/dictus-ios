# Proofs for PR #1372 (English word list, #1147), 2026-12-24

- `bench/before` (develop's list) and `bench/final` (the final list, in commit b49b50824): `tools/keyboard-bench` reports. iPhone 17 simulator, iOS 26.5 (23F77). Same binary, same taps; only `en_frequency.json` and `en_spellcheck.dict` differ (`lists.sha256`). A second run on develop's list gave identical results.
- `bench/inputs-before-runs.sha256` and `inputs-after-runs.sha256` are identical: corpora, taps, bench binary, models and the other dictionaries did not move.
- `mono` English QWERTY; `learned` learned words; `bil` English with French on; `monoaz` English AZERTY; `pair` French/English; `fr` French; `tatoq1-4` 458 Tatoeba sentences without apostrophe, QWERTY; `tatoaz` all 600, AZERTY.
- `bench/word-by-word.txt`: totals, then every word whose result changed (change, run, corpus, sentence, meant, typed, before, now). WORSE: 22 cases, 19 different words. BETTER: 47 cases, 35 different words. OTHER-WRONG: one wrong word became another. Corrected on 2026-12-24: a typo left as typed that became a wrong word was listed as "same"; it now counts as WORSE, and the reverse as BETTER.
- `scripts/`: commands used. `bench.sh <label>` then `bench2.sh <label>`, then `cmp.py before <label> -v`. The `tato1-4` QWERTY runs of `bench.sh` fail (that layout has no apostrophe key) and are replaced by `tatoq1-4`.
- `licences/`: the SCOWL notice on iOS 26.5, 11 overlapping captures from its heading to its last line, and the text read from the screen.
- `sentences/`: the test sentences typed on the real Dictus keyboard in the simulator, learned words cleared before each.
- `failure-checks.txt`, `count-log.txt` (the counting run), `swift-test-tail.txt`, `build-tail.txt`, `local-commit-script.diff`.

The `en-tato*` sentences come from Tatoeba (https://tatoeba.org), CC BY 2.0, by its contributors.

Added for head 8fe5a851f (develop merged, script fixed):
- `script-races/`: `scripts/races.py` on small fake shards with a fake curl, against the script before and after the fix, and the word list's SHA-256 (unchanged).
- `sentences/merged-head.*`: the app built from that head, one English and one French sentence typed on the Dictus keyboard. `swift-test-tail.txt`, `build-tail.txt` and `failure-checks.txt` are from that head too.
