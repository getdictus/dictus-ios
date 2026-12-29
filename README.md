# #1393, PR #1447: an old mic tap no longer starts a dictation

Simulator iPhone 17, iOS 26.5, the Dictus keyboard in Safari, 2026-12-29. No model and no microphone access:
nothing was recorded. "Starts" means `dictationStarted` in the log, followed by `No model downloaded`.

Before is `c2f8ed823`. After is an app built from the working tree with the fix, before its commit `dccfc4fe7`:
its stamp says `4981b5998`. See `diff/built-app-evidence.txt`. These cases were not replayed on the pushed head.

| Case | Before (15:02-15:06) | After (15:11-15:15) |
|---|---|---|
| A. Mic tap, keyboard and Safari killed before 500 ms, reopened 47 to 50 s later | "Démarrage...", then "Enregistrement interrompu. Réessayez." about 6 s later | the keys, no message |
| B. Normal tap | starts | starts |
| C. Mic, ✕ at once, mic again | only the second tap starts | same |
| D. Keyboard frozen before 500 ms, resumed about 41 s later | Dictus opens by itself and starts | the keys, Dictus stays closed |

In A and D a signal from the Mac ended or froze the keyboard, not iOS.

- `before/`, `after/`: `sheet.png` shows the main captures side by side; then each capture, one log per case
  (`A.log` to `D.log`) and the whole app log.
- `diff/`: product files between `4981b5998` and the pushed head `192d3246a`, whole, then split into the fix and develop.
- `tests/red.txt`: the new tests before the fix, 2 red (5 assertions) out of 24.
- `tests/head-nearby.txt`, `tests/head-swift-test.txt`: the runs on `192d3246a`.
- `scripts/`: what drove the simulator.
