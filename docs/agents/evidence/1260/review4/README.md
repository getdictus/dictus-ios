# #1260, CodeRabbit on `f78c498d` (head `4f21fa29`)

Three threads, each fixed and tested on a real Live Activity started by ActivityKit, in `HandoffIslandHoldLiveActivityTests`.

1. **Interruption settled during the refusal notice.** A warm resume pushed standby over the notice; a cold end ended the activity under it.
   - Tests: `testAWarmInterruptionEndKeepsTheRefusalOnScreen`, `testAColdInterruptionEndWaitsForTheRefusalsDwell`.
2. **Deferred voice-note alert lost.** When the engine release ended the activity after the notice, the alert never fired.
   - Test: `testAnEngineReleaseFiresTheDeferredVoiceNoteAlertBeforeEnding`.
3. **Suspension before the dwell's end.** The release takes the audio away; a background task now covers the deferred end.
   - Test: `testAnEngineReleaseKeepsTheRefusalUpThroughItsDwellThenEnds`.

## Files

Simulator « Dictus 532 » (iPhone 17 Pro, iOS 27.2), slimmed with `--except widgets,store`, then deleted. CI's timeouts were on.

- [`app-tests-green.txt`](app-tests-green.txt) — 23 hosted tests pass, second of two consecutive green runs.
- [`app-tests-red-before.txt`](app-tests-red-before.txt) — the real-activity tests, run with the three new paths disabled. The four tests above fail; the three earlier ones still pass.

## Follow-up (head `d696fbb9`): the background task outlasts `activity.end`

CodeRabbit's follow-up: both end paths released the background task before their `activity.end` task returned. The task is now released after `await activity.end`.

- Tests: `testTheBackgroundTaskIsHeldThroughTheActivityEndCall`, `testTheBackgroundTaskIsHeldThroughAColdInterruptionEnd`. They call the dwell's end directly and assert the task is still held while the end call is in flight, then released.
- [`app-tests-green-d696fbb9.txt`](app-tests-green-d696fbb9.txt) — 25 hosted tests pass, second of two consecutive green runs.
- [`background-task-red-before.txt`](background-task-red-before.txt) — both fail with `4f21fa29`'s ordering.
