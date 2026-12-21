# Proof for PR #1329 (issue #1327)

Head tested: `253342e8` (no 20 s hold; back to the built-in microphone after each dictation). Simulator: iPhone 17, iOS 26.5, Debug build, Small (quantized) model, room silent.

## Second start without opening Dictus

![Three starts](1-first-start-opens-dictus-next-two-do-not.png)

Bluetooth chosen, no headset. Left: the first start opens Dictus. Middle and right: the next two, screen captured right after the tap; Safari never leaves the screen.

![Slow switch](2-slow-switch-keyboard-waits-then-records.png)

Fake headset with a 1.5 s link: the keyboard waits on « Démarrage… » past its 500 ms fallback, then records. The fake headset is a throwaway library injected in the simulator (`fake-headset-library.m`), not in the PR.

`simulator-log-new-approach.txt`: the log lines of both, plus a simulated `'!int'` refusal that falls back to opening Dictus.

One run of the fake-headset sequence ended in a SIGSEGV right after the simulated refusal, while DictusApp was coming to the front. No crash report was written. 28 more refusals (4 of them without the fake route) did not reproduce it. Cause unknown.

## Swipe-back drawing

From the first version of this PR (`92a144e4`, iPhone 15 Pro Max, iOS 27.2); that code has not changed since.

| | Old rule | New rule |
|---|---|---|
| Corner reading forced to zero, as on the device | ![before](swipe-back-before-forced-zero.png) | ![after](swipe-back-after-forced-zero.png) |
| Real simulator reading (`radii=55,55,55,55`) | ![real before](swipe-back-simulator-real-before.png) | ![real after](swipe-back-simulator-real-after.png) |

The simulator reports the real radius and never showed the square drawing, so the first row forces the reading to zero (temporary local patch, not in the PR) to show what Pierre saw and what the new rule draws instead. That the device read zero is inferred from the drawing; the new `windowShapeReported` log line will show it on the next device log.

## Tests

- `swift-test-full.txt`: `DictusCore`, 5,347 tests, 9 skipped, 0 failures, with the decision-rule tests listed.
- `app-tests-all.txt`: all of `DictusAppTests`, 103 tests, 0 failures (iOS 27.2).
- `smoke-test.txt`: `scripts/simulator-smoke-test.sh`, pass.

## Device only

Whether iOS lets a mixing session move to HFP from the background, how long that takes, and the music coming back in A2DP need real AirPods.
