# #1213 (issue #1200): the 123 page across a rotation on the iPhone Duo

Evidence for PR #1213. Not product code.

| | |
| --- | --- |
| Before | `develop` `99ba10a1` |
| After | the branch's code, built at `4ec4b40c` (same tree as `b350b319`, the fix commit; the head only adds the verification map) |
| Simulator | `fix-1200-keep-page-on-rotation`, iPhone Duo (`iPhone19,4`), iOS 27.2 `24B91016s`, Xcode 27.2 `27B52`. Created for this PR, deleted after |
| Host | KbProbe (the #785 study's test app) with a second field added: `tools/kbprobe.swift` |
| Keyboard | Dictus, no Full Access, Duo switches off, number row off |
| Postures | hinge helper (`tools/hinge.m`): `angle 0` folded, `angle 180` open, `rotate portrait / landscape-left` |
| Taps | `tools/simtap.m`, digitizer events dispatched inside the simulator (SimulatorKit's HID client from the Mac sent nothing under Xcode 27.2, and `axe` is not installed) |
| Page read | `tools/page.swift`: Vision reads the page key, « ABC » or « #+= » means 123, « 123 » means letters |

## Video

`video/before-after-4-postures.mp4` (51 s): each posture, before then after. 123 is on screen, then the rotation into the posture.

- open upright → open turned
- open turned → open upright
- folded → folded turned
- folded turned → folded

It is a screenshot sequence (about 3 frames a second), not `simctl io recordVideo`. On develop, the folded turn lost the page only inside the full four-posture sequence (`tools/trials.sh`). 38 folded turns filmed with `recordVideo` or driven on their own all kept it. The frames come from inside that sequence: develop's folded tries 2 and 4 lost the page.

`sheet-before-after.png`: the frame after each turn, develop on top, the fix below. The files are in `captures/`.

## Results, 4 tries per posture

123 is set before each try, and the page is read after the turn. Files: `results/develop.txt` and `results/fix.txt`.

| Arrival posture (turn) | develop: page lost | fix: page lost |
| --- | --- | --- |
| Open turned (from open upright) | 4/4 | 0/4 |
| Open upright (from open turned) | 4/4 | 0/4 |
| Folded turned (from folded) | 2/4 | 0/4 |
| Folded (from folded turned) | 2/4 | 0/4 |
| Control: fold, unfold (#1160) | 0/4, 0/4 | 0/4, 0/4 |

Repeat runs:

| Run | Folded postures lost | Open postures lost |
| --- | --- | --- |
| develop (`develop-rerun.txt`) | 4 in 8 | 8/8 |
| develop (`develop-frames.txt`) | 4 in 8 | 8/8 |
| fix (`fix-frames.txt`) | 0/24 (with the fold and unfold) | |

### Changing field and hiding (`results/fields-*.txt`, 4 tries each)

| Action with 123 on screen | develop | fix | Apple |
| --- | --- | --- | --- |
| Another field, keyboard up | 123 | 123 | letters |
| Back to the first field, keyboard up | 123 | 123 | letters |
| Hidden, then shown in the same field | letters | letters | letters |
| Hidden, then shown in another field | letters | letters | letters |

The fix changes nothing here. A keyboard shown again still opens on the letters (#889). A field change with the keyboard up keeps 123 on develop already. Apple goes back to the letters there; that gap predates this PR, which leaves it alone.

### Apple's keyboard on the same simulator (`results/apple-trials.txt`)

Same driver, KbProbe launched with `-systemKeyboard YES`:
- open upright ↔ open turned: back to the letters 4/4;
- folded ↔ folded turned: keeps 123 4/4;
- fold, unfold: back to the letters 4/4.

So on the Duo, Apple loses the page each time iOS re-presents its keyboard. Dictus keeps it across every turn, fold and unfold. That is #1160's rule, and what #1200 asks for.

## Cause (`logs/cause-develop.log`)

After some turns, iOS takes the keyboard off screen and puts the **same controller** back 2 to 5 ms later. That second `viewWillAppear` ran `showLettersOnAppearance()` right after #982's rebuild had kept the page:

```
12:23:29.491 instanceID=1A8ACB99 action=viewWillTransition details=to=528x268 onScreen=true
12:23:29.517 instanceID=1A8ACB99 action=reloadLayout_begin details=rebuild=transition keptPage=symbols1 …
12:23:29.858 instanceID=1A8ACB99 action=viewDidDisappear details=… hasWindow=false …
12:23:29.860 instanceID=1A8ACB99 action=viewWillAppear_entry …        ← back to the letters here
```

A folded try that kept the page has no `viewDidDisappear` / `viewWillAppear` pair: iOS did not re-present.

After the fix (`logs/fix-trials.log`), each re-presentation is logged and keeps the page:

```
action=appearanceKind details=rebuild=transition sinceTransition=0.681 sinceDisappearance=0.004 page=symbols1
```

A real appearance logs `rebuild=appearance` (`logs/fix-fields.log`). Across all fix runs, the 26 re-presentations were classified `transition`. Every hide-and-show was classified `appearance`.

## Tools

`tools/`:
- `lib.sh`, `trials.sh`, `fields.sh`: the drivers.
- `simtap.m`: the tap.
- `hinge.m`: the hinge, from `proofs/1162`.
- `page.swift`: the page reader.
- `frames2mp4.swift`: the video.
- `kbprobe.swift`: the host.
