# #1260, CodeRabbit on `4957d1e6`, head `ac7049f7`

| Thread | What went wrong | Test |
|---|---|---|
| 1479 | a deferred alert dropped because its activity went away released the hold of the replacement's deferred alert, so a ring update went out right behind that alert | `testADroppedAlertLeavesTheReplacementsHoldAlone` |
| 1488 | an older alert's layout reset ran while a newer deferred alert waited in the queue, cleared its flag and landed right behind it | `testAnOlderLayoutResetDoesNotRunWhileALaterAlertWaits` |
| 402 (tests, follow-up) | three waits on `activity.end` and the background task still slept 1 s | they poll; no red-before, it removes a flake |

Queue waits are made deterministic with the test-only `delayVoiceNoteQueueForTests`.

## Files

Simulator « Dictus 532 » (iPhone 17 Pro, iOS 27.2), slimmed with `--except widgets,store`, then deleted. CI's timeouts were on.

- [`app-tests-green.txt`](app-tests-green.txt) — 43 hosted tests pass on `ac7049f7` (twice in a row).
- [`app-tests-red-before.txt`](app-tests-red-before.txt) — each new test with only its own fix reverted. The first never sees the replacement's alert: the update no longer held replaces it at once. The second sees the alert's layout cleared by the older reset.
