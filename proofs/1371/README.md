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

## URL, e-mail and web search fields, on `12b8e7651`

Taken 2026-12-24 on iOS 26.5 (23F77), iPad mini (A17 Pro) and iPad Pro 13" (M5). The app was built from the content of `12b8e7651` just before that commit was made, so its build stamp reads `402ac4da6`.

One tap on the « . » right of the space bar, then one on the space bar. Same result on both iPads, both ways up:

| Field | At first | « . » on the shifted page | « . » on `#+=` | Space |
| --- | --- | --- | --- | --- |
| URL | `dictus` | `dictus.` | `dictus..` | `dictus.. ` |
| E-mail | `nom@exemple` | `nom@exemple.` | `nom@exemple..` | `nom@exemple.. ` |
| Web search | `dictus` | `dictus.` | `dictus..` | `dictus.. ` |

An ordinary text field has no such key, and neither has the letters page, whose `' .` key already types it.

![](fields-mini-portrait.png)
![](fields-mini-landscape.png)
![](fields-pro13-portrait.png)
![](fields-pro13-landscape.png)

`fields/mini/` and `fields/pro13/` hold every full capture (`tools/field.py`).

**iPhone 17** (`fields/iphone17/`, `tools/phone.py`): develop `63e2b59a4` against this build. The keyboard differs by 0 pixels on all eight pairs (letters, shift, 123, symbols, both ways up). In the full screenshots only the host's blinking caret differs. `phone.py` prints `False` for the host on iOS 26.5: it takes a « Dictate » label for Apple's keyboard, but every capture shows Dictus.

## A slide sideways on a two-symbol key, fixed in `ebd894ab3`

2026-12-24, iPad mini (A17 Pro), iPadOS 26.5 (23F77), docked, French AZERTY. One finger, `axe drag`, 0.25 s, in a fresh field after « mon » (`tools/gestures.py`). Points in the orientation shown.

| Gesture | Upright | Turned | `046631891` | `ebd894ab3` |
| --- | --- | --- | --- | --- |
| « . » to « , » | (623,1013) to (558,1013) | (949,591) to (850,591) | `.` wrong | `,` |
| « , » to « . » | (558,1013) to (623,1013) | (850,591) to (949,591) | `,` wrong | `.` |
| « . » to « , », 20 pt down | (623,1003) to (558,1023) | (949,581) to (850,601) | `'` wrong | `,` |
| « , » to « . », 20 pt down | (558,1003) to (623,1023) | (850,581) to (949,601) | `?` wrong | `.` |
| « . » flicked 24 pt down | (623,1005) to (623,1029) | (949,583) to (949,607) | `'` | `'` |
| « , » flicked 24 pt down | (558,1005) to (558,1029) | (850,583) to (850,607) | `?` | `?` |
| tap « . », tap « , » | (623,1013), (558,1013) | (949,591), (850,591) | `.` `,` | `.` `,` |
| ordinary keys: « 5 » to « 4 », tap « 5 » | (294,884) to (228,884) | (447,419) to (348,419) | `4` `5` | `4` `5` |

- `slide/ipad-before.txt`, `ipad-after.txt`: the runs. `*-gestures.png`: the keyboard they were made on.
- `slide/tests-old-rule.txt`: the new tests with the old rule put back in `TwoSymbolFlick`, red on those slides on all six iPad formats. `tests-fix.txt`: green, in the full suite (5,372 tests, 0 failures). They replay the view's steps in DictusCore; the runs above are the view itself.
- `slide/iphone17.txt`, `slide/iphone17/`: iPhone 17, iOS 26.5, before and after. The same eight taps and slides type the same text, and the keyboard differs by 0 pixels on the eight page captures. `phonegest.py` names the gesture, not a verdict: its « , to . » slide ends inside the 12 pt border cushion, so it types « , » on both builds.

## « · » held on « - », `6fb97a19f`

2026-12-24, iPad mini (A17 Pro), iPadOS 26.5 (23F77), docked, upright, `.?123` page. `tools/hold.py`; `hold/runs.txt`.

![](hold-menu.png)

| On « - » | AZERTY (568,948) | QWERTY (166,1013) | QWERTZ (625,1013) |
| --- | --- | --- | --- |
| tap | `-` | `-` | `-` |
| hold 2.5 s and lift | `·` | `·` | `·` |
| 24 pt down | `-` | `-` | `-` |
| hold, then lift 1.6 keys below | `-` | `-` | `-` |

- On AZERTY, « . » still types `.` tapped or held, and `'` flicked down.
- **Apple** (bottom right of the picture): « - » held on its French iPad keyboard offers « • », « – » and « — », with no « · ». Lifting in place typed « – ».
- `hold/runs-first-try.txt`: a first version opened the menu but typed « - » on lift, because the iPad's popup opens above the finger's reach. « · » is now chosen as it opens. Accent menus are unchanged: a held « e » lifted in place types « e » (`hold/azerty-e-hold.png`).
- **iPhone 17**, iOS 26.5, `ebd894ab3` against this code (`tools/phonehold.py`): « - » tapped or held types `-`, « · » tapped or held on its own key types `·`, before and after. The keyboard differs by 0 pixels on 123, `#+=` and both held keys. On the letters page, taken 3 s after launch, the toolbar differs by at most 2 levels of 255 and the keys not at all.
- `hold/tests-before.txt`: the symbol check without its exception, red on the three layouts before the hold was added. `tests-after.txt`: green; full suite 5,373 tests, 0 failures.
