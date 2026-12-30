# Proofs for PR #1449 (issue #1441)

"Clear history" deletes the dictated text shared with the keyboard.

## Pushed head `f479a2a8` (contains `develop` at `130ba1ad4`)

Everything ran on this head.

| Run | Result |
|---|---|
| [ClearedDictationHandoffTests, FailedRecordingRetryTests, LateKeyboardCancelTests](f479a2a8/classes.txt) | 73 tests: 72 passed, 0 failed, 1 skipped |
| Full app suite, 1st time | [345 tests: 341 passed, **1 failed**, 3 skipped](f479a2a8/app-full-run1-red.txt) |
| `testRefundedLifetimeEndsProThroughTransactionUpdates` alone, once | [1 passed](f479a2a8/refund-alone.txt) |
| Full app suite, 2nd time | [no test ran: "The test runner hung before establishing connection."](f479a2a8/app-full-run2-no-test-run.txt) |
| Full app suite, 3rd time | [345 tests: 342 passed, 0 failed, 3 skipped](f479a2a8/app-full.txt) |
| [DictusCore](f479a2a8/core.txt) | 5618 tests: 5609 passed, 0 failed, 9 skipped |
| [Release build](f479a2a8/release.txt), iOS Simulator, keyboard included | succeeded |
| [SwiftLint strict](f479a2a8/swiftlint.txt) | 0 violations |

App tests: iPhone 17 simulator, iOS 27.2. In each full suite that ran, 2 of the passed tests hold an expected failure. The failure was in `SubscriptionRefundRevocationTests`: "timed out after 50 s: the listener receives the purchase of solutions.pivi.dictus.pro.lifetime2". The cause of that failure, and of the lost connection, is not established. `git diff 080d129e..f479a2a8` touches no purchase code. All these runs used the same build and the same simulator, never erased. It was restarted before the test alone and before the 3rd suite, not before the 2nd.

**A keyboard that comes back late** (DictusCore, `ClearedDictationTests`): [red](f479a2a8/red.txt) with the rules of `080d129e` put in the new function, 7 failures for the timer's rule and 1 for the normal ending's; [green](f479a2a8/green.txt) with the fix, 17 tests. The calls in the keyboard were read, not tested. No new video.

## Earlier head `080d129e` (contains `develop` at `130ba1ad4`)

The app tests ran on `382ae16b`. The pushed head differs from it by `PRIVACY.md` only (2 lines), which no target and no test reads. DictusCore, Release and SwiftLint ran on the pushed head.

| Run | Result |
|---|---|
| [ClearedDictationHandoffTests, FailedRecordingRetryTests, LateKeyboardCancelTests](080d129e/classes.txt) | 73 tests: 72 passed, 0 failed, 1 skipped |
| [All app tests](080d129e/app-full.txt), iPhone 17 simulator, iOS 27.2 | 345 tests: 342 passed (2 of them hold an expected failure), 0 failed, 3 skipped |
| [DictusCore](080d129e/core.txt) | 5616 tests: 5607 passed, 0 failed, 9 skipped |
| [Release build](080d129e/release.txt), iOS Simulator | succeeded |
| [SwiftLint strict](080d129e/swiftlint.txt) | 0 violations |

`testAClearWhileTheLineOfARetryIsWrittenLeavesNothingInTheJournal` [fails](080d129e/red.txt) without the fix of `382ae16b` and [passes](080d129e/green.txt) with it.

No new video: those below were not made again on this head.

## Earlier head `921e0870` (contains `develop` at `130ba1ad4`)

The app tests ran on `16e07489f`. That head differs from it by `PRIVACY.md` only, which no target and no test reads. DictusCore, Release and SwiftLint ran on `921e0870`.

| Run | Result |
|---|---|
| [ClearedDictationHandoffTests, FailedRecordingRetryTests, LateKeyboardCancelTests](921e0870/classes.txt) | 72 tests: 71 passed, 0 failed, 1 skipped |
| [All app tests](921e0870/app-full.txt), iPhone 17 simulator, iOS 27.2 | 344 tests: 341 passed (2 of them hold an expected failure), 0 failed, 3 skipped |
| [DictusCore](921e0870/core.txt) | 5616 tests: 5607 passed, 0 failed, 9 skipped |
| [Release build](921e0870/release.txt), iOS Simulator | succeeded |
| [SwiftLint strict](921e0870/swiftlint.txt) | 0 violations |

Five tests are new since `13b798d4`. Without the fixes [4 of them fail](921e0870/red.txt); with the fixes [all 5 pass](921e0870/green.txt). The fifth, `testClearHistoryLeavesTheDictationUnderWayInTheApp`, holds what must not change and passes both times.

### A "Try again" closed with the X, then "Clear history" (iOS 27.2, invented data)

| | Before the fix | With the fix |
|---|---|---|
| iPhone 17 | [video](921e0870/before-iphone-x-then-clear.mp4): the text is written in the journal after the clear | [video](921e0870/after-iphone-x-then-clear.mp4): the journal stays at 0 bytes, the next retry works |
| iPad Pro 13-inch | [video](921e0870/before-ipad-sidebar.mp4): the same, and while the retry runs its screen covers the sidebar | [video](921e0870/after-ipad-x-then-clear.mp4): the journal stays at 0 bytes |

The "after" videos were made on `0aac0455d`, whose app code is the same as that of `921e0870`. The retry was slowed down on purpose by a local change, never committed. The journal is a file: its size was read beside the videos and does not show in them. VoiceOver and the iPad keyboard shortcuts were not tried.

## Earlier head `13b798d4`

| Run | Result |
|---|---|
| [FailedRecordingRetryTests, LateKeyboardCancelTests, ClearedDictationHandoffTests](13b798d4/classes.txt) | 67 tests, 0 failures, 1 skipped |
| [All app tests](13b798d4/app-full.txt), iPhone 17 simulator, iOS 27.2 | 339 tests, 0 failures, 3 skipped, 2 expected failures |
| [DictusCore](13b798d4/core.txt) | 5616 tests, 0 failures, 9 skipped |
| [Release build](13b798d4/release.txt), iOS Simulator | succeeded |
| [SwiftLint strict](13b798d4/swiftlint.txt) | 0 violations |

`testClearHistoryDeletesTheAudioOfASmartModeThatFailed` [fails](13b798d4/new-test-mutant-red.txt) when `clearHistory()` no longer deletes the recordings, and [passes](13b798d4/new-test-restored-green.txt) with the line back. Both runs were made at `2e673f8f`, before the last merge of `develop`.

The sections below are older runs, on the heads they name.

## Tests, red then green

| | Before the fix | After the fix |
|---|---|---|
| DictusCore | [red-core.txt](red-core.txt): 15 tests fail | [green-core.txt](green-core.txt): whole suite, 5592 tests, 0 failures, 9 skipped |
| App | [red-app.txt](red-app.txt): 11 tests fail, and [1 more](red-app-report-after-clear.txt), the case found in the review of #1369 | [green-app.txt](green-app.txt): 5 classes, 107 tests, 0 failures, 0 skipped |

- `testWithoutAClearTheTimerDoesWhatItDid` was red only because the old timer wrote to the Live Activity directly, where a test could not read it.
- The green runs were made at `3335bcd07`, whose files are identical to the earlier head `d73a3cd3e`.
- In `red-app.txt`, 45 Live Activity tests were skipped (widgets turned off on that simulator). They run in `green-app.txt`.

## Simulator, before and after (iOS 26.5)

The keyboard is suspended while it has the text, the history is cleared, then the keyboard resumes.

| Run | Result |
|---|---|
| [Before](simulator-before.txt) | The journal goes from 0 to 733 bytes with the whole sentence, and the sentence is back in `lastPolishedTranscription` |
| [After](simulator-after.txt) | The journal stays at 0 bytes, no text left |
| [Control, history not cleared](simulator-control-no-clear.txt) | The text is kept, as it should be |
| [Refused, then cleared](simulator-refused-then-cleared.txt) | The refused text is deleted |

- "Before" ran on an earlier head of #1369. The `historyClearedAt` key it shows belonged to that head and no longer exists.
- "After" ran on `6523bd84f`. The merges made since do not change the code of this fix.
- Screens, after the fix: [Home after a relaunch](after-1-home-relaunched.png), [another field gets nothing](after-2-other-field.png), [the next dictation is typed once](after-3-next-dictation.png).

## The "Clear history" row, keyboard not suspended (`d73a3cd3e`)

The dictation is typed in Safari, then the history is cleared in Settings. DictusApp is not relaunched: its process id is the same before and after.

| | Before the clear | After the clear | Journal |
|---|---|---|---|
| With Dictus Pro (trial running) | [row active](case1-pro-before.png) | [row greyed out](case1-pro-after.png) | [446 bytes, then 0](case1-pro.txt) |
| Without Dictus Pro (trial ended) | [row active](case1-nopro-before.png) | [row gone](case1-nopro-after.png) | [454 bytes, then 0](case1-nopro.txt) |

The trial was ended with the Debug button "End the trial now".

## A clear that waits for a suspended keyboard (already on `develop`)

[This screen](lock-clear-waiting-for-suspended-keyboard.png) was first published here as "history cleared". That was wrong: the row is still red because the clear had not finished. The number had already moved, but the journal still held 1560 bytes ([log](lock-clear-waiting-for-suspended-keyboard.txt)). The keyboard had been suspended by force, most likely while it held the lock on the polish journal. Once the keyboard resumed, the journal went to 0 bytes. The wait on that lock is inferred from the log, not measured.

## Not proven

- The dictations were injected at the hand-off: no microphone, no transcription.
- The suspension of the keyboard was forced.
- The simulator has no Apple Intelligence. The new Live Activity sentence was checked by tests, not seen on screen.
- Nothing was run on an iPhone.
