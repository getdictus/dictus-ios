# Mic tap during a "Réessayer" (refs #933)

Simulator iPhone 17, iOS 26.5. "before" = develop `4800009ac59970826e9dba9e1dc02ac89823c547`. "after" = `6896ffa4e8dc3de06c7625f14b5061714fab9abe`.
Both sides carry a temporary change that is not in the branch: the retry lasts 40 s and returns a fixed sentence.

## before: the 4th run is the valid one
One launch, same process from start to end (pid 84189).
- 21:14:23 the retry starts, then Safari comes to the front.
- 21:14:30 the keyboard's request is opened: the start is refused, "Dictée en cours" comes up (`3-…png`).
- 21:15:04 the retry ends normally. The screen is still up (`4-…png`), also 5 s later (`5-…png`).
- The next tap is accepted (`7-…png`), then stops on `No model downloaded`: no model is installed there.

## Why the first three runs do not count
1. The Pro trial announcement covered "Réessayer", so no retry ran; and the script wrote the request's date with too little precision, so Dictus treated the request as over.
2. iOS had closed Dictus in the background before the request was opened: Dictus started again from zero, with no retry running.
3. Same as run 2; the script now stops when the process has changed.

For the 4th run, the request is written first and its URL is opened right after Safari, before iOS closes Dictus.

## after: first run, valid
One launch, same process (pid 94383).
- 21:30:43 the retry starts. 21:30:51 the keyboard's request is opened: the start is refused, the retry stays on screen (`3-…png`).
- 21:31:24 the retry ends, its text is on screen (`4-…png`, `5-…png`).
- 21:31:37 the next tap is accepted (`dictationStarted`) and "Dictée en cours" comes up (`7-…png`), then stops on `No model downloaded`, as before.

`log.txt` is in UTC, one hour behind the times above. `tests-red.txt`: the tests without the fix, first run; `testAMicTapDuringARetryDoesNotLoseItsText` is red there because of a defect in the test (16-bit rounding), corrected since: `tests-guard.txt`. `tests-green.txt`: with the fix.
