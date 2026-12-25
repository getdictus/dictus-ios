# Proofs for PR #1398 (iPad History detail, refs #1347)

- **Before**: `develop` at `358e2ffb`. **After**: `98c27212`. The delete dialog came after it, in `05dcb9ce`: see `dialog/`.
- Simulators: iPad mini and iPad Pro 13", iOS 26.5, app in French, Dictus Pro on.
- Sample records only, written by `seed.py`. No dictation was recorded and the microphone was never opened.

## Before and after: `mini/` and `ipad13/`

Each name exists in `-portrait` and `-landscape`, `-before` and `-after`.

| Name | Shows |
|---|---|
| `list` | the list and the newest record |
| `long` | a long text |
| `voicenote` | a voice note with a summary and a transcript |
| `axxxl` | the largest accessibility text size |
| `empty` | no saved dictation |

## Narrow window on the 13": `ipad13/compact-*`

Unchanged. Largest difference between before and after on any colour channel, out of 255: list 4, voice note 0, detail 7. The accessibility trees are identical.

## Behaviour on the iPad mini (after only): `mini/`

| File | Shows | Build |
|---|---|---|
| `scroll-after` | 34 records, scrolled: headings move with their cards | `98c27212` |
| `copied-after` | Copy pressed | `972a5c8d` |
| `voicenote-copymenu-after` | the Copy menu of a voice note | `972a5c8d` |
| `voicenote-sharesheet-after` | Share, then « Transcription » | `972a5c8d` |
| `select-after` | a word selected, « Ajouter au vocabulaire » in the menu | `972a5c8d` |
| `search-after` | a search keeps the day headings | `972a5c8d` |

`972a5c8d` is the commit before `98c27212`, which only turns the day headings from pinned headers into ordinary rows.

## The delete dialog: `dialog/` (iPad Pro 13", build `05dcb9ce`)

| File | Shows |
|---|---|
| `dialog-landscape`, `dialog-portrait` | the trash pressed: « Annuler » and « Supprimer » |
| `cancel` | after « Annuler »: 5 records of 5 still saved, same record shown |
| `deleted` | after « Supprimer »: that record gone, 4 left, the newest one shown |
| `failure` | « Supprimer » with the storage folder made read-only: the alert, 5 records still saved |
| `changeA-1`, `changeA-2` | dialog open, then a newer record arrives: the dialog closes, nothing deleted |
| `changeB-1`, `changeB-2` | dialog open, then its record is removed elsewhere: the dialog closes, no other record deleted |
| `narrow-1`, `narrow-2`, `narrow-3` | dialog open, then the window made narrow: the dialog closes, nothing deleted, History opens as a sheet |

For `changeA` and `changeB`, Dictus was sent to the background, its history file edited, and Dictus reopened.

## iPhone, unchanged: `iphone/`

iPhone 17, iOS 26.5. **Before**: `develop` at `5f0c4a00`. **After**: `6ac5f835`, this PR with that `develop` merged in.

| Name (`-before`, `-after`) | Shows | Largest colour difference, out of 255 |
|---|---|---|
| `list` | the list | 11, on the edge of one card |
| `detail` | a dictation opened | 0 |
| `voicenote` | a voice note with a summary | 0 |
| `long` | a long text | 0 |
| `list-axxxl` | the list at the largest text size | 14, around the glass of the search field |
| `detail-axxxl` | a dictation at the largest text size | 0 |
| `empty` | no saved dictation | 0 |

The accessibility trees are identical in all seven.
