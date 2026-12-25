# Proofs of #1387: a letter held and lifted on Apple's iPad keyboard

2026-12-25, iPadOS 26.5 (23F77) simulators, one at a time: iPad mini (A17 Pro), iPad Air 11" (M4), iPad Pro 13" (M5). No Dictus. A text field ending in « mon », the key held 1 s (2.2 s when captured) and lifted in place.

**Docked:** the middle option of the lower row is selected, the left one of two; lifting types it. With one option, nothing is selected and lifting types the plain letter. **Floating:** as on the iPhone, the letter itself is selected.

| Rule | Captures |
| --- | --- |
| Five options, the middle one | `mini-fr/a.png`, `e`, `u`, `i`, `o` |
| Not the nearest to the finger | `mini-fr/a.png` (pushed by the screen edge), `mini-fr/n.png` |
| Even count, the left of the two | `mini-fr/n.png`, `mini-fr/apos.png`, `mini-fr/comma.png`, `mini-de/u.png`, `mini-de/s.png` |
| One option, none selected | `mini-fr/y.png`, `mini-es/n.png`, `mini-es/s.png`, `mini-de/y.png` |
| It follows the layout, not the letter | `mini-es/a.png`, `13-portrait/e.png`, `13-portrait/a.png`, `13-portrait/c.png` |
| Floating, the letter itself | `mini-floating/` |

![](mini-fr/a.png)
![](mini-fr/n.png)
![](mini-fr/y.png)
![](13-portrait/e.png)
![](mini-floating/e.png)

`logs/`: one line per series, `typed` is the exact text of each try and `blue` the selected option's centre and size in points, null when none was found or no capture was taken. `back.jsonl` holds the moves made with the popup of « e » open. `tools/`: the scripts; they need `axe`, `simslim`, ImageMagick and KbProbe from `proofs/1341`.

## Second round

`orders.md`: the full order of every menu, four languages, three sizes. `round2/<size>/<keyboard>-<key>.png`: the captures (`up` uppercase, `side` landscape, `rest` letters outside Dictus's lists, `late` a second capture in the same hold, `deq` German QWERTY, `esq` Spanish QWERTY; `deqp` and `esqp` are the layouts the 13" refused). `round2/13-first/`: captures replaced because taken before the menu opened. `logs/r2-*`, `tools/all.py`, `tools/orders.py`: how it was measured and counted.
