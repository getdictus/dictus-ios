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
- `dictation.microphone`: Réglages → Transcription → « Micro » (`settings.microphone`, #1287) picks the microphone of every dictation, in the app and from the keyboard: « Automatique » (default, the route iOS picks: CarPlay, a wired or USB microphone, otherwise the built-in one, never HFP), the device's own name (« iPhone », the built-in microphone even in CarPlay) or « Écouteurs Bluetooth », subtitle « AirPods et autres casques » in the menu (AirPods, headset or car in HFP, for one dictation only). Picking the last one asks first, « Utiliser le micro des écouteurs ? » (#1327): « Continuer » stores it, « Rester sur Automatique » stores Automatique, and nothing is stored before the answer. A caption under the picker describes the chosen mode. App Group key `dictus.audioInputPreference`.
- `dictation.microphone-in-use`: While recording, « Micro : iPhone », « Micro : CarPlay » or the name iOS gives the port, under the timer in the app and under « En écoute... » in the keyboard. It is the real route, not the setting, and follows a route change (#1327). App Group key `dictus.microphoneInUse`.
- `dictation.hesitations` (#1376): Hesitation sounds (French: « euh », « heu », « hum », « hm », « mmh »; English: "uh", "um", "erm", "uhm", "hmm", "mmm"; lengthened or not) never reach the text of a dictation in that language, in the app and from the keyboard, with every model, polish on or off, no switch. The comma, space and capital around them are repaired. Symbols, line breaks and custom vocabulary beside them stay; in doubt, the sound stays too. « ben », « bah », « hein », « bon », « voilà », "like", "ah", "eh", "ha" stay, and so do "mm" and "hm" unless a comma or a sentence sets them apart ("in mm." stays, "five, mm, maybe six" does not), a quoted sound (« il a dit "euh" ») and "uh-huh". Each language removes only its own list: "uh" or "um" in a French dictation stays. A dictation made only of these sounds is refused like silence. Order in `DictationCoordinator`: engine → non-speech markers → custom vocabulary → numbers in digits → hesitations → polish or hand-off.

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

The microphone setting: `drive.sh tab Réglages`, `drive.sh tap-id settings.microphone` opens the menu (its rows are not reachable by label; on an iPhone 17 they sit at x 235 and about y 417, 460, 503: Automatic, iPhone, Bluetooth headphones, which asks first in a pop-up). To set a mode without the menu: `drive.sh set-default dictus.audioInputPreference -string <automatic|iPhone|bluetooth>`. Every dictation logs `audioSessionConfigured … purpose=dictation microphone=<mode> requestedInput=<port|none> route=<input>`; Bluetooth adds `diagnosticProbe … instanceID=microphone action=requestedInputWait … route=BluetoothHFP` once the link is up.

**Hesitations without the room** (`dictation.hesitations`, run on 2026-12-24 with Cohere Nano, which keeps every « euh »; Parakeet drops most of them itself, so it proves little). A Debug build replaces the recording with a clip (44-byte header, 16 kHz mono s16le) given on the launch line: `-DictusDebugInjectAudio <wav>`. Make one with `say -v Thomas "Euh, je voudrais, euh, un petit café, euh, peut-être demain. Bon, voilà, euh, c'est tout."`, start and stop a dictation from Home, and read « Dernière transcription »: « Je voudrais, un petit café, peut-être demain. Bon, voilà, c'est tout. » The log shows `component=InjectedAudio … action=replaced`; it never prints the text.

## Gotchas

- **Not drivable in the simulator without recording the room:** the dictation itself. Leave it to a physical iPhone unless the task explicitly accepts a Mac-microphone capture.
- **`dictation.microphone` in the simulator:** only the Mac's input exists, so Bluetooth finds no headset and records from the built-in route (`requestedInput=none route=MicrophoneBuiltIn`). The Bluetooth sequence (release of the warm engine, keyboard opening Dictus, HFP, return to A2DP) was driven once with a throwaway library that fakes the route, on `proofs/` of the PR for #1287. A real headset, a car and CarPlay are device checks.
- `app.home` captured here is the no-model state; the mic does not exist until a model is downloaded. With a model, the mic and the history hint stay pinned at the bottom and the cards above them scroll when they do not fit (short screen, a compact iPad window, large Dynamic Type); while they scroll, a swipe up that starts on the cards scrolls them instead of opening the history.
- A tap on `home.newDictation` records; a long press (0.35 s) opens the Smart Mode ring instead, whenever Smart Modes are offered (Pro, or a non-subscriber while the paywall is visible). Lifting the finger on the mic then cancels and does not start a dictation; releasing on a mode does. See `smart-modes.home-ring` in [smart-modes.md](smart-modes.md).
