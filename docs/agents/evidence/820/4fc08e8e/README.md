# #820 proofs on head `4fc08e8e` (PR #1291), 2026-12-26

iPhone 17, iOS 26.5 simulators (slimmed, one new device per upgrade), Debug builds. Every word was typed on the real Dictus keyboard in Rappels; nothing was written into the store by hand. Only test words. The `.json` files are the `dictus.userDictionary*` keys of the App Group preferences.

## Words learned by an earlier version, then the PR installed over it

| From | Learned (uses) | Files |
| --- | --- | --- |
| 2.1.0 (`caae3378`) | maeche (1), WisprFlow (2), kubernetes (2), zorglub (2) | `v2.1.0-1` to `-3`, `v2.1.0-list-after-update.png` |
| develop (`0a78d550`) | Maeche (1), WisprFlow (2), TestFlight (2), kubernetes (2), zorglub (2) | `develop-1` to `-3`, `01`, `02` |

In both cases the three files (before the update, after it, after opening the list) are byte for byte identical, and the list shows every word with its capitals. The screen does not show the number of uses: it is read in the files.

## Delete one word (after the develop upgrade)

| File | What it shows |
| --- | --- |
| `03-maeche-kept.png`, `develop-4-before-delete.json` | Before: `maeche` + space stays « Maeche » |
| `04-swipe.png` | Maeche swiped, « Supprimer » showing |
| `05-list-after-delete.png`, `develop-5-after-delete.json` | Maeche gone, the four others with the same count, capitals and date |
| `06-maeche-corrected.png`, `develop-6-after-typing.json` | After: `maeche` → « Marche », `bonjoru` → « bonjour », `WisprFlow` kept; the keyboard saved the store without maeche |
| `07-list-final.png` | The list after that typing |
| `08-reset-confirm.png`, `09-empty.png`, `develop-7-after-reset.json` | Last: the reset empties the list |
| `keyboard-log-excerpt.txt` | `SKIP word="Maeche" reason=user-learned` at 17:22:57Z, `orig="Maeche" corr="Marche"` at 17:25:25Z |

« Maeche » has a capital because Rappels capitalises the first word of a field.
