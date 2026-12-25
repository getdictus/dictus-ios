# Proofs for the PR of #1409

iPhone 17 simulator, iOS 26.5, Xcode 27.3, signed Debug build, 2026-12-25. Microphone never authorised, no recording.

State: `openai_whisper-small` active and recorded as downloaded, no model file on disk. Full Access on, trial started.
Steps: Home > Dictus Pro > Vocabulaire > Ajouter un terme, « Quel terme ? », Dictus keyboard, mic.

- `before-after-keyboard-mic.png`: left, `develop` `300c0dfd`, 48 s after the tap. Right, the fix `510160e6`, 12 s after the tap.
- `after-home-mic.png`: the fix, the mic on Home.
- `log-before.txt`: the launch's two failed loads, then the tap (16:07:33Z): no load.
- `log-after.txt`: the keyboard tap (16:11:59Z), then two taps on Home (16:12:29Z, 16:12:40Z): one load each.
