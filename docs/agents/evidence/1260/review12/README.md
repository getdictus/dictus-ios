# #1260, CodeRabbit on `9dcf5c19`, commit `ff700d2a`

| Finding | What went wrong | Test |
|---|---|---|
| 1472 | a deferred alert whose ActivityKit call returned after a newer deferred alert was queued replaced the newer alert's hold, and scheduled a layout reset that cleared the newer alert's layout | `testAnOlderDeferredAlertsReturnLeavesANewerAlertAlone` (new, red before) |
| architecture note | a voice note alert whose batch was discarded while it waited in the queue was still sent: the generation was only compared on a rejected write | `testADiscardedBatchsQueuedAlertIsNotSent` (new, red before) |
| 630 | the test of two dictations in a row passed even if both results were dropped | `testAnOlderRefusalIsNotSentOverTheNextDictationsResult` now also checks the second result is shown, then standby |
| 661 | a fixed 300 ms wait aimed the write delay at whichever write came next | `testTheDeferredAlertWindowAndItsEndWaitForItsWrite` targets the deferred alert's write |
| 557 | the queue delay ran before the parked standby write, which was then dropped by its phase check instead of being in flight | `testTheRefusalWaitsForAParkedStandbyWriteInFlight` delays the parked write's own return |

`slowNextVoiceNoteWriteForTests(_:context:)` now targets the next write of a context (`ready`, `alert-after-handoff`, `standby-awaitingOutcome`, ...), so each test delays exactly the write it means. It is test-only code in the app, like `delayVoiceNoteQueueForTests`.

The discarded-batch test pushes the new batch's ring right after the discard, as `VoiceNoteIslandDriver.arrived` does. Without that push, a later ordinary write could carry the old alert's layout flag, which the real driver replaces at once.

## Files

Simulator `fix/532-refused-insertion-feedback` (iPhone 17 Pro, iOS 27.2), slimmed with `--except widgets`, then deleted. CI's timeouts were on.

- [`app-tests-red-before.txt`](app-tests-red-before.txt) — the 2 new tests against `9dcf5c19`'s `LiveActivityManager.swift` with only the seam change: both fail (the newer alert's layout cleared; the discarded batch's alert sent).
- [`app-tests-green.txt`](app-tests-green.txt) — all of `DictusAppTests` on `ff700d2a`, twice in a row: 59 tests, 0 failures each time, including `HandoffIslandHoldLiveActivityTests` (33), `PolishHandoffDisplayConcludedTests` (10) and `RefusedInsertionLiveActivityTests` (6). The two StoreKit suites were excluded locally (StoreKit's daemon is off on the slimmed simulator).
- [`ci-storekit-suites.txt`](ci-storekit-suites.txt) — CI run 50075470471 on `9dcf5c19` ran them: `SubscriptionForegroundRefreshTests` 1 test and `SubscriptionRefundRevocationTests` 2 tests (including `testRefundedYearlySubscriptionEndsProThroughTheListeners`), 0 failures.

DictusCore is unchanged, so `swift test` was not rerun.
