# Proofs for #1436 (refs #1382, point 1)

- `1-before.log`: cases a, b, c with the script of `develop` (4c8325f7c): all stop with exit 1, nothing merged.
- `4-before-the-review-fixes.log`: cases k to o with the first version of the PR (c45994fd1): each defect shows.
- `6-before-the-second-review-fixes.log`: cases p to s with the second version (ac25b135e): each defect shows.
- `8-before-the-third-review-fixes.log`: cases v to z with the third version (dfa9ec1f4): a move of main 2 s before the run, and odd dates, are accepted.
- `2-after.log`: cases a to z with the script of df6649cc7a579368f3032e35f7662e392c8ba6bf (develop c81737ec7 merged in, script unchanged since 315df37fb).
- `9-signal-during-the-start.log`: TERM to the parent of `bounded` before its handlers are in place, before (dfa9ec1f4) and after.
- `7-real-gh-behind-a-silent-proxy.log`: the real `gh`, reads only, before and after. Sandboxed: no network but this machine's own, checked first.
- `5-read-only-queries-on-real-runs.txt`: the script's own read functions on real data, and the date formats GitHub really returns. Nothing written. Taken on 315df37fb.
- `3-swiftlint.txt`: SwiftLint `--strict` and ShellCheck.
- `bench/`: the tests. In `run-cases.sh`, `gh` is a fake that exits 99 on any unexpected command and ignores SIGALRM like the real one; `origin` is a local bare repository. Both are checked before each run and printed at the top of each case. `sleep` and `date +%s` run 50 times faster.

Run them from a checkout of the PR, about a minute each:

    bench/run-cases.sh "$PWD" 4c8325f7c c45994fd1 ac25b135e dfa9ec1f4 "$(mktemp -d)"
    bench/signal.sh "$PWD" dfa9ec1f4
    bench/real-gh.sh "$PWD" ac25b135e "$(mktemp -d)"

In the logs, `WORK` replaces the local folder. In the `===` lines, OK means "as expected": in files 1, 4, 6 and 8, the expected result is the defect.

All of it was run again after the merge of develop, on a very busy Mac (load above 200 for 14 cores). There, a first try of `real-gh.sh` failed 3 of its checks: it looked for `gh` only once, 2 s after the start, before `gh` had started. It now looks all along. The script under test did not change.
