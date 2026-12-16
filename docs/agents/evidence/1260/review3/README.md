# #1260, third review (head `f78c498d`)

Two threads from the follow-up review on `868ef2f1`.

1. **Blocking.** With « Délai d'inactivité » on « Immédiatement » and no voice note running, the engine release (`dictusWarmStateReleased`) ended the Live Activity under the refusal notice.
2. **Minor.** Parking the pill could fire a deferred voice-note alert in the middle of the polish.

## What these files show

All runs: simulator « Dictus 532 » (iPhone 17 Pro, iOS 27.2), slimmed with `--except widgets,store`, then deleted. CI's timeouts were on.

- [`app-tests-green.txt`](app-tests-green.txt) — 20 hosted tests pass on `f78c498d`:
  - `HandoffIslandHoldLiveActivityTests` (4). These run against a **real** Live Activity started by ActivityKit, not a recorder. They ran on this simulator; none skipped.
  - `PolishHandoffDisplayConcludedTests` (10).
  - `RefusedInsertionLiveActivityTests` (6).
- [`app-tests-red-before.txt`](app-tests-red-before.txt) — the same real-activity tests, run with the previous handler (`endActivityForWarmStateRelease` on release) and the previous `isDictationShowing`:
  - 3 of 4 fail;
  - `HandoffIslandHoldLiveActivityTests.swift:56` is the activity ended under the notice;
  - lines 88 and 104 are the parked pill not holding voice-note alerts;
  - the ordinary result's immediate end passes in both runs.

What a simulator cannot show: the alert sound, and a real Immediately release after a real refusal. Both are in Pierre's test.
