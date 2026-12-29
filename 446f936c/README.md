# #1453 at `446f936c0852d1d0d95d90c45c6a0751cbc49ecc`

The Release build of this head succeeds: `release-446f936c.txt`.

Head = the correction `1aa015ec` + develop `17e7fe0b` + develop `0a50d74b`.

| File | What | Commit |
|---|---|---|
| `tests-red-5730d8bf.txt` | the new test without the correction: only `testAMicTapInNotesDuringARetryDoesNotLeaveTheRetry` is red | `5730d8bf` |
| `tests-green-6ac4ccbe.txt` | the app tests with the correction: 99 of 99 | `6ac4ccbe` |
| `tests-stopped-446f936c.txt` | the same tests on the head, stopped before the end for lack of disk space: no verdict, the iOS job runs them | `446f936c` |
| `swift-test-446f936c.txt`, `swiftlint-446f936c.txt` | end of `swift test` and of SwiftLint | `446f936c` |
| `hostReturn.txt` | the return to the host app, before and after | see below |
| `before.jpg`, `after.jpg`, `after-back.jpg` | the captures of each run, side by side | see below |

## The simulator runs
iPhone 17, iOS 26.5, real Dictus keyboard in Reminders (Notes is not on the simulator). `run.sh` is the script. `throwaway-slow-retry.patch` is a temporary change that is not in the branch: a retry of 36 s, a fixed sentence, a background task. Dictus is frozen from the Mac, as iOS suspends it, and resumed just before the tap. Logs are in UTC.

They were made on `6896ffa4` (before) and `6ac4ccbe` (after), and not again on `446f936c`: the merge in between brings no change to the files of this PR other than the feature map.

- **before**: 21:06:36, the tap opens Dictus; 21:06:37, Dictus sends the user back to Reminders, during the retry. "Démarrage..." until 21:06:53. Same process throughout.
- **after**: 21:15:00, the request is refused, no return; Dictus stays in front until the end of the retry (21:15:21). The simulator then closed Dictus, so the next tap started a new process.
- **after-back**: the user goes back by hand at 21:13:28; "Démarrage..." until 21:13:33. Same process.

A first "before" run does not count and is not here: Dictus had not been frozen, so the keyboard kept "Transcription..." and had no mic, then the simulator closed Dictus.
