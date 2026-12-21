# Proof for PR #1325 (refs #899)

Head tested: `e5faacdd` (code), `dbaf6380` adds only the feature-map note.

- `tests/msrv-reset-and-stale-cancel-tests.txt`: `swift test --filter "AudioSessionActivationRunTests|AudioSessionActivationPolicyTests|KeyboardDictationRequestTests"`, 44 tests, 0 failures. Includes the msrv-then-reset cases (`testALateResetStartsTheDictationTheKeyboardStillWaitsFor`, `testAResetAfterTheRetryLetsTheFirstDictationRecord`) and the new stale-cancel replay (`KeyboardDictationRequestTests`).
- `tests/full-suite-summary.txt`: the full `swift test` result.
- `simulator-smoke/`: unchanged `scripts/simulator-smoke-test.sh`, SMOKE PASS.
- `simulator-replay/`: attempt 2 replayed (`smoke-899-stale-cancel.sh`, a copy of the smoke test with DictusApp frozen by SIGSTOP, a cancel posted, mic tapped, DictusApp thawed). `report.txt` ends in SMOKE PASS; `evidence.log` and `dictus_debug.after-tap.log` show `staleCancelCleared`, `cancelIgnored reason=flagFalse`, `<KBD> statusChanged from=requested to=failed`, and no `from=requested to=idle`.
