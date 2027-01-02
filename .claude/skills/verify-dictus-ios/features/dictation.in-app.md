# Dictation inside the app

- **ID:** `dictation.in-app`
- **Tier:** Gratuit (Free)
- **Targets:** DictusApp
- **Screens:** `app.home`, `app.recording` (not captured), `app.recording.failed`, `app.home.failed-recording`, `app.home.recovered-text` — see [screens.md](screens.md)

## Sub-features

- `app.tab-shortcuts` (#1245) — On iPad, ⌘1 opens Home, ⌘2 Models and ⌘3 Settings. The order stays the same when the sidebar includes History.
- `app.card-hover` (#1245) — Move an iPad pointer over the model status, suggested model, stats, last transcription or Pro card when present. Only the card under the pointer should highlight. Repeat on Models and History. See [iPad input checks](screens.md#ipad-input-1245).

- `dictation.start-in-app`: The round mic at the bottom of Home (VoiceOver « Nouvelle dictée », #788) opens a full-screen recording.
- `dictation.copy-last`: The last transcription card copies its text on tap.
- `dictation.download-prompt`: Without a model, Home asks to download one instead of offering a dictation.
- `dictation.retry-failed` (#933): a dictation of 0.5 s or more whose transcription fails (engine error, model that does not load, stage watchdog), from the keyboard or in the app, or a dictation made in the app whose Smart Mode gives no text (a translation that fails, a language Apple Intelligence does not read; the sentence on screen still names the cause), keeps its audio in DictusApp's own container (`Library/Application Support/FailedRecordings/*.wav`, 7 days, 5 at most, never in the App Group nor a backup). « Réessayer » transcribes it again with the model selected now and the Smart Mode it was dictated for (in the file's name, `<UUID>+translate.en.wav`; one that cannot run now is named on screen and the audio stays), from the failure screen (`recording.retry`) or from Home's « Dictée non transcrite » card (`home.failedRecording.retry`, trash `home.failedRecording.delete`). The text ends in the app (recording screen, « Dernière transcription », History), never in the field it was meant for. The file goes on success, once the text is on disk, on delete, with « Effacer l'historique » and after 7 days. A trash that fails says « Suppression impossible. Touchez la corbeille pour réessayer. » under its row. While another dictation is on its way to the keyboard (not taken yet, or taken and not typed), « Réessayer » starts nothing and says « Une autre dictée est encore en route vers le clavier. Ouvrez le clavier Dictus dans un champ de texte, puis réessayez. » under it (`failedRecording.retryBlocked`, log `action=retryBlocked`). A retry refused because its mode or its file is not available leaves « Dernière transcription » as it was. When « Effacer l'historique » cannot delete a recording or a recovered text, « Tout n’a pas été supprimé » says so and the row stays usable. « Aucun mot détecté » and a cancel create no recording; a retry that ends on either leaves the one it retried. While a retry runs, a mic tap in the keyboard starts nothing, does not raise « Dictée en cours » and does not send the user back to their app: Dictus stays on the retry (log `a retry is under way, dictate URL refused`). The same tap changes nothing in the dictation or the retry under way, its polish and its Smart Mode included: the text is the one it would have given without the tap. An ordinary dictation under way refuses another mic tap in the same way. A refused tap is refused for good: its notification and its URL, whichever comes second, start nothing once the dictation or the retry is over (log `keyboard request is over`). Two taps are not refused: one made after ✕ on the dictation under way, and one that only waits for its URL. The next tap, once the retry is over, starts a dictation as usual.
- `dictation.recovered-text` (#933): with History off or not entitled, the text of a successful retry is written beside the recordings (`FailedRecordings/*.txt`, same 7 days, 5 at most, same « Effacer l'historique ») before the audio goes; if that write fails the audio stays (`action=keptTextNotSaved`). Home's « Dictée récupérée » card shows it (`home.recoveredText.copy`, trash `home.recoveredText.delete`), also while « Dernière transcription » shows the same words. Deleting it also empties « Dernière transcription » when that is the same retry's text. A text whose file cannot be read keeps its row and trash, with « Ce texte ne peut pas être lu pour le moment. » and no « Copier ».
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

**A failed dictation and its retry** (#933). Two Debug launch arguments replace the recording by a known file (16 kHz mono s16le WAV, 44-byte header, readable by the app) and make the first N transcriptions of the launch throw Core ML's error. Launch after `full-access`, which kills the app and with it the arguments:

```bash
xcrun simctl launch <udid> com.pivi.dictus -DictusDebugInjectAudio /tmp/clip.wav -DictusDebugFailTranscriptions 1
```

Dictate from the keyboard or from Home, stop, and read `<APP> … component=FailedRecording … action=kept details=seconds=N` after `dictationFailed`. The retry logs `action=retry`, then `transcriptionCompleted`, then `action=deleted details=reason=transcribed`. With a larger count the retry fails too: the same file stays, once.

**Hesitations without the room** (`dictation.hesitations`, run on 2026-12-24 with Cohere Nano, which keeps every « euh »; Parakeet drops most of them itself, so it proves little). A Debug build replaces the recording with a clip (44-byte header, 16 kHz mono s16le) given on the launch line: `-DictusDebugInjectAudio <wav>`. Make one with `say -v Thomas "Euh, je voudrais, euh, un petit café, euh, peut-être demain. Bon, voilà, euh, c'est tout."`, start and stop a dictation from Home, and read « Dernière transcription »: « Je voudrais, un petit café, peut-être demain. Bon, voilà, c'est tout. » The log shows `component=InjectedAudio … action=replaced`; it never prints the text.

## Gotchas

- **Not drivable in the simulator without recording the room:** the dictation itself. Leave it to a physical iPhone unless the task explicitly accepts a Mac-microphone capture.
- **`dictation.microphone` in the simulator:** only the Mac's input exists, so Bluetooth finds no headset and records from the built-in route (`requestedInput=none route=MicrophoneBuiltIn`). The Bluetooth sequence (release of the warm engine, keyboard opening Dictus, HFP, return to A2DP) was driven once with a throwaway library that fakes the route, on `proofs/` of the PR for #1287. A real headset, a car and CarPlay are device checks.
- `app.home` captured here is the no-model state; the mic does not exist until a model is downloaded. With a model, the mic and the history hint stay pinned at the bottom and the cards above them scroll when they do not fit (an iPhone SE, a compact iPad window, large Dynamic Type, and on some iPhones the « Dictée non transcrite » card; #1440 lists the measured cases); while they scroll, a swipe up that starts on the cards scrolls them instead of opening the history.
- A tap on `home.newDictation` records; a long press (0.35 s) opens the Smart Mode ring instead, whenever Smart Modes are offered (Pro, or a non-subscriber while the paywall is visible). Lifting the finger on the mic then cancels and does not start a dictation; releasing on a mode does. See `smart-modes.home-ring` in [smart-modes.md](smart-modes.md).
