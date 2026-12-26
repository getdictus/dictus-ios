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

## Second review round (2026-12-26): where the plain letter comes back

French « e » after « Bonjour tout le mon », iPadOS 26.5, 3 tries per gesture. Distances are from the middle of the key as drawn. `hold-spots/apple.jsonl`: Apple's keyboard. `hold-spots/dictus-b35e59abc.jsonl`: this branch (the commits after b35e59abc only change a test).

| iPad | Gesture | Ends at (x, y) | Apple | Dictus |
|---|---|---|---|---|
| mini portrait | still, middle | 0, 0 | é é é | é é é |
| mini portrait | still, bottom of the keycap | 0, 25.8 | é é é | é é é |
| mini portrait | still, in the gap under it | 0, 30.8 | d d d | d d d |
| mini portrait | 8 pt down across the keycap's bottom | 0, 31.8 | e e e | e e e |
| mini portrait | middle to the same place | 0, 31.8 | e e e | e e e |
| mini portrait | still, right edge of the keycap | 25.2, 0 | é é é | é é é |
| mini portrait | still, in the gap beside it | 31.8, 0 | r r r | **é é é** |
| mini portrait | 8 pt right, out of the keycap | 32.2, 0 | é é é | é é é |
| mini portrait | 8 pt right, into the next key | 37.2, 0 | é é é | é é é |
| mini portrait | middle to the next key's edge | 37.2, 0 | è è è | **e e e** |
| mini portrait | 8 pt up from the keycap's top | 0, -32.8 | é é é | é é é |
| mini portrait | 8 pt down, on the keycap | 0, 4 | é é é | é é é |
| mini portrait | middle to 25 pt down | 0, 25 | not measured | é é é |
| mini portrait | middle to 28 pt down | 0, 28 | not measured | é é é |
| mini portrait | middle to 33 pt down | 0, 33 | not measured | e e e |
| mini landscape | still, middle | 0, 0 | é é é | é é é |
| mini landscape | still, bottom of the keycap | 0, 35.5 | é é é | é é é |
| mini landscape | still, in the gap under it | 0, 41.5 | d d d | d d d |
| mini landscape | 8 pt down across the keycap's bottom | 0, 41.5 | e e e | e e e |
| mini landscape | middle to the same place | 0, 41.5 | e e e | e e e |
| mini landscape | still, right edge of the keycap | 41.8, 0 | é é é | é é é |
| mini landscape | still, in the gap beside it | 49.2, 0 | r r r | **é é é** |
| mini landscape | 8 pt right, out of the keycap | 48.8, 0 | é é é | é é é |
| mini landscape | 8 pt right, into the next key | 54.8, 0 | r r r | **é é é** |
| mini landscape | middle to the next key's edge | 54.8, 0 | è è è | **e e e** |
| mini landscape | 8 pt up from the keycap's top | 0, -42.5 | é é é | é é é |
| mini landscape | 8 pt down, on the keycap | 0, 4 | é é é | é é é |
| mini landscape | middle to 30 pt down | 0, 30 | ? e e | e e e |
| mini landscape | middle to 34 pt down | 0, 34 | e e e | e e e |
| mini landscape | middle to 38 pt down | 0, 38 | e e e | e e e |
| 13 portrait | still, middle | 0, 0 | ê ê ê | ê ê ê |
| 13 portrait | still, bottom of the keycap | 0, 27 | ê ê ê | ê ê ê |
| 13 portrait | still, in the gap under it | 0, 31 | e e e | **d d d** |
| 13 portrait | 8 pt down across the keycap's bottom | 0, 33 | e e e | e e e |
| 13 portrait | middle to the same place | 0, 33 | e e e | e e e |
| 13 portrait | still, right edge of the keycap | 30, 0 | ê ê ê | ê ê ê |
| 13 portrait | still, in the gap beside it | 34, 0 | ê ê ê | ê ê ê |
| 13 portrait | 8 pt right, out of the keycap | 37, 0 | ê e ê | ê ê ê |
| 13 portrait | 8 pt right, into the next key | 39.5, 0 | ê ê ê | ê ê ê |
| 13 portrait | middle to the next key's edge | 39.5, 0 | ë ë ë | **e e e** |
| 13 portrait | 8 pt up from the keycap's top | 0, -34 | ê ê ê | ê ê ê |
| 13 portrait | 8 pt down, on the keycap | 0, 4 | ê ê ê | ê ê ê |
| 13 portrait | middle to 30 pt down | 0, 30 | ê ê ê | ê ê ê |
| 13 portrait | middle to 33 pt down | 0, 33 | e e e | e e e |
| 13 portrait | middle to 36 pt down | 0, 36 | e e e | e e e |
| 13 landscape | still, middle | 0, 0 | ê ê ê | ê ê ê |
| 13 landscape | still, bottom of the keycap | 0, 35.5 | ê ê ê | ê ê ê |
| 13 landscape | still, in the gap under it | 0, 40.5 | e e e | **d d d** |
| 13 landscape | 8 pt down across the keycap's bottom | 0, 41.5 | e e e | e e e |
| 13 landscape | middle to the same place | 0, 41.5 | e e e | e e e |
| 13 landscape | still, right edge of the keycap | 40.2, 0 | ê ê ê | ê ê ê |
| 13 landscape | still, in the gap beside it | 45.8, 0 | r r r | **ê ê ê** |
| 13 landscape | 8 pt right, out of the keycap | 47.2, 0 | ê ê ê | ê ê ê |
| 13 landscape | 8 pt right, into the next key | 51.2, 0 | ê ê ê | ê ê ê |
| 13 landscape | middle to the next key's edge | 51.2, 0 | ë ë ë | **e e e** |
| 13 landscape | 8 pt up from the keycap's top | 0, -42.5 | ê ê ê | ê ê ê |
| 13 landscape | 8 pt down, on the keycap | 0, 4 | ê ê ê | ê ê ê |
| 13 landscape | middle to 30 pt down | 0, 30 | ê ê ê | ê ê ê |
| 13 landscape | middle to 34 pt down | 0, 34 | ê ê ê | ê ê ê |
| 13 landscape | middle to 38 pt down | 0, 38 | e e e | e e e |

57 gestures have an Apple value: 47 types the same, 10 differ (**bold**). In the 13" upright row « 8 pt right, out of the keycap », Apple gave one « e » of three: cause unknown; counted as the same. One Apple reading on the mini (turned, 30 pt) failed: the other two are « e ».

Captures during the hold, `hold-spots/<size>-<way>-<place>-<keyboard>.png`: finger still at the bottom of the key, and in the gap under it. Some were taken before or after the hold, on a busy Mac; the text typed is in the logs.

**Defect found this way.** On f2a499424 (never pushed), a hold in the gap under « e » typed « é » 3 of 3 on the mini, with e's menu drawn over « d ». Fixed in b35e59abc: « d », as Apple's mini.

**Tool failures, not counted.** `hold-spots/dictus-f2a499424-stopped.jsonl`: from the third try of « middle to the same place », every result is empty. The touches were never sent: the touch tool answered « The input was refused. No input was sent. », also after a restart. The script now stops at the first touch not sent. A later series ended before any touch (simulator not started in 10 minutes), and the 13" turned series was cut 4 gestures before its end; those 4 were played afterwards.

### Tests

`logs/grid-tests-round2-*.log`, `KeyGridWidthTests`:

| Code | Simulator | Result |
|---|---|---|
| cfcd2817 as pushed | iPad 13" | 25 run, 1 failure: 30 pt down, « é » for « e » |
| cfcd2817 with the new tests and the size they set | iPad mini | 28 run, 4 failures |
| 472b21392 | iPad mini | 28 run, 1 skipped, 0 failures |
| 472b21392 | iPad 13" | 28 run, 1 skipped, 0 failures |
| 472b21392 | iPhone 17 | 28 run, 2 skipped, 0 failures |

`testAHoldOffTheKeyDrawnBelongsToTheKeyTheTouchWasGiven` runs on the mini only: the test grid has no gap between the keys on the others. The commit after 472b21392 only changes its skip message.

## Fast typing, 20 + 20

`fast-typing/`, iPad mini, « demain on mange une pomme », overlapping fingers, touch log on. `tools/lost.py` compares the touches sent, received and written.

| Version | Passes | Exact | Sent / received / written |
|---|---|---|---|
| develop 119f44896, right after a restart | 5 | 5 | 130 / 130 / 130 |
| develop, others | 15 | 13 | 390 / 388 / 388 |
| 97ce97123, right after a restart | 5 | 5 | 130 / 130 / 130 |
| 97ce97123, others | 15 | 15 | 390 / 390 / 390 |
| b35e59abc (the pushed app code), right after a restart | 1 | 1 | 26 / 26 / 26 |
| b35e59abc, others | 3 | 3 | 78 / 78 / 78 |

Both misses are on develop: the « m » of « mange » never reached the keyboard (« demain on ange une pomme »). The menu never opened. The Mac was busy (load 26 to 91, and 88 to 112 for the last four, in the logs). One batch of the fix stopped before any touch (simulator tool error) and was played again. The first miss, in the earlier 9 sentences, had no touch log: where its letters were lost is not proven.
