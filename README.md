# #1393, PR #1447: an old mic tap no longer starts a dictation

Simulator iPhone 17, iOS 26.5, the Dictus keyboard in Safari, 2026-12-29. No model: nothing was recorded.
"Starts" means `dictationStarted` in the log, followed by `No model downloaded`.

Before is develop `c2f8ed823`. After is the pushed head `6be7af471`, built from a clean tree (`build/app.txt`, `build/build.log`).

| Case | Before | After |
|---|---|---|
| A. Mic tap, keyboard and Safari killed before 500 ms, reopened 47 to 50 s later | "Démarrage...", then "Enregistrement interrompu. Réessayez." | the keys, no message |
| B. Normal tap | starts | starts |
| C. Mic, ✕ at once, mic again | only the second tap starts | same |
| D. Keyboard frozen before 500 ms, resumed about 41 s later | Dictus opens by itself and starts | the keys, Dictus stays closed |
| E. The keyboard's URL, request over 30 s old, Dictus closed then running | not played | Home, nothing starts |
| F. The widget's URL with the same old request | not played | starts |
| G. Valid URL from a mic tap, Dictus closed | not played | "Dictée en cours", starts |
| H. Valid URL from a mic tap, Dictus already running | not played | "Dictée en cours", starts |

In A and D a signal from the Mac ended or froze the keyboard, not iOS. In E and F the URL was opened from the Mac.

- `before/sheet.png`: A to D. `after/sheet.png`: A to G. `after/sheet-url.png`: E, G and H.
- `after/G-valid-closed.mp4` films G; `after/G-frames.png` is every frame from the launch screen to the overlay.
- `after-refused/`: E again once the trial announcement of a fresh install was closed, which covered Home in `after/`.
- `after-valid/`: H. Dictus was running: it logs the notification in the background, and there is no `appLaunched` after it
  (`dictus_debug.log`, 15:27:36 to 15:27:42 UTC). Two earlier tries are not kept as proof: the simulator had
  already ended Dictus in the background. The `Dictus pid` lines of `run.txt` are empty because the script's search was wrong.
- `tests/red.txt`, `red-url-and-watchdog.txt`, `red-overlay.txt`: the new tests before each fix.
  `head-*.txt`: the runs on the head.
- `scripts/`: what drove the simulator.
