# Trackpad slant (#1404, PR #1445): the remaining measurements, after the merge

2026-12-29, simulators only. The measured app is the build of `38ae51c5b`; the merge commit `17e7fe0b9` has the same git tree, so the code is the same.
"Before" is develop `489c14844` (the iPad cells were played earlier the same evening, the iPhone ones in this session).

## Gestures

Test app, `UITextView`, five lines, caret on line 3, column 13 (written line:column) unless said otherwise. iPad mini (A20 Pro) and iPhone 17, iOS 27.2,
portrait. The drags are `axe drag`: 0.8 s hold, then 0.5 s in 30 steps. The gestures with a rest or a few samples are `axe batch` (`*.steps`, made by
`tools/gest.py`). "Off" and "on" are the switch « Trackpad : vitesse d'Apple ».

## Results

Every valid pass is in the table; one value means that all passes gave the same.

**iPad mini**

| Drag | Apple | Before, off | After, off | Before, on | After, on |
|---|---|---|---|---|---|
| 60 left, 30 down | 4:5 | 3:5 | 4:5 | 3:5 | 4:5 |
| 60 right, 30 down | 4:20 | 3:20 | 4:20 | 3:20 | 4:20 |
| 30 straight down | 4:13 | 4:13 | 4:13 | 4:13 | 4:13 |
| 30 straight up | 2:13 | 2:13 | 2:13 | 2:13 | 2:13 |
| 60 left | 3:7, 3:6, 3:7 | 3:5 | 3:5 | 3:5 | 3:5 |
| 60 right | 3:18, 3:18, 3:19 | 3:20 | 3:20 | 3:20 | 3:20 |
| 60 left, 30 up | 1:5, 1:5, 2:6, 1:5 | 1:5 | 1:5 | 2:5, 2:4, 2:4 | 2:5 |
| 80 left, 8 down | 3:2 | 3:2 | 3:2 | 3:1 | 3:1 |
| 80 left, 12 down | 4:2 | 3:2 | 3:2 | 3:1 | 3:1 |
| 80 left, 20 down | 4:1 | 3:2 | 3:2 | 3:1 | 3:1 |
| 60 along with 15 down, then 30 back with 7.5 down, quick | 5:11, 5:0, 5:11 | 3:8 | 3:9, 3:8, 3:8 | 3:10, 3:11, 3:9 | 3:11, 3:12, 3:12 |
| 40 along, 0.4 s rest, 60 along with 30 down (30 samples), from 3:20 | 4:9 | 3:8 | 4:8 | 3:8 | 4:8 |
| 52 along with 20.28 down, then 3 back with 1.17 down, quick | 5:0 | 3:4 | 3:4 | 3:0 | 3:0 |
| 40 along, 0.4 s rest, 60 along with 30 down in 3 samples, from 3:20 | 5:0 | 3:5, 3:4, 3:4 | 5:3, 5:4, 4:4, 5:4 | 3:0 | 4:0 |
| 52 along with 20.28 down, 0.4 s rest, 5 along with 3 down | 5:0 | 3:3 | 3:3 | 3:0 | 3:0 |
| 11 down, 1 up eleven times, 0.4 s rest, 15 along with 8 down | 4:13 | 3:11 | 3:11 | 3:8 | 3:8 |

**iPhone 17**

| Drag | Apple | Before, off | After, off | Before, on | After, on |
|---|---|---|---|---|---|
| 60 left, 30 down | 4:5 | 3:5 | 4:5 | 3:5, 3:4, 3:4 | 4:5 |
| 30 straight down | 4:13 | 4:13 | 4:13 | 4:13 | 4:13 |
| 60 left | 3:7 | 3:5 | 3:5 | 3:5 | 3:5 |
| 80 left, 12 down | 4:2 | 3:2 | 3:2 | 3:1 | 3:1 |

## Passes

206 valid passes in this session and 18 rejected (the two `ipad-develop-*` cells: 96 valid, 14 rejected). Three valid passes per cell, plus one replay after
each of the three stops below. A pass is rejected when the keyboard's trace shows that the tool did not deliver the gesture: travel missing, or an unwanted gap
over 50 ms. Rejected passes stay in `passes.txt` with their reason. None of them ended on another line than the valid passes of its cell. Apple's keyboard has no
trace, so what it received cannot be checked: for the quick gestures, the tool may have delivered less than asked.

## Differences with the PR description

The run stopped at each unexpected line, and the gesture was replayed once.

1. **Apple, iPad, 60 left and 30 up:** 1:5 three times, 2:6 once. The caret reached line 1, then came back at the end. The description has 1:5. This is Apple's
   keyboard, on a drag up.
2. **Dictus, iPad, switch off, a rest then a quick slant in three samples:** 5:3, 5:4, 4:4, 5:4. One line down was expected. At about 1,000 pt/s, develop's speed gain
   doubles the last two steps, and sideways speed counts in that gain. The description has this as a limit ("A quick slant can go down two lines"), without
   a figure for this gesture. Two of the three stops are this gesture. After the first, line 5 was expected instead of 4; after the second, both were accepted. Apple
   goes to line 5 too. At normal speed (30 samples) the same slant reaches line 4, three times out of three.
3. **Apple, iPad, 60 left:** 3:7, 3:6, 3:7. The description has 3:7.

No drag under the slope changed line on Dictus. Every cell of the description's main table is confirmed for Dictus on the final code, with the switch off and on.

New: Apple's keyboard on iPhone 17, which the description lists as not measured. It goes to line 4 with 80 left and 12 down, as on the iPad; Dictus stays on line 3, on purpose.
On the reviews' quick drags under the slope, Apple changes line and Dictus does not.

## Not checked

A physical iPhone or iPad, iOS 26, the split keyboard. Not played again on the final code: the one-line fields, landscape, the floating keyboard and the latency; the description gives their
figures with the versions they come from. The reviews' gestures were not played on iPhone.

## Files

One folder per cell: `passes.txt` (every pass), `trace*.log` (the keyboard's trace), `build.txt` (the installed build), `*.png` (the first valid pass), `stdout.txt`. In
`ipad-dictus-off`, `trace-part1.log` and `trace-part2.log` are the runs before the two stops. `ipad-apple` was played in two runs. `tools/` has the scripts; `table.py` rebuilds the table.
