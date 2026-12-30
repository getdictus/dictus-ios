# A dictation is kept when its Smart Mode fails or a mic tap comes at the wrong moment (refs #933)

Simulator iPhone 17, iOS 26.5, trimmed with simslim, French. Head `afbfb9fe28c37599dbdfae89f5dacb322cc8b034`.
- `before/`: `446f936c0`, whose tree is the one of develop `51564e5a`.
- `after/`: `08cf6d2c`, whose `DictusApp`, `DictusKeyboard` and `DictusCore` are the ones of the head.

Both sides carry the same temporary change, `throwaway.py`, which is not in the branch: 4 s of samples are put where the microphone puts them, the transcript is a fixed sentence, and the → EN Smart Mode is simulated (it answers after 36 s, or fails on its first call). The Stop, the Smart Mode call, its cancellation, the failure and the "Réessayer" are the app's own code. Logs are in UTC, one hour behind the captures' script.

## `tap.jpg`: the keyboard's mic is tapped while the Smart Mode runs
Top: before. Bottom: after. The dictation is made in Dictus, then the user goes to Reminders and taps the mic of the Dictus keyboard.
- Before: the tap cancels the Smart Mode (`polishCallSuperseded`, `smartModeRefused outcome=cancelled`). Dictus shows "→ EN : n'a pas pu s'appliquer. Réessayez.", with no text, no recording and no "Réessayer".
- After: the Smart Mode goes on and its text is on screen. No `polishCallSuperseded`.

Dictus kept the same process in each run. The script froze it for a few seconds (`kill -STOP`), as iOS suspends an app: without fresh signs of life, the keyboard gives up on the dictation and shows its mic again. After the fix, the tap's URL still brings Dictus forward for a moment, then the user is sent back: this is the "Dictée en cours" limit of the description.

## `fail.jpg`: the Smart Mode fails by itself
Left: before, the sentence only. Middle: after, the sentence and "Réessayer", with one recording on disk. Right: "Réessayer" gave the text, and the recording is gone.

## Runs that do not count
Five earlier runs of the tap: iCloud alert on screen; Apple's keyboard instead of Dictus; tap beside the mic; the keyboard still on "Traitement…", so no mic to tap; one run that did not start for lack of disk space. `proof.sh` now says `PROOF INVALID` when the mic was not tapped or when Dictus was relaunched.

## Tests
- `tests-red-51564e5a.txt`: the new tests on develop, without the fix.
- `tests-green-afbfb9fe.txt`: the head. The 45 skipped tests need a Live Activity, which this trimmed simulator could not start.
- `dictee-en-cours-08cf6d2c.txt`: the known limit, 9 of 10 red. Its tests are temporary (`dictee-en-cours-tests.swift`, with the state of the audio engine simulated).
