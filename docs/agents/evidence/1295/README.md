# Proofs for #1295

iPhone 17 simulator, iOS 27.2, Debug builds. One voice note in History, already read, so that only the link can open it. Microphone permission refused, so nothing is recorded.
"develop" is develop's app code (7d365562). "After fix" is the same code with the change of 63593b34.

- `before-fix-develop-link-behind-preparation.mp4`: Settings selected, preparation screen up, `dictus://voice-note?id=…`. The app returns to Settings and no note opens.
- `after-fix-link-behind-preparation.mp4`: the same steps. The note opens on Home when the preparation screen closes, without a tap.
- `before-fix-develop-link-tabs-on-screen.mp4`, `after-fix-link-tabs-on-screen.mp4`: the link with Settings on screen. The same on both builds.
- `finding-develop-link-behind-cold-start.mp4`, `finding-after-fix-link-behind-cold-start.mp4`: the link behind the cold-start dictation overlay. Lost on both builds, for another cause; not fixed here.
- `run-log.txt`: test results and the app's log.
