# Proofs for #1298

iPhone 17 simulator, iOS 27.2, slimmed with simslim, Debug builds. One voice note in History, already read (`11111111-…`), so that only the link can open it. Microphone permission refused and no model downloaded, so nothing is recorded: the app shows the recording screen with "Aucun modèle téléchargé" when it comes back.

The issue's steps, the same script on both builds:

1. Quit Dictus.
2. `xcrun simctl openurl booted "dictus://dictate?source=keyboard"`: the swipe-back overlay comes up.
3. While it is up, `xcrun simctl openurl booted "dictus://voice-note?id=11111111-2222-4333-8444-555555555555"`. Nothing opens.
4. Open Settings (Dictus goes to the background), then relaunch Dictus.

- `before-develop-link-behind-cold-start.mp4`: develop's app code (852a2411). Dictus comes back on the recording screen and the note never opens.
- `after-fix-link-behind-cold-start.mp4`: this branch (4fbe6f28 app code). Dictus comes back and the note's card opens on its own.
- `run-log.txt`: test results and the app's log lines for both runs.

The « Ouvrir dans « Dictus » ? » prompts are iOS confirming a URL sent with `simctl`; the script answers them.
