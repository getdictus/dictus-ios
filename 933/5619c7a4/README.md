# PR #1369, replay on 5619c7a4

29 December 2026. `5619c7a4` is a local merge, never pushed: `1b020a29` (the PR's head `b1a298c3` plus one test-only commit) with `develop` `83b328dc`. The app was built from it. The code of the app is the one of `b1a298c3` and of `develop`.

The other folders and pictures of this branch were made on earlier heads. They are kept, and do not describe this one.

**Everywhere:** iPhone 17 simulator, iOS 26.5, French, Whisper Small, dictated from the Dictus keyboard in Safari unless said otherwise.

**What is forced or injected:**
- No microphone was opened. A throwaway library, not in the PR, is linked into the copy of the app: it fakes the audio engine and feeds it a synthesized voice.
- `-DictusDebugInjectAudio` puts a 15.8 s French clip in place of the recording, except in picture 35.
- `-DictusDebugFailTranscriptions` makes the transcription fail with Core ML's error.
- Dictus Pro and Apple Intelligence are forced on with the debug switches, except where "Pro over" is said. The simulator cannot run Apple Intelligence.

## Pictures

| File | Step | What is seen, left to right |
|---|---|---|
| `30-steps-a-to-c.png` | a, b, c | The keyboard says the audio is kept; the app's failure screen with « Réessayer »; Home's card; the text of the retry; Home with no card and the last transcription |
| `31-steps-d-to-f.png` | d, e, f | After a force quit and a relaunch, the card is still there; the « Effacer l'historique ? » confirmation; Home after it; a normal dictation typed in Safari; Home |
| `32-c-bis-translation.png` | c bis | A dictation meant for « → EN » failed, Normal is selected again: the card; the retry says « → EN : n'a pas pu s'appliquer »; the card is still there; a second retry says the same |
| `33-pro-over.png` | Pro over | The end of the trial (forced); the card stays; the retry says « → EN : indisponible pour le moment. Votre audio est gardé dans l'app Dictus. »; the card stays; Pro forced back, the retry runs again and is not applied |
| `34-e-bis-untyped-text.png` | e bis | History off, a text the keyboard could not type: the app; « Coller la transcription » in Safari; the confirmation; Home after it; Safari without the offer; Home after a relaunch |
| `35-quick-stop-cold-start.png` | Quick Stop during a cold start | Safari; the recording started by the keyboard's mic; the text typed in Safari. **The load of each Core ML model is held 3 s by the library**, because Whisper Small loads too fast here. Nothing replaces the recording in this one |
| `36-sentence-french.png` | Sentence under « Réessayer », French | On Home's card; on the failure screen. Complete, nothing cut |
| `37-sentence-english.png` | The same, English | On Home's card; on the failure screen. The language of the app was set with `AppleLanguages` |
| `38-blocked-then-retried.png` | Blocked, released, retried | « Réessayer » refused; the keyboard opened in Safari took the newer dictation **and did not type it** (« Dictée interrompue. Votre texte est dans l'app Dictus. »); the retry then gives its text; Home |
| `39-typed-then-retried.png` | Retry after a dictation really typed | A dictation typed by the keyboard in Safari; the retry started right after gives its text; Home |
| `40-clear-history.png` | « Effacer l'historique » | Home with a failed recording; lower, the recovered text (made with History off); the confirmation; Home after it; the empty History sheet; Home after a relaunch |
| `41-clear-history-preview.png` | « Effacer l'historique », the preview | Home with « Dernière transcription »; the confirmation; Home after it, without it. The app was not restarted |

## Quick Stop during a cold start, the figures (`g1.log`)

- Recording started at 14:40:19Z, Stop at 14:40:23Z, while the model was still loading.
- 75,247 samples collected at 16 kHz: 4.70 s, of which the 0.7 s kept after the Stop.
- Model ready 15.5 s after the Stop, then the transcription started: 17 words, typed in Safari. No failure, no kept recording.
- The text ends on « Merci d'avoir regardé cette vidéo. », which the voice does not say: Whisper often adds it on a recording cut in the middle.
- The engine read the whole recording: `audioSec=4.70 sentSec=4.70` (`WhisperKitEngine … segmentsReturned`, 14:40:41Z).
- The log does not name the task that was waiting for the model.

## The dictation that waits for the keyboard

« Coller la transcription » was turned off, and the keyboard's process was stopped during the transcription, so that no keyboard took the text.

Three attempts count, with a keyboard that opens again: it took the text each time and refused to type it, `off-screen` with polish off (killed, or suspended and woken up), `different-document` with polish on (killed). `attempt-1-blocked.txt` does not count: the text came while Dictus was in front and the keyboard already gone, so that refusal was expected. The text stayed in the app, and the retry was released each time it was tried. The keyboard's code is the same as on `develop`. Files: `attempt-1-blocked.txt`, `steps-h4-h5-and-attempt-2.txt`, `attempt-3-suspended-keyboard.txt`, `steps-h6.txt`.

`attempt-1-blocked.txt` also holds two wrong taps of the script (on Home's button behind the recording screen); the good steps are in `steps-h2.txt` and `steps-h1-h3.txt`.

## Test suites (`tests.txt`)

| iOS | Tests | Skipped | Failures |
|---|---|---|---|
| 26.5 | 267 | 3 | 3, all StoreKit: the same three fail on `develop` `83b328dc` alone |
| 27.2 | 267 | 3 | 0 |
