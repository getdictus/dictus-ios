# #1260, CodeRabbit on `cd318c68`, head `12d790f2`

The fix is `7edea540`; `12d790f2` merges `develop` (`1e158f33`) on top. Three minor threads and two of the review's architecture findings, each tested on a real Live Activity started by ActivityKit, in `HandoffIslandHoldLiveActivityTests`:

| Finding | What went wrong | Test |
|---|---|---|
| thread 1396 | a voice-note update queued behind a slow one landed after the refusal and covered « Non inséré » | `testQueuedRingUpdatesDoNotLandOverTheRefusal` |
| thread 1476 | the alert fired at an ordinary return to standby had no hold window, so a ring update right behind replaced it | `testTheAlertFiredAtAnOrdinaryReturnToStandbyKeepsItsWindow` |
| thread 1585 | an interruption beginning during the notice ended the activity under it | `testAnInterruptionBeginningDuringTheRefusalWaitsForItsDwell` |
| thread 1585 | a cold settlement during the deferred alert's window, on standby, ended the activity under the alert | `testAColdSettlementDuringTheDeferredAlertWindowWaitsForIt` |
| architecture | a parked hand-off's final result landed on a replacement activity started after a stop | `testADeferredOutcomeDoesNotLandOnAReplacementActivity` |
| control | an ordinary result still ends at once on an interruption | `testAnInterruptionBeginningDuringAnOrdinaryResultEndsAtOnce` |

The architecture finding about a queued standby write landing over a new recording is closed by the same check as thread 1396 (a queued update is sent only on standby, on the same activity).

## Files

Simulator « Dictus 532 » (iPhone 17 Pro, iOS 27.2), slimmed with `--except widgets,store`, then deleted. CI's timeouts were on.

- [`app-tests-green.txt`](app-tests-green.txt) — 35 hosted tests pass on `12d790f2`, after the merge. Before the merge they also passed twice on `7edea540`.
- [`app-tests-red-before.txt`](app-tests-red-before.txt) — the six new tests against `cd318c68`'s `LiveActivityManager.swift` and `HandoffIslandHold.swift`: the five covering a finding fail (10 failures in total), the control passes.
