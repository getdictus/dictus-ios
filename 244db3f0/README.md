# A keyboard mic tap refused once starts nothing later (refs #933)

PR #1456, head `244db3f01005fb41565ef3146ee642339e87c544`, base develop `681c60cd95133430e3f028e71e1a45ea90ac1fd4`.

## In the simulator
iPhone 17, iOS 26.5, trimmed with simslim, French, with the real Dictus keyboard in Reminders.
- `before/`: `681c60cd`.
- `after/`: a trial copy whose `DictusApp`, `DictusKeyboard` and `DictusCore` have the same git trees as the head.

Both sides carry the same temporary change, `throwaway.py`, which is not in the branch: the microphone is simulated and the transcription is a fixed sentence that takes 36 s. The first dictation is started by the script, as if the keyboard had asked for it. The script freezes Dictus for a few seconds (`kill -STOP`), as iOS suspends an app, so that the keyboard gives up and shows its mic again. The tap on that mic is a real one.

Images read from left to right.
- `before-kbd-soon.jpg`, `after-kbd-soon.jpg`: the mic is tapped during the transcription. Before, third image: the user is back in Reminders, in the middle of the transcription. After, third and fourth: Dictus stays on "Transcription en cours…", then shows the text. Then: Reminders again, by hand, with "Coller la transcription"; Dictus's home, with "Dernière transcription" on the after side; a new tap, which starts a dictation.
- `before-kbd-late.jpg`, `after-kbd-late.jpg`: the same steps, going back to Reminders by hand later.
- `before-cold.jpg`, `after-cold.jpg`: the first tap with Dictus closed. It is accepted, and the user is sent back to Reminders on both sides.

`proof.log` says `PROOF INVALID: Dictus was relaunched` for both "before" runs: the simulator had ended Dictus in the background by the last step, the new tap. What comes before that step is not affected. The microphone did not open by itself on either side, and "Dictée en cours" staying up does not show in these runs.

## Tests
- `tests-head-244db3f0.txt`: the head, 26 of the 32 classes, 259 passed, 0 failed, 47 skipped, with the reason of each skip.
- `live-activity-head-stopped.txt`: the head, `HandoffIslandHoldLiveActivityTests` with Live Activities on, 17 of 45 passed, then stopped for lack of disk space.
- `tests-red-681c60cd.txt`: the final `LateKeyboardCancelTests` on develop, without the fix.
- `screen-tests-green-4eccf395.txt`: the 10 temporary screen tests on `4eccf395`, an earlier commit of the branch, not the head.
- `first-version-12e20b3d-earlier-tests.txt`: the first version of the fix, with an earlier version of the tests, not the final one.
- `swift-test-4eccf395.txt`: `swift test` on `4eccf395`, whose `DictusCore` is the one of the head.

## `m4/`
Commands, not replayed as written, for the checks still to run on this head.
