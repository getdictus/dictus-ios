# Dictation inside the app

- **ID:** `dictation.in-app`
- **Tier:** Gratuit (Free)
- **Targets:** DictusApp
- **Screens:** `app.home`, `app.recording` (not captured) — see [screens.md](screens.md)

## Sub-features

- `app.tab-shortcuts` (#1245) — On iPad, ⌘1 opens Home, ⌘2 Models and ⌘3 Settings. The order stays the same when the sidebar includes History.
- `app.card-hover` (#1245) — Move an iPad pointer over the model status, suggested model, stats, last transcription or Pro card when present. Only the card under the pointer should highlight. Repeat on Models and History. See [iPad input checks](screens.md#ipad-input-1245).

- `dictation.start-in-app`: The round mic at the bottom of Home (VoiceOver « Nouvelle dictée », #788) opens a full-screen recording.
- `dictation.copy-last`: The last transcription card copies its text on tap.
- `dictation.download-prompt`: Without a model, Home asks to download one instead of offering a dictation.
- `dictation.from-widget`: A dictation started from the widget opens the same in-app recording.
- `dictation.microphone`: Réglages → Transcription → « Micro » (`settings.microphone`, #1287) picks the microphone of every dictation, in the app and from the keyboard: « Automatique » (default, the route iOS picks), the device's own name (« iPhone », the built-in microphone even in CarPlay) or « Bluetooth » (AirPods, headset or car in HFP). The Bluetooth choice mixes with other audio instead of ducking it. After a keyboard dictation in Bluetooth mode, DictusApp gives HFP back and restarts the engine, muted, on the built-in microphone (`action=builtInRewarmed`), so the music returns to A2DP. The next keyboard tap moves the warm engine to HFP from the background (`action=backgroundSwitched`) while the keyboard waits on « Démarrage… » for up to 4 s; Dictus opens only for the first dictation, with the Immediately timeout, or when iOS refuses the switch (`action=backgroundSwitchFailed`) (#1327). `sessionTiming` and `microphoneLive` give the milliseconds of each phase. A caption under the picker describes the chosen mode. App Group key `dictus.audioInputPreference`.

## How to get to it (user POV)

1. Open Dictus, tab Accueil.
2. Tap the round mic above « Balayez pour l'historique », speak, tap the stop button.
3. Tap the "Last transcription" card to copy the text.

## Driving it with axe + Argent

```bash
.claude/skills/verify-dictus-ios/scripts/launch.sh --skip-onboarding
.claude/skills/verify-dictus-ios/scripts/drive.sh tab Accueil
argent run describe --udid <udid>      # without a model: « Télécharger un modèle pour commencer »
```

With a model installed (see `models.transcription`), `.claude/skills/verify-dictus-ios/scripts/drive.sh tap-id home.newDictation` (or `tap-label "Nouvelle dictée"`) opens the recording screen and `.claude/skills/verify-dictus-ios/scripts/drive.sh tap-label "Arrêter l'enregistrement"` stops it — only when the task accepts recording the Mac's microphone.

The microphone setting: `drive.sh tab Réglages`, `drive.sh tap-id settings.microphone` opens the menu (its rows are not reachable by label; on an iPhone 17 they sit at y 407, 450, 491). To set a mode without the menu: `drive.sh set-default dictus.audioInputPreference -string <automatic|iPhone|bluetooth>`. Every dictation logs `audioSessionConfigured … purpose=dictation microphone=<mode> requestedInput=<port|none> route=<input>`; Bluetooth adds `diagnosticProbe … instanceID=microphone action=requestedInputWait … route=BluetoothHFP` once the link is up.

## Gotchas

- **Not drivable in the simulator without recording the room:** the dictation itself. Leave it to a physical iPhone unless the task explicitly accepts a Mac-microphone capture.
- **`dictation.microphone` in the simulator:** only the Mac's input exists, so Bluetooth finds no headset and records from the built-in route (`requestedInput=none route=MicrophoneBuiltIn`). With no headset the background switch still runs and records from the built-in microphone, which exercises the claim, the wait and the warm restart but not HFP nor iOS's background refusals. The #1317 sequence (release of the warm engine, keyboard opening Dictus, HFP, return to A2DP) was driven once with a throwaway library that fakes the route, on `proofs/` of the PR for #1287. The #1327 burst (several Bluetooth dictations with music playing, only the first opening Dictus, the music back in full quality in between) needs real AirPods; its rules are tested in `WarmEngineActionTests` and `MicrophoneSwitchClaimTests`. A real headset, a car and CarPlay are device checks.
- `app.home` captured here is the no-model state; the mic does not exist until a model is downloaded. With a model, the mic and the history hint stay pinned at the bottom and the cards above them scroll when they do not fit (short screen, a compact iPad window, large Dynamic Type); while they scroll, a swipe up that starts on the cards scrolls them instead of opening the history.
- A tap on `home.newDictation` records; a long press (0.35 s) opens the Smart Mode ring instead, whenever Smart Modes are offered (Pro, or a non-subscriber while the paywall is visible). Lifting the finger on the mic then cancels and does not start a dictation; releasing on a mode does. See `smart-modes.home-ring` in [smart-modes.md](smart-modes.md).
