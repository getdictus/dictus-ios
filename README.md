# Proofs for #1457

Commits: old behaviour `86973de2`, fix `cc696124`, head `92abd9ee`, develop `1577e239`. Local paths are replaced by `<scratch>` and `<worktree>`.

## tests/
- `red-*.txt`: new tests with the old behaviour. `green-*.txt`: same tests with the fix.
- `unbounded-*.txt`: the fix with its second rule not limited to a recording (`unbounded-rule.py`).
- `24-cases-*.txt`: six orders x recording or transcribing x engine on or off. `matrix.py` is the temporary change that pretends the engine runs.
- `swift-test-92abd9ee.txt`, `app-tests-92abd9ee.txt`: full suites on the head.
- `store-*.txt`: the three purchase tests, head and develop, standard and slimmed simulator.

## sim/
Real keyboard in Reminders, iPhone 17, iOS 26.5, two passes each: `before` is develop, `after` is the head.
Dictus is frozen with `kill -STOP` during a recording, the keyboard gives up, then the mic is tapped.
`throwaway.py` is the temporary change that simulates the microphone and the sign of life. `proof.sh` runs the scenario.
