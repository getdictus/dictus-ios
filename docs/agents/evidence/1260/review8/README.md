# #1260, CodeRabbit follow-ups on `0576f2b6`, head `4957d1e6`

Two follow-ups on resolved threads:

| Thread | What went wrong | Test |
|---|---|---|
| 1452 | the deferred alert held other updates for 4 s from when it was queued; behind a longer queue, a held ring update went out right behind the alert and took its expansion away | `testAnUpdateStaysHeldThroughALongQueueWait` |
| 402 (tests) | three completion checks still slept a fixed time | they poll; no red-before, it removes a flake |

The long queue wait is made deterministic by `delayVoiceNoteQueueForTests(5)`, a test-only method that holds the voice-note queue as a slow ActivityKit would (800 serialized updates drain in well under a second on the simulator).

`LiveActivityManager.swift` reached swiftlint's 1,000-line file limit: the `PolishHandoffIsland` protocol and the refusal's alert moved, unchanged, to `DictusApp/PolishHandoffIsland.swift`.

## Files

Simulator « Dictus 532 » (iPhone 17 Pro, iOS 27.2), slimmed with `--except widgets,store`, then deleted. CI's timeouts were on.

- [`app-tests-green.txt`](app-tests-green.txt) — 41 hosted tests pass on `4957d1e6` (passed twice in a row).
- [`app-tests-red-before.txt`](app-tests-red-before.txt) — the new test with only the hold change reverted (the hold back to 4 s from the queueing, no re-timing of the held update): the alert is never seen as alerting, because the held update lands right behind it and replaces it.
