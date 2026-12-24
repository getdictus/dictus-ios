# Proofs for PR #1398 (iPad History detail, refs #1347)

- **Before**: `develop` at `358e2ffb`. **After**: `98c27212`, the head of the PR.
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
| `deleted-after` | after Delete: the newest record takes the place | `972a5c8d` |
| `deletefail-after` | Delete with the storage folder made read-only | `972a5c8d` |
| `search-after` | a search keeps the day headings | `972a5c8d` |

`972a5c8d` is the commit before the last one. The last one only turns the day headings from pinned headers into ordinary rows.

## Not here yet

The iPhone before and after captures.
