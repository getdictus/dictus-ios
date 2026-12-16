# Evidence for the review of #1260 (head `de44b48d`)

Not for merge. Simulator « Dictus 532 »: iPhone 17 Pro, iOS 27.2, Xcode 27.2, slimmed with `--except widgets,store`, deleted after the captures. The driver is the same temporary hosted test as before ([`Proof532Tests.swift`](Proof532Tests.swift), never committed to the PR), run by [`drive.sh`](drive.sh), with Settings in front.

## Thread 2: where the text is, without a long press

The refused ending's update now carries a Live Activity alert, so the system expands the island by itself. Nothing touched the screen in this run.

![refused, alert-expanded](refused-alert-expanded.png)

Video: [refused-alert.mp4](refused-alert.mp4). The expanded island shows « Non inséré » with « Texte gardé dans Dictus, pas inséré » and the text for the 4 s dwell, then goes back to « Actif ».

### Lock Screen

The device was locked with `axe button lock`. The refusal's alert lights it on the banner:

![lock screen](lock-screen.png)

Video: [lock-screen.mp4](lock-screen.mp4). The « Autoriser les activités en direct de Dictus ? » prompt under the banner is iOS's one-time permission on a fresh device. It is not part of Dictus.

## Threads 1 and 3: red before, green after

- [`app-tests-red-before.txt`](app-tests-red-before.txt): `PolishHandoffDisplayConcludedTests` with the early signal handled as before the fix, i.e. as `polishDidFinish`. The card keeps the raw on both the refusal and the insertion. 2 tests fail; the other 2 (stale token, newer dictation) pass both ways.
- [`dictuscore-red-before.txt`](dictuscore-red-before.txt): the DictusCore rules reverted. The voice-note test (thread 3), the alert test (thread 2) and the final-post test (thread 1) fail.
- [`app-tests-green.txt`](app-tests-green.txt): with the fix, `PolishHandoffDisplayConcludedTests` (4) and `RefusedInsertionLiveActivityTests` (6) give 10 passed. `swift test` gives 5,012 tests, 0 failures.

## Not shown

The early-signal path driven by a real keyboard leaving a real field during a real polish. That is the device test in the PR.
