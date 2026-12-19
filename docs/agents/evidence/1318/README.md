# Media services reset during a Live Activity (#1292)

Debug hosted XCTest on iOS 27.2 Simulator, with widget services enabled. The three tests call `postMediaServicesReset()` in `HandoffIslandHoldLiveActivityTests`. This posts the same notification and cause as the engine without first calling `handleInterruptionBegan()`. It does not restart the audio server. ActivityKit runs in the foreground test host, so the evidence is the simulator log.

## Results

- [Red](red.txt) on `f0335a60`. Both protected activities disappeared early. Plain standby passed.
- [First run](timing-before.txt) on `f0c36c29`. The deferred alert lasted its full window. The assertion at line 767 ran before the asynchronous end call returned and released the background task.
- [Rerun](recheck.txt) on `f0c36c29`. All three reset tests passed. ActivityKit lost the foreground later in the suite, so [nine remaining tests](remaining.txt) ran separately. All 38 passed across the two runs.
- [Final run](green.txt) on `d0da48d4`. The test now waits for both cleanup conditions within its original deadline. App code is identical to `f0c36c29`.

## Reading the simulator logs

Match the activity IDs in [ActivityKit](activitykit.txt) to the app's `liveActivityStarted` lines in [the rerun](recheck.txt). Use timestamps within each log, since the two clocks differ slightly.

| Scenario | Activity ID prefix | Manager log, local time |
| --- | --- | --- |
| Deferred alert | A3D5AC66 | Deferred at 10:39:41.859, ended at 10:39:45.833 |
| Non inséré | 3112DEE1 | Ready at 10:39:46.568, deferred at 10:39:46.876, ended at 10:39:50.643 |
| Plain standby | 41EF912A | No deferral. Ended at 10:39:52.461, 0.504 s after activity creation including the 0.5 s setup delay |

The hosted suite uses the DictusApp scheme with `-only-testing:DictusAppTests/HandoffIslandHoldLiveActivityTests` and `-only-testing:DictusAppTests/MediaServicesResetEndingTests`. Logs are filtered to remove build output and unrelated app messages.
