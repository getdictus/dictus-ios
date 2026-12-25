# Proofs of PR #1423 (#1387): the docked iPad's accent menus in Dictus

2026-12-25, iPadOS 26.5 simulators, one at a time: iPad mini (A17 Pro), iPad Air 11" (M4), iPad Pro 13" (M5). « Before » is `develop` fe2277810, « after » the branch before its rebase (app code unchanged since). A field ending in « mon »; the key is held 2.2 s and lifted.

- `sheets/<size>-<orientation>.png`: before on the left, after on the right; the keyboard while held, then the field once lifted.
- `logs/before.jsonl`, `logs/after.jsonl`: what each gesture typed. **64 gestures** each: mini 22, 11" 21, 13" 21. The rows « held 4 s » are extra holds, counted apart.
- `iso/`: 13", German QWERTY a, o, u, held 4 s, twice each: the plain letter all six times. Five captures show the menu open with nothing selected; the sixth (`o2`) was taken after the lift.
- `empty/`: the only hold of these series that typed nothing (`develop`, 11", first French « e »). **Apple's keyboard was on screen**, see `11-fr-e-empty0.png`; Dictus came up after it. Count: 0 after, 1 before.
- An earlier trial run of the new code had one such hold on the mini. **Cause not established, capture lost** (overwritten by the next one).

Spanish « n » on the 13", portrait and landscape: the menu is open (ñ ń) with nothing selected, and lifting types « n ».

Captures taken outside the hold in the first series, and replaced on the sheets by a second hold of the same build: 11" before (fr a, de s, es n in landscape), 13" after (German QWERTY a), and mini after (fr e in landscape, from the trial run). Still outside the hold: 13" before, German QWERTY « s », and 11" after, French « E » (two tries; the field shows « É », and the same menu is on the mini and 13" sheets).

## Tests

- `logs/test-branch.log`: the grid tests on the branch (729666641), 19 run, 1 skipped, 0 failures.
- `logs/test-develop.log`: the same file on `develop` (119f44896): 6 failures, all in `testAnAccentHoldOnADockedIPad`.
- The slide of that test ends 40 pt above the key. The test's grid opens its menu higher than a real iPad does: 52 pt above the key's cell, reached from 28 pt (one option) lower. On the real mini keyboard the same slide at 20 pt already picks the accent.
- `swift test`: 5494 tests, 9 skipped, 0 failures.
