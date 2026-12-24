# Proof for the mic tap lost while DictusApp releases the microphone (issue #1381, PR #1390)

![Before on the left, after on the right](before-left-after-right.png)

About 7 seconds after the second mic tap, release lengthened by 0.7 s. Left: the keyboard is back at rest, nothing records. Right: the second dictation records.

## Conditions

- iPhone 17 simulator, iOS 26.5, Whisper Small, inactivity delay « Immédiatement », Dictus keyboard in Safari.
- Both builds are develop `ecd64cb9` plus the fix; "before" has the fix's three call sites taken out.
- **The release is lengthened.** `replay/no-mic.m`, a throwaway library linked into a copy of the app, adds 0.7 s or 2 s to the closing of the audio session. Untouched, it takes 38 to 183 ms here.
- **No microphone is opened.** The same library fakes the audio engine's start and feeds it a synthesized sentence. The app aborts if the sentence is missing.

Each attempt (`replay/replay-1381.sh`): dictate, go back to Safari, tap ✓, then tap the mic once the release begins (`replay/tap-in-release.py`).

## Results

`shared=` is the App Group status when the audio session had just closed: `requested` means the second tap landed inside the release. `keyboardDroppedToIdle` means the keyboard lost its request.

Before:

```
slow-1: LOST keyboardDroppedToIdle=yes tapDelay=0.8s ownMs=85 addedMs=2000 shared=requested
natural-1: RECORDED keyboardDroppedToIdle=no tapDelay=0s ownMs=74 addedMs=0 shared=ready
natural-2: RECORDED keyboardDroppedToIdle=no tapDelay=0s ownMs=179 addedMs=0 shared=ready
slow-2: RECORDED keyboardDroppedToIdle=no tapDelay=1.6s ownMs=81 addedMs=2000 shared=ready
slow-3: RECORDED keyboardDroppedToIdle=yes tapDelay=0.4s ownMs=42 addedMs=2000 shared=requested
slow-4: LOST keyboardDroppedToIdle=yes tapDelay=0.8s ownMs=83 addedMs=2000 shared=requested
slow-5: LOST keyboardDroppedToIdle=yes tapDelay=1.1s ownMs=77 addedMs=2000 shared=requested
mid-1: LOST keyboardDroppedToIdle=yes tapDelay=0s ownMs=83 addedMs=700 shared=requested
mid-2: LOST keyboardDroppedToIdle=yes tapDelay=0s ownMs=80 addedMs=700 shared=requested
mid-3: LOST keyboardDroppedToIdle=yes tapDelay=0s ownMs=85 addedMs=700 shared=requested
natural-3: RECORDED keyboardDroppedToIdle=no tapDelay=0s ownMs=181 addedMs=0 shared=ready
natural-4: RECORDED keyboardDroppedToIdle=no tapDelay=0s ownMs=77 addedMs=0 shared=ready
```

After:

```
slow-1: RECORDED keyboardDroppedToIdle=no tapDelay=0.4s ownMs=183 addedMs=2000 shared=requested
slow-2: RECORDED keyboardDroppedToIdle=no tapDelay=0.8s ownMs=73 addedMs=2000 shared=requested
slow-3: RECORDED keyboardDroppedToIdle=no tapDelay=1.1s ownMs=182 addedMs=2000 shared=requested
slow-4: RECORDED keyboardDroppedToIdle=no tapDelay=0.8s ownMs=38 addedMs=2000 shared=requested
mid-1: RECORDED keyboardDroppedToIdle=no tapDelay=0s ownMs=78 addedMs=700 shared=requested
mid-2: RECORDED keyboardDroppedToIdle=no tapDelay=0s ownMs=77 addedMs=700 shared=requested
mid-3: RECORDED keyboardDroppedToIdle=no tapDelay=0s ownMs=178 addedMs=700 shared=requested
natural-1: RECORDED keyboardDroppedToIdle=no tapDelay=0s ownMs=74 addedMs=0 shared=ready
natural-2: RECORDED keyboardDroppedToIdle=no tapDelay=0s ownMs=69 addedMs=0 shared=ready
natural-3: RECORDED keyboardDroppedToIdle=no tapDelay=0s ownMs=80 addedMs=0 shared=ready
```

- Taps inside the release: 6 of 7 lost before, 0 of 7 after. `slow-3` before recorded because the keyboard had already opened DictusApp by URL.
- With nothing added, no tap landed inside the release, before or after. Those attempts only show that an ordinary quick second tap still records.

The log of each attempt is in `replay/`. `replay-1381.sh` is adapted from `scripts/simulator-smoke-test.sh`, so its last line reads `SMOKE PASS`: that means the replay ran to its end, not that the dictation recorded.

## Mic, then ✕ at once (review of `cd9060e4`)

Folder `replay-cross/`. Same simulator, library and synthesized voice. Before is `cd9060e4`, after is `2d34b080`. The release is lengthened by 0.85 s or 2 s so that both taps fit inside it. The ✕ is sent 0.35 to 0.37 s after the mic (0.30 and 0.40 s for `p300` and `p400`).

Before:

```
p300: added=700ms cross just after the release, keptByApp=YES keyboardBackToStarting=no openedDictus=no recorded=no keyboardEndsOn=idle
p400: added=700ms cross just after the release, keptByApp=YES keyboardBackToStarting=no openedDictus=no recorded=no keyboardEndsOn=idle
q1: added=900ms VOID: the simulated cross did not reach the keyboard
q2: added=1000ms VOID: the simulated cross did not reach the keyboard
q3: added=2000ms cross in the release, keptByApp=YES keyboardBackToStarting=YES openedDictus=no recorded=no keyboardEndsOn=idle
q4: added=850ms cross in the release, keptByApp=YES keyboardBackToStarting=YES openedDictus=no recorded=no keyboardEndsOn=idle
cross-1: added=2000ms cross in the release, keptByApp=YES keyboardBackToStarting=YES openedDictus=no recorded=no keyboardEndsOn=idle
cross-2: added=2000ms VOID: the simulated cross did not reach the keyboard
cross-3: added=850ms cross in the release, keptByApp=YES keyboardBackToStarting=YES openedDictus=no recorded=no keyboardEndsOn=idle
cross-4: added=2000ms cross in the release, keptByApp=YES keyboardBackToStarting=YES openedDictus=no recorded=no keyboardEndsOn=idle
cross-5: added=850ms VOID: the first dictation had failed, no hand-off
```

After:

```
cross-1: added=2000ms cross in the release, keptByApp=no keyboardBackToStarting=no openedDictus=no recorded=no keyboardEndsOn=idle
cross-2: added=2000ms cross in the release, keptByApp=no keyboardBackToStarting=no openedDictus=no recorded=no keyboardEndsOn=idle
cross-3: added=850ms cross in the release, keptByApp=no keyboardBackToStarting=no openedDictus=no recorded=no keyboardEndsOn=idle
cross-4: added=2000ms VOID: the simulated cross did not reach the keyboard
cross-5: added=850ms cross just after the release, keptByApp=YES keyboardBackToStarting=no openedDictus=no recorded=no keyboardEndsOn=idle
mic-only-1: added=700ms mic only, recorded=yes
mic-only-2: added=2000ms mic only, recorded=yes
cross-6: added=2000ms cross in the release, keptByApp=no keyboardBackToStarting=no openedDictus=no recorded=no keyboardEndsOn=idle
cross-7: added=2000ms VOID: the simulated cross did not reach the keyboard
```

- ✕ inside the release: before, the keyboard went back to « Démarrage… » for the cancelled dictation 5 times out of 5. After, 0 out of 4.
- In both versions DictusApp's own handling of the cancel then ended on `idle`. No replay opened Dictus or recorded: the wrong `requested` only lasted until that handling.
- ✕ just after the release, once DictusApp has decided to keep the request (`cross-5` after): it ends on `idle` too.
- Original case, mic only (`mic-only-1`, `mic-only-2` after): still records, 2 of 2.
- `VOID` attempts are not counted. In 5 of the 6, the simulated ✕ did not land in the roughly 500 ms the ✕ is on screen before the keyboard opens Dictus. In the other, the first dictation had failed.
- 14 earlier attempts are left out: the ✕ never reached the keyboard while both taps were sent by a single `axe` command.

## Tests

- `tests/cross-unit-before.txt`: on `cd9060e4`, the new tests fail, among them `testATapCancelledDuringTheReleaseEndsOnIdle` (`requested` instead of `idle`).
- `tests/cross-unit-after.txt`: on `2d34b080`, all 6 pass.
- `tests/app-tests-full-2d34b080.txt`: all of `DictusAppTests` on `2d34b080`, 136 tests, 0 failures.

First version of the PR:


- `tests/unit-before.txt`: without the fix, `testAMicTapDuringTheReleaseIsNotOverwrittenByIdle` fails.
- `tests/unit-after.txt`: with it, 20 hand-off and cancel tests pass.
- `tests/dictuscore.txt`, `tests/app-tests-full.txt`, `tests/smoke-test.txt`: on `cd9060e4`.

## Not covered

A real iPhone, the real length of its release, and a Bluetooth microphone.
