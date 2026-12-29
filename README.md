# #1393, PR #1447: an old mic tap no longer starts a dictation

Simulator iPhone 17, iOS 26.5, the Dictus keyboard in Safari, 2026-12-29. No model, so nothing was recorded, except in `tap-after-10-min-cf62af510/`.
"Starts" means `dictationStarted` in the log, followed by `No model downloaded`.

Before is develop `c2f8ed823`. After is `6be7af471`, built from a clean tree (`build/app.txt`, `build/build.log`).

The pushed head is `cf62af510`, with develop `489c14844` (#1369) merged in, also built from a clean tree (`build/app-cf62af510.txt`).
Only G, H and I were played on it: `after-cf62af510/`. `after-b52cfda9e/` holds the same three on the head before that merge.
Everything else was captured on `6be7af471`.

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
| I. Mic tap, Dictus closed, the request ends between the overlay and the URL (`b52cfda9e` and `cf62af510`) | not played | "Dictée en cours" for less than a second, then Home, nothing starts |

In I, Dictus was stopped with a signal from the Mac during its launch, the request's date in the App Group was set 31 s
back, and Dictus was resumed. `I1.mp4` films it, `I-frames.png` is every frame of the change. While Dictus
was stopped, the keyboard's own watchdog gave up, as it does after 5 s without news.
In A and D a signal from the Mac ended or froze the keyboard, not iOS. In E and F the URL was opened from the Mac.

- `before/sheet.png`: A to D. `after/sheet.png`: A to G. `after/sheet-url.png`: E, G and H.
- `after/G-valid-closed.mp4` films G; `after/G-frames.png` is every frame from the launch screen to the overlay.
- `after-refused/`: E again once the trial announcement of a fresh install was closed, which covered Home in `after/`.
- `after-valid/`: H. Dictus was running: it logs the notification in the background, and there is no `appLaunched` after it
  (`dictus_debug.log`, 15:27:36 to 15:27:42 UTC). Two earlier tries are not kept as proof: the simulator had
  already ended Dictus in the background. The `Dictus pid` lines of `run.txt` are empty because the script's search was wrong.
- `tests/red.txt`, `red-url-and-watchdog.txt`, `red-overlay.txt`: the new tests before each fix.
  `head-*.txt`: the runs on `6be7af471`.
- `scripts/`: what drove the simulator.
- `tests/red-round3.txt`: the tests for the overlay and the widget before their fix. Its two watchdog failures come from the
  test's own clean-up, corrected before the commit. `tests/b52cfda9e-*.txt`: the runs on that commit.
  `tests/cf62af510-*.txt`: the runs on the pushed head.
- `tests/widget-idle-on-develop.txt`: on develop, a parked widget start is dropped unless the shared status is `requested`.
  `widget-probe-develop.diff` is the throwaway test.
- `retry-overlay-bug/`: a bug that is already on develop `489c14844`, not fixed by this PR. A keyboard mic tap during "Try again"
  (#1369) leaves "Dictée en cours" up when the retry ends. `test.patch` is the throwaway test, `develop.txt` and `pr1447.txt`
  its output on `489c14844` and `cf62af510`. The pictures show the screen during the retry, then 5 s after its end.
  A voice note holds the speech engine to keep the retry waiting while the tap arrives, and the test's engine gives a fixed text.
- `build/release-cf62af510.txt`: the unsigned Release build of the head for the simulator, command and end of log.
- `tap-after-10-min-cf62af510/`: head `cf62af510ee25d670e4b50068f5483da9a41d6bf`, Debug. A first dictation from the real mic key in Safari,
  finished with ✓, then 12 min 16 s with Dictus in the background and nothing touched, then the mic key again (`tap.mp4`).
  `lines.txt` has the lines that matter, `dictus_debug.log` all of them (UTC, one hour behind). `wait.txt` notes Dictus's pid
  every 30 s: it never changed. The log still says "first launch" for that tap, although the process is the same.
  A model was installed. The first take got a test recording in place of the microphone; the second was closed, not transcribed.
  An earlier tap at 20:23:22 is in the log: it came while the model was still loading, so Dictus only opened to prepare it.
