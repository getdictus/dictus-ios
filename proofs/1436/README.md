# Proofs for #1436 (refs #1382, point 1)

- `1-before.log`: cases a, b, c with the script of `develop` (4c8325f7c): all stop with exit 1, nothing merged.
- `4-before-the-review-fixes.log`: cases k to o with the first version of the PR (c45994fd1): each defect shows.
- `2-after.log`: cases a to p with the script of ac25b135e77b87c697101bfd8c38a683a12d4ba1.
- `5-read-only-queries-on-real-runs.txt`: the script's own read functions on real runs. Nothing written.
- `3-swiftlint.txt`: SwiftLint `--strict`.
- `bench/`: the test. `gh` is a fake that exits 99 on any unexpected command; `origin` is a local bare repository. Both are checked before each run and printed at the top of each case. `sleep` and `date +%s` run 50 times faster.

Run it from a checkout of the PR: `bench/run-cases.sh "$PWD" 4c8325f7c c45994fd1 "$(mktemp -d)"` (about 45 seconds).
In the logs, `WORK` replaces the local folder. In the `===` lines, OK means "as expected": in files 1 and 4, the expected result is the defect.
