# #1260, GPT review on `ac7049f7`, head `d7901cb9`

The fix is `9982ee9d`; `d7901cb9` merges `develop` (`db6db258`) on top. Its only conflict was the ID count line of `.claude/skills/verify-dictus-ios/features/README.md`: develop's sentence, counted again with this branch's `live-activity.not-inserted` row (154 sub-features, 238 IDs).

| Thread | What went wrong | Test |
|---|---|---|
| 687 (blocking) | the early signal's parked standby write and the final refusal ran in independent tasks, so a standby write in flight could land after the refusal and collapse its expansion | `testTheRefusalWaitsForAParkedStandbyWriteInFlight` |
| 1233 (minor) | a dropped voice-note alert re-armed the pending flag unconditionally, so a replacement's alert already fired played again at the next return to standby | `testADroppedAlertLeavesTheReplacementsHoldAlone`, extended to the next return to standby |

The standby write in flight is simulated by `delayVoiceNoteQueueForTests(2)`, which holds the serialized queue as a slow ActivityKit would. `testTheDeferredAlertWindowStartsWhenTheAlertIsSent` now uses the same seam instead of a flood of 200 updates: it failed once while another build loaded the Mac.

## Files

Simulator « Dictus 532 » (iPhone 17 Pro, iOS 27.2), slimmed with `--except widgets,store`, then deleted. CI's timeouts were on.

- [`app-tests-green.txt`](app-tests-green.txt) — 44 hosted tests pass on `d7901cb9`, after the merge. Before it, they passed twice in a row on `9982ee9d`.
- [`app-tests-red-before.txt`](app-tests-red-before.txt) — both tests against `ac7049f7`'s `LiveActivityManager.swift`: the refusal is back on standby before its 4 s (its dwell ran from the post, the write was not serialized), and the same batch alerts twice.
- [`swift-test.txt`](swift-test.txt) — `cd DictusCore && swift test` on `d7901cb9`.
