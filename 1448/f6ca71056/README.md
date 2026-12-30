# Head `f6ca71056`

Second review of `85e063ef1`: three threads. This head is on #1449 at `f479a2a8a`.

| File | What it shows |
|---|---|
| `results.txt` | Every suite: passed, failed, skipped |
| `red-then-green.txt` | The three new tests on the old behaviour, then on this head |
| `orphan-row.txt` | Settings on screen for more than a minute, then an audio left alone in the inbox: the row becomes available without leaving the page |
| `ipad-1` to `ipad-5` | iPad Pro 13" (M4) simulator, iOS 26.5, landscape, everything by touch: the reader open over the search field of History, the Settings tab, the confirmation, the row greyed out, the keyboard open again in Reminders |
| `ipad-keyboard-log.txt` | The keyboard's log of that run. Touching Settings takes the keyboard away (12:16:13Z), before the clear (12:16:21Z). The reader is closed (`historyCleared`) before the keyboard is back on screen (12:16:35Z) |

Every text on the screenshots is injected. Pro was forced (Debug build).
