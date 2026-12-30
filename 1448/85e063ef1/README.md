# Head `85e063ef1`

This head merges #1449 at `f479a2a8a`.

| File | What it shows |
|---|---|
| `results.txt` | Every suite: passed, failed, skipped |
| `net-diff-against-1449.txt` | This PR's own changes, before the merge (`13b798d41` to `7186add40`) and after it (`f479a2a8a` to `85e063ef1`), compared. Only the three resolved files differ: `PolishMetricsRing.swift`, `VoiceNoteProcessor.swift`, `PRIVACY.md` |
| `ipad-1` to `ipad-5` | iPad Pro 13" (M4) simulator, iOS 26.5, landscape, everything by touch: the reader open over the search field of History, the Settings tab, the confirmation, the row greyed out, the keyboard open again in Reminders |
| `ipad-keyboard-log.txt` | The keyboard's log of that run. Touching Settings takes the keyboard away (11:01:26Z), before the clear (11:01:34Z). The reader is closed (`historyCleared`) before the keyboard is back on screen (11:01:45Z) |

Every text on the screenshots is injected. Pro was forced (Debug build).
