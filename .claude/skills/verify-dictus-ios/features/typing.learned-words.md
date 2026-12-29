# Learned words

- **ID:** `typing.learned-words`
- **Tier:** Gratuit (Free)
- **Targets:** DictusKeyboard + DictusCore + DictusApp
- **Screens:** `app.settings`, `app.settings.keyboard.learned-words` — see [screens.md](screens.md)

## Sub-features

- `learned-words.learn`: A word kept where the user refused a correction (one refusal is enough, #872), or an unknown word typed twice, is learned and no longer corrected.
- `learned-words.casing` (#1090): each learned word keeps the form it is typed in (`LearnedWordCasing`: a capital past the first letter or all lowercase is the user's; a capital first letter alone counts only when nothing better is known). Only swipe typing reads it (`typing.swipe-own-words`).
- `learned-words.list` (#820): Réglages → Clavier → « Voir les mots appris » lists every learned word as the user writes it (`casing(of:)`). On top, « À vérifier »: the words one change from one of the 5,000 most common words of the keyboard language (two from 8 letters), each with that word under it (« Proche de « marche » »). Never doubtful: a word with a capital past its first letter (« WisprFlow », « SNCF »), a word any shipped list knows, a word under 5 letters (`LearnedWordReview`). A first capital alone is checked: a field's first word is stored with one (« Maeche »), so a name like « Rayan » shows « Proche de « rayon » ». Shown only, never deleted on its own. No learned word: « Aucun mot appris ».
- `learned-words.forget-one` (#820): swipe a row, or « Modifier » then the red circle, to delete that word alone (`LearnedWordDeletion`: reload, then `forget`). The other words keep their uses and casing. The keyboard corrects the word again from its next opening (`reload()` in `viewWillAppear`).
- `learned-words.reset`: « Reset learned words » in Réglages → Clavier. It also forgets what Adaptive touch learned (`typing.adaptive-touch`, #1014): the App Group file goes and a running keyboard drops its copy.

## How to get to it (user POV)

1. Refuse an autocorrection once (erase it and retype, Undo then move on, or tap the quoted typed word): the word you commit at that place is learned. After Undo, the word learned is the one you finally commit there, not the restored typo.
2. To delete one word: Dictus → Réglages → Clavier → « Voir les mots appris », swipe the word left, « Supprimer ». Close and reopen the keyboard: the word is corrected again.
3. To start over: Dictus → Réglages → « Reset learned words ».

## Driving it with axe + Argent

```bash
.claude/skills/verify-dictus-ios/scripts/launch.sh --skip-onboarding
.claude/skills/verify-dictus-ios/scripts/drive.sh tab Réglages
axe swipe --start-x 201 --start-y 700 --end-x 201 --end-y 300 --duration 0.8 --udid <udid>
.claude/skills/verify-dictus-ios/scripts/drive.sh tap-id settings.keyboard
axe swipe --start-x 201 --start-y 700 --end-x 201 --end-y 200 --duration 0.8 --udid <udid>
.claude/skills/verify-dictus-ios/scripts/drive.sh tap-id settings.keyboard.learnedWords        # the list (#820)
axe swipe --start-x 340 --start-y 190 --end-x 230 --end-y 190 --duration 0.5 --udid <udid>       # the first row; or tap-label Modifier, then its red circle
.claude/skills/verify-dictus-ios/scripts/drive.sh tap-label Supprimer
.claude/skills/verify-dictus-ios/scripts/drive.sh tap-id BackButton
.claude/skills/verify-dictus-ios/scripts/drive.sh tap-label "Réinitialiser les mots appris"   # last: its confirmation (« Oublier N mots appris ») covers the page
```

Rows are `learnedWords.row.<word>` (the stored lowercase key), the doubtful section `learnedWords.doubtful`, the empty state `learnedWords.empty`. To fill the list without typing, write the store with the device shut down (`plistlib` on the App Group plist, see `docs/agents/simulator.md`): `dictus.userDictionary` is `{word: uses}`, `dictus.userDictionary.casing` `{word: written form}`.

## Gotchas

- Learning needs typed words in a correcting host field, key by coordinate; slow but drivable.
- A longer swipe carries the row under the navigation bar, and drive.sh then refuses it as off screen.
- The doubts need the keyboard's word lists, read from the embedded extension (`DictusKeyboard.appex`): a build without it shows the list with no « À vérifier » section.
- With a keyboard on screen beside the app (iPad split view, Slide Over), a word deleted in the app does not come back and a word typed meanwhile is kept, as long as the second change starts once the first is saved (#1293): each change first reads what the other process saved. Two saves within about 3 ms can still lose a word just learned or bring a deleted one back; see the limits in PR #1446. That keyboard drops the deleted word from its own copy at its next learned or repeated word, or its next opening, so it can still leave the word uncorrected until then.
