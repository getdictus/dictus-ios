# Proofs for #1432 (issue #1428)

iPhone 17 simulator, iOS 27.2, Debug. Test lines of the `xcodebuild` logs; local paths shortened.

| File | Code under test |
|---|---|
| `1-red-develop.log` | `develop` 007decd2b + the two new tests: the ring comes back |
| `2-variant-dictation-token.log` | the updates tied to `dictationGeneration` (not kept, `variant-token.diff`) |
| `3-variant-without-layout-line.log` | the fix without its line on the alert's layout (not kept) |
| `4-green-fix.log` | the fix, same tests |
| `5-live-activity-classes.log` | the fix, the 3 Live Activity classes |
| `6-new-tests-x8.log` | the fix, the two new tests 8 times |

Logs 2 to 6 name HEAD 347b895a3, the commit of the tests: the app file was not committed yet. For 4 to 6 it was
the one of 78e09ddb0.

## After the review (test only, 7268ea531d15d0eaaa87829cd228577642a51980)

| File | Code under test |
|---|---|
| `7-red-hold-bypassed.log` | the alert's hold removed locally: the new check fails |
| `8-red-without-layout-line.log` | the fix without its line on the alert's layout: the layout check still fails |
| `9-green-x8.log` | the app file as committed, both tests 8 times |
| `10-live-activity-classes.log` | the 3 Live Activity classes |

The logs name the HEAD before the test commit; the test file was the one committed as 7268ea531d15d0eaaa87829cd228577642a51980.

## The wait between two tests (test only, 532020d91e144bb4a0138da3c0893955551b3230)

`11-hold-class-30s-drain.log`: the app file as committed, the whole `HandoffIslandHoldLiveActivityTests` class.
The log names the HEAD before the commit; the test file was the one committed as 532020d91e144bb4a0138da3c0893955551b3230.
