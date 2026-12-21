# Proof for PR #1325 (refs #899)

Code tested at `26d56619` (request-id rule; an honoured late cancel publishes the newer request's `requested` in its own single write, after three CodeRabbit passes). The first version of the fix (`e5faacdd`, keyboard clearing the flag) is in this branch's history.

- `tests/msrv-reset-and-stale-cancel-tests.txt`: `swift test --filter "AudioSessionActivationRunTests|AudioSessionActivationPolicyTests|KeyboardDictationRequestTests"`, 0 failures. Includes the msrv-then-reset cases (`testALateResetStartsTheDictationTheKeyboardStillWaitsFor`, `testAResetAfterTheRetryLetsTheFirstDictationRecord`), attempt 2 (`testTheCaptureTimelineKeepsTheNewTap`) and CodeRabbit's two sequences (`testStopThenCancelThenMicStillCancelsTheTranscription`, which also checks the newer tap's parked start is retried, `testACancelOnAStartStillPreparingItsMicrophoneIsHonoured`).
- `tests/full-suite-summary.txt`: the full `swift test` result.
- `simulator-smoke/`: unchanged `scripts/simulator-smoke-test.sh`, SMOKE PASS.
- `simulator-replay/`: attempt 2 replayed (`smoke-899-stale-cancel.sh`: DictusApp frozen by SIGSTOP, a cancel for request OLD1 posted, mic tapped, DictusApp thawed). `report.txt` ends in SMOKE PASS; `evidence.log` shows `cancelIgnored details=reason=superseded cancelled=OLD1 latest=…`, `<KBD> statusChanged from=requested to=failed`, and no `from=requested to=idle`.
