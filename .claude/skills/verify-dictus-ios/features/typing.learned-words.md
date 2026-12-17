# Learned words

- **ID:** `typing.learned-words`
- **Tier:** Gratuit (Free)
- **Targets:** DictusKeyboard + DictusCore + DictusApp
- **Screens:** `app.settings`, `app.settings.keyboard.learned-words` — see [screens.md](screens.md)

## Sub-features

- `learned-words.learn`: A word kept where the user refused a correction (one refusal is enough, #872), or an unknown word typed twice, is learned and no longer corrected.
- `learned-words.recheck` (#1297): a word learned **by repetition alone** (typed twice, nothing refused) that the list flags « À vérifier » (same rule, `LearnedWordReview`) is no longer untouchable: typing it shows the common word in the bar (`bonjuor | bonjour`, the candidates row), and the space bar keeps what was typed. Tapping that correction twice forgets the word, after which it is corrected again on space; once is not enough. Never questioned: a word kept with Undo, tapped in the bar, typed again after its correction was erased (#1264), or learned before #1297 (no origin stored). A word kept on space while the bar questions it is stamped as used, not counted. The keyboard checks a newly learned word off the main thread: the first time it is typed after being learned it may still be kept without a suggestion.
- `learned-words.casing` (#1090): each learned word keeps the form it is typed in (`LearnedWordCasing`: a capital past the first letter or all lowercase is the user's; a capital first letter alone counts only when nothing better is known). Only swipe typing reads it (`typing.swipe-own-words`).
- `learned-words.list` (#820): Réglages → Clavier → « Voir les mots appris » lists every learned word as the user writes it (`casing(of:)`). On top, « À vérifier »: the words one change from one of the 5,000 most common words of the keyboard language (two from 8 letters), each with that word under it (« Proche de « marche » »). Never doubtful: a word with a capital past its first letter (« WisprFlow », « SNCF »), a word any shipped list knows, a word under 5 letters (`LearnedWordReview`). A first capital alone is checked: a field's first word is stored with one (« Maeche »), so a name like « Rayan » shows « Proche de « rayon » ». Shown only, never deleted on its own. No learned word: « Aucun mot appris ».
- `learned-words.forget-one` (#820): swipe a row, or « Modifier » then the red circle, to delete that word alone (`LearnedWordDeletion`: reload, then `forget`). The other words keep their uses and casing. The keyboard corrects the word again from its next opening (`reload()` in `viewWillAppear`).
- `learned-words.reset`: « Reset learned words » in Réglages → Clavier. It also forgets what Adaptive touch learned (`typing.adaptive-touch`, #1014): the App Group file goes and a running keyboard drops its copy.

## How to get to it (user POV)

1. Refuse an autocorrection once (erase it and retype, Undo then move on, or tap the quoted typed word): the word you commit at that place is learned. After Undo, the word learned is the one you finally commit there, not the restored typo.
2. To delete one word: Dictus → Réglages → Clavier → « Voir les mots appris », swipe the word left, « Supprimer ». Close and reopen the keyboard: the word is corrected again.
3. To start over: Dictus → Réglages → « Reset learned words ».
4. To see a typo learned by repetition questioned (#1297): in a correcting field, type a typo the keyboard has no correction for, near a common word, twice with a space after each (`bonjuor`, check it is not corrected; any word one change from a common one, 5 letters or more, that the keyboard leaves alone). Type it a third time: the bar shows `bonjuor | bonjour`, and space keeps `bonjuor`. Tap `bonjour` in the bar, twice over two typings: the third typing is corrected on space.

## Driving it with axe + Argent

```bash
.claude/skills/verify-dictus-ios/scripts/launch.sh --skip-onboarding
.claude/skills/verify-dictus-ios/scripts/drive.sh tab Réglages
axe swipe --start-x 201 --start-y 700 --end-x 201 --end-y 450 --duration 0.4 --udid <udid>
.claude/skills/verify-dictus-ios/scripts/drive.sh tap-label "Réinitialiser les mots appris"   # asks for confirmation (« Oublier N mots appris »)
.claude/skills/verify-dictus-ios/scripts/drive.sh tap-id settings.keyboard.learnedWords        # the list (#820)
.claude/skills/verify-dictus-ios/scripts/drive.sh tap-label Modifier                           # then the red circle of a row, then « Supprimer »
```

Rows are `learnedWords.row.<word>` (the stored lowercase key), the doubtful section `learnedWords.doubtful`, the empty state `learnedWords.empty`. To fill the list without typing, write the store with the device shut down (`plistlib` on the App Group plist, see `docs/agents/simulator.md`): `dictus.userDictionary` is `{word: uses}`, `dictus.userDictionary.casing` `{word: written form}`, `dictus.userDictionary.origin` `{word: "repetition" | "choice"}` (#1297; a word without one is protected), `dictus.userDictionary.correctionPicks` `{word: picks}`. A word seeded with `"repetition"` is questioned by the keyboard from its next appearance.

## Gotchas

- Learning needs typed words in a correcting host field, key by coordinate; slow but drivable.
- A longer swipe carries the row under the navigation bar, and drive.sh then refuses it as off screen.
- The doubts need the keyboard's word lists, read from the embedded extension (`DictusKeyboard.appex`): a build without it shows the list with no « À vérifier » section.
- Not handled: a keyboard visible at the same time as the app (iPad split view, Slide Over) keeps its copy and may write the deleted word back on its next learned word. Same gap as the reset; on iPhone the keyboard is never on screen while the app is.
