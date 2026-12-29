# Proofs for PR #1449 (issue #1441)

"Clear history" deletes the dictated text shared with the keyboard.

## Tests, red then green

| | Before the fix | After the fix |
|---|---|---|
| DictusCore | [red-core.txt](red-core.txt): 15 tests fail | [green-core.txt](green-core.txt): whole suite, 5592 tests, 0 failures, 9 skipped |
| App | [red-app.txt](red-app.txt): 11 tests fail, and [1 more](red-app-report-after-clear.txt), the case found in the review of #1369 | [green-app.txt](green-app.txt): 5 classes, 107 tests, 0 failures, 0 skipped |

- `testWithoutAClearTheTimerDoesWhatItDid` was red only because the old timer wrote to the Live Activity directly, where a test could not read it.
- The green runs were made at `3335bcd07`, whose files are identical to the pushed head `d73a3cd3e`.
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
- Screens, after the fix: [history cleared](after-1-after-clear.png), [Home after a relaunch](after-2-home-relaunched.png), [another field gets nothing](after-3-other-field.png), [the next dictation is typed once](after-4-next-dictation.png).

## Not proven

- The dictations were injected at the hand-off: no microphone, no transcription.
- The suspension of the keyboard was forced.
- The simulator has no Apple Intelligence. The new Live Activity sentence was checked by tests, not seen on screen.
- Nothing was run on an iPhone.
