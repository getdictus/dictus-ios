# Proofs for #1451, follow-up to #1436 (refs #1382)

Head: 04ea559374f3c87b644714e24c1ed8b9dd2e548f. Fake `gh` and throwaway repositories only; `origin` is a local bare repository.

- `1-before.log`: cases A to E with the script merged in #1436 (df6649cc7), F to K with 9ac008bac and L to R with 46c3925d2, before each review of this PR.
- `2-after.log`: all cases, a to z and A to R, with this head.
- `3-earlier-versions.log`: the earlier defects still show with the earlier scripts.
- `4-real-gh-behind-a-silent-proxy.log`: from an earlier head, 2dfb86af7, not run again; the reads it covers have not changed.
- `5-signal-during-the-start.log`, `6-lint.txt`.
- `bench/`: the tests, about a minute each. From a checkout of the branch:

      bench/run-cases.sh "$PWD" 4c8325f7c c45994fd1 ac25b135e dfa9ec1f4 df6649cc7 9ac008bac 46c3925d2 "$(mktemp -d)"
      bench/signal.sh "$PWD" dfa9ec1f4
      bench/real-gh.sh "$PWD" ac25b135e "$(mktemp -d)"

In the `===` lines, OK means "as expected": in files 1 and 3, the expected result is the defect (except in N, already safe). `WORK` replaces the local folder.
