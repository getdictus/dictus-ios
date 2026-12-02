# #1101 round 2: evidence (PR #1143)

Raw data behind `docs/research/1101-english-autocorrect/round-2.md`. Not merged.

- `corpus/sentences.tsv`: the 120 sentences (category, intended, typed, slip codes); `corpus/en-us.{txt,keys}`, `runs/en-us.tsv`: the bench's files (3,434 taps).
- `tools/`: `corpus2.py` (writes and checks the corpus), `make_run2.py` (taps), `score2.py` and `render2.py` (tables), `why.py` and `decisions.py` (decision log extracts).
- `applerunner/`: the throwaway XCUITest runner that typed the taps on Apple's keyboard (env `TEST_RUNNER_RUNFILE`, `TEST_RUNNER_OUTFILE`).
- `out/apple.tsv`: Apple's final text per sentence and the field after each space (0-based sentence index); `out/apple-run-lines.txt`: the runner's own lines.
- `out/<config>/texts.tsv`, `commits.tsv`, `report.md`: each Dictus replay (`build47`, `develop-off`, `develop-release-mono` = C′, `develop-release` = C, `develop-release-adaptive` = D, `pr1130-release` = E; `r1-*`: round 1's 58 sentences on develop).
- `out/journal-*/journal.log`: DEBUG replays with the typing journal (texts identical to Release); `out/decisions.md`: the lines of every wrong word; `out/reasons.tsv`: the reason column.
- `out/timing/`: three replays per configuration (latency medians in the study).
- `out/textchecker-round2.tsv`: UITextChecker (en_US, iOS 26.5) on the words the fixes depend on.
- `out/hex-delta.md`: Hex `dev` read from `2f8c3b70` to `be0fe9fc`, file and line.
- `out/scores*.json`, `out/tables*.md`, `out/r1-tables.md`: scorer outputs.
