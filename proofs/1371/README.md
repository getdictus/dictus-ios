# Proofs of PR #1371 (#1354, K4a: Apple's iPad rows)

iOS 27.2 simulators, light mode. Before: develop `63e2b59a4`. After: the branch's code before its commit `91bcb4fe7` (the 13" and iPhone captures and every typing run match it but for comments; the mini page captures were taken just before the flick distance was shortened).

## At a glance

Before, after, and Apple's own keyboard on the iPad mini:

![](mini-portrait-before-after-apple.png)

iPad mini turned, before and after:

![](mini-landscape-before-after.png)

iPad Pro 13", before and after:

![](pro13-portrait-before-after.png)
![](pro13-landscape-before-after.png)

## Folders

- `mini/`, `pro13/`: `before-*` and `after-*`, both ways up, on letters, shift, 123 and symbols. On the mini also English, Spanish and German, caps lock, an iPhone-only app (`after-compat`) and the floating keyboard. On the 13" also a hot rotation (`after-hot-*`). `use-*` were taken during the typing run.
- `iphone17/`: before and after. The keyboard differs by 0 pixels on all eight pairs; in the full screenshots only the host's blinking caret differs.
- `apple/`: Apple's iPad mini keyboard in English, Spanish, German and French; `frames.txt` has each key's accessibility frame. Its `en-symbols` shows the letters: the page tap missed. The English symbols are read from the grey hints of `en-123.png`.
- `tools/`: the scripts. They need `axe`, `simslim`, and KbProbe and keyscan from `proofs/1341`.

## Typing run (`tools/use.py`), same result on the mini and the 13", both ways up

| Action | Field |
| --- | --- |
| « de » and space after « mon » | `monde ` |
| tap both two-symbol keys | `,.` |
| flick each 24 pt down | `?'` |
| right shift, then a | `A` |
| left shift, then the comma key | `?` |
| delete twice | both gone |
| right `.?123`, then first key of rows 1, 2 and first symbol of row 3 | `1@%` |
| return | new line |
| « bonjoir » with the u slipped onto i, space | `Bonjour ` |
| « port » with a low tap on p, space | `port ` |
| swipes | `bonjour maison demain` |

Not proved here: docking a floating keyboard back without closing it (the simulated drag did not dock it).
