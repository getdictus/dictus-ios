# Proofs for #1290 (PR #1294)

iPhone 17 simulator, iOS 27.2, Debug build. Pro stored as true, Mint chosen, « Couleurs d'accent Pro » on, trial over, no subscription.
Cold launch through `dictus://dictate?source=keyboard&intent=prepare`.

- `before-fix-develop-prepare-pro-lost.mp4`: develop's app code. The app stays Mint after Pro has ended.
- `after-fix-prepare-pro-lost.mp4`: with the fix. Mint, then blue on the preparation screen, then a blue Home.
- `after-fix-frames.png`: the switch, ten frames per second.
- `finding-develop-voice-note-link.mp4`: a separate, existing bug, not fixed in the PR. From Settings, `dictus://voice-note?id=…` opened while the preparation screen is up leaves the user on Settings, without the note.
- `run-log.txt`: the app's log for the two launches, and `dictus.proActive` before and after.
