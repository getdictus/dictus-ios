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

## Tests

- `tests/unit-before.txt`: without the fix, `testAMicTapDuringTheReleaseIsNotOverwrittenByIdle` fails.
- `tests/unit-after.txt`: with it, 20 hand-off and cancel tests pass.
- `tests/dictuscore.txt`, `tests/app-tests-full.txt`, `tests/smoke-test.txt`: on `cd9060e4`.

## Not covered

A real iPhone, the real length of its release, and a Bluetooth microphone.
