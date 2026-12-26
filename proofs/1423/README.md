# Proofs of PR #1423 (#1387): the docked iPad's accent menus in Dictus

2026-12-25, iPadOS 26.5 simulators, one at a time: iPad mini (A17 Pro), iPad Air 11" (M4), iPad Pro 13" (M5). « Before » is `develop` fe2277810, « after » the branch before its rebase (app code unchanged since). A field ending in « mon »; the key is held 2.2 s and lifted.

- `sheets/<size>-<orientation>.png`: before on the left, after on the right; the keyboard while held, then the field once lifted.
- `logs/before.jsonl`, `logs/after.jsonl`: what each gesture typed. **64 gestures** each: mini 22, 11" 21, 13" 21. The rows « held 4 s » are extra holds, counted apart.
- `iso/`: 13", German QWERTY a, o, u, held 4 s, twice each: the plain letter all six times. Five captures show the menu open with nothing selected; the sixth (`o2`) was taken after the lift.
- `empty/`: the only hold of these series that typed nothing (`develop`, 11", first French « e »). **Apple's keyboard was on screen**, see `11-fr-e-empty0.png`; Dictus came up after it. Count: 0 after, 1 before.
- An earlier trial run of the new code had one such hold on the mini. **Cause not established, capture lost** (overwritten by the next one).

Spanish « n » on the 13", portrait and landscape: the menu is open (ñ ń) with nothing selected, and lifting types « n ».

Captures taken outside the hold in the first series, and replaced on the sheets by a second hold of the same build: 11" before (fr a, de s, es n in landscape), 13" after (German QWERTY a), and mini after (fr e in landscape, from the trial run). Still outside the hold: 13" before, German QWERTY « s », and 11" after, French « E » (two tries; the field shows « É », and the same menu is on the mini and 13" sheets).

## Two fingers (review of 2026-12-26)

Question: what happens when finger A holds « e » and finger B lands on another key? Played on simulators with `tools/two-fingers/hid.swift`, which puts down two real, staggered contacts. Three builds: `develop` 119f44896, the reviewed head 729666641, the fix 97ce97123 (the commit after it only changes a test).

**The text alone does not prove that B touched the screen**: « é » also comes out without B. So the runs below use a **test build** (`tools/two-fingers/trace.py`, never committed) whose keyboard writes every touch it receives, and whether the menu is open. Logs: `two-fingers/logs/trace-*.jsonl` (`trace` = the summary in ms after A lands, `raw` = the lines). `notrace-*.jsonl` are earlier runs of the plain builds.

iPad mini, iPadOS 26.5, French AZERTY, 5 tries per line:

| Gesture | develop | 729666641 | fix |
|---|---|---|---|
| **1.** B lands on « r » at 150, 300 or 450 ms and stays; both lift at 1.5 s | er 15/15 | er 15/15 | er 15/15 |
| **1.** B taps « r » at 300 or 450 ms (80 ms); A lifts at 1.5 s | er 10/10 | er 10/10 | er 10/10 |
| **2.** Menu open, B taps « p » at 1.4 s; A lifts at 2.6 s | e 5/5 | **e 5/5** | é 5/5 |
| **2.** Menu open, B taps « r » at 1.4 s; A lifts at 2.2 s | e 5/5 | **e 5/5** | é 5/5 |
| **2.** Menu open, B lands on « p »; both lift together | e 5/5 | é 5/5 (2/5 without the trace) | é 5/5 |
| **2.** Menu open, B lands on « p » and slides 400 pt left | not run | **è 5/5** (without the trace) | é 5/5 |
| A alone, held | e 3/3 | é 3/3 | é 3/3 |

- **Sequence 1 does not happen with real fingers.** Once B has landed before 0.5 s, iOS no longer recognizes A's long press: no call at all in the trace, on any of the three builds, for a B landing between 92 and 477 ms. The reviewed head was also tried without the trace at 50, 150, 300, 400, 450 and 480 ms: 45 tries, each letter once. The guard stays, covered by a unit test only.
- **Sequence 2 is real on 729666641.** B lands about 0.9 s after the menu opened, and its lift closes the menu and types « e ». With the fix the menu stays open until A lifts. `two-fingers/mini-tap-p-video.png`: 729666641 above, the fix below; before B, about when B lands, after B lifted, after A lifted.
- On `develop` nothing is selected in the menu, so « e » is the normal result there, with or without B. The text cannot show a defect.

iPhone 17, iOS 27.2, the same series on `develop` and on the fix, both with the trace: the same text for the same gesture. Sequence 1: er 25/25 on each. Sequence 2: e 15/15 on each. Hold: e 3/3, tap: e 3/3, slide up and left: é 3/3, on each. No letter came out twice.

Slide sideways, one key to the right, from four heights of the key, on « e » and « u », 3 tries each: the fix types the plain letter 24/24. On 729666641 a start at 5 % of the height typed « é » and « ù » (6/6), the three others the plain letter (18/18).

One finger on the fix: mini, hold é 3/3, tap e 3/3, slide ê 3/3; 13", hold ê 3/3, tap e 3/3, slide ę 3/3.

**Fast typing**, letters two by two with overlapping fingers, three sentences at three speeds. `develop`: 9 of 9 exact. The fix: 8 of 9. The miss is the first sentence after the simulator started: « demain on sang un ome » for « demain on mange une pomme », with 21 landings logged for 25 letters. No menu opens in the video. **Cause not established.** The same sentence was then played 6 times on the fix with the trace: 6 of 6 exact, the menu never open.

Limits of the tool: A cannot lift before B while B stays down. B « taps » or both lift together. Two first series, whose contacts were badly timed, were thrown away, as were two iPhone runs that stopped before the first gesture.

## Tests

`KeyGridWidthTests`, 25 run, 1 skipped. Logs: `logs/grid-tests-*.log`.

| Test | iPhone simulator, 729666641 | iPad mini simulator, 729666641 | Fix, both |
|---|---|---|---|
| the six new tests | red | red | green |
| `testAnAccentHoldOnADockedIPad`, four starting heights | **green** | red (« é » for « e », from 5 % and 25 %) | green |

The four heights are not red on an iPhone simulator, the kind CI uses: the keyboard asks the hardware which rows to draw, so the test gets the iPhone's rows there, with the menu 52 pt or more above the key. On `develop` (`grid-tests-iphone-sim-develop.log`, test file of 97ce97123): 24 failures, in seven tests.

`swift test`: 5494 tests, 9 skipped, 0 failures.

### First version of this PR

- `logs/test-branch.log`: the grid tests on the branch (729666641), 19 run, 1 skipped, 0 failures.
- `logs/test-develop.log`: the same file on `develop` (119f44896): 6 failures, all in `testAnAccentHoldOnADockedIPad`.
- The slide of that test ends 40 pt above the key. The test's grid opens its menu higher than a real iPad does: 52 pt above the key's cell, reached from 28 pt (one option) lower. On the real mini keyboard the same slide at 20 pt already picks the accent.
