# #1260, GPT review on `d7901cb9`, commit `ffb211ff`

| Thread | What went wrong | Test |
|---|---|---|
| 1215 (blocking) | with the queue held, dictation A's queued result could be sent once dictation B had recorded and finished on the same activity: phase and activity ID matched A's write again | `testAnOlderRefusalIsNotSentOverTheNextDictationsResult` |
| 1225 (minor) | the queue's `settled` callback ran before the awaited ActivityKit update, so the refusal's dwell (and the end waiting for it) could run out while the write was still suspended | `testTheRefusalsDwellAndDeferredEndWaitForItsWrite` |
| same defect, found in the audit | the deferred voice note alert's 4 s window, and the end waiting for it, started from the same early callback | `testTheDeferredAlertWindowAndItsEndWaitForItsWrite` |

A suspended write is simulated by `slowNextVoiceNoteWriteForTests(_:)`: the next write sent from the queue lands, then returns that many seconds later. The first test also holds the queue for 3 s with `delayVoiceNoteQueueForTests`.

`LiveActivityWaveform.swift` takes the waveform downsampling, unchanged, so `LiveActivityManager.swift` stays under SwiftLint's 1000-line limit.

## Files

Simulator `fix/532-refused-insertion-feedback` (iPhone 17 Pro, iOS 27.2), slimmed with `--except widgets`, then deleted. CI's timeouts were on.

- [`app-tests-red-before.txt`](app-tests-red-before.txt) — the 3 tests against `d7901cb9`'s `LiveActivityManager.swift`, with only the test seam added: all 3 fail (A's refusal shows over B's result; the activity is ended while the refusal's write, then the alert's, is still in flight).
- [`app-tests-green.txt`](app-tests-green.txt) — all of `DictusAppTests` on `ffb211ff`, twice in a row: 57 tests, 0 failures each time. That includes the 47 tests of #532 (`HandoffIslandHoldLiveActivityTests` 31, `PolishHandoffDisplayConcludedTests` 10, `RefusedInsertionLiveActivityTests` 6). The two StoreKit suites were skipped: the simulator's StoreKit daemon was disabled, and `testRefundedYearlySubscriptionEndsProThroughTheListeners` is #1284's.

DictusCore is unchanged in this commit, so `swift test` was not rerun (5,204 tests, 0 failures on `d7901cb9`, see [review10](../review10/swift-test.txt)).
