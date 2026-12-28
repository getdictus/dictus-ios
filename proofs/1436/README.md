# Proofs for #1436 (refs #1382, point 1)

- `1-before.log`: cases a, b, c with the script of `develop` (4c8325f7ccddccfc94a192d08769be70dc2b7a91): all stop with exit 1, nothing merged.
- `2-after.log`: the same cases, then d to j, with the script of c45994fd19f3ee689feb35567bf21a289997b749.
- `3-swiftlint.txt`: SwiftLint `--strict`.
- `bench/`: the test. `gh` is a fake that exits 99 on any unexpected command; `origin` is a local bare repository. Both are checked before each run and printed at the top of each case. `sleep` is 50 times shorter.

Run it from a checkout of the PR: `bench/run-cases.sh "$PWD" 4c8325f7ccddccfc94a192d08769be70dc2b7a91 "$(mktemp -d)"` (about 20 seconds).
In the logs, `WORK` replaces the local folder. In the `===` lines, OK means "as expected": for the before cases, the expected result is the failure.
