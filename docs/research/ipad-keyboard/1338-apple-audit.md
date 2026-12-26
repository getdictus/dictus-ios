# Apple's iPad keyboard against Dictus, key by key (#1338)

Every gap between Apple's iPad keyboard and Dictus, one per line, then the fixes grouped in lots. Documentation only: no code changed, no issue created.

It starts from what is already measured and does not redo it: the [iPad study](README.md) (#1167), its toolbar section (#1181), the key plane (K2, #1313) and the declared height (K3, #1310 / PR #1315).

## In short

1. **After K2 and K3, the height of the keys is right.** Row heights, row pitch, gaps and side margins are Apple's on the iPad mini, 11" and 13". What is left is which keys there are, and how wide.
2. **PR #1315 leaves 20 pt too many above the first row**, on every iPad and both ways up. iPadOS already adds 20 pt under the keys, and the declared height counts them a second time. Worth fixing before that PR is merged (gap 24).
3. **The space bar is two thirds of Apple's or less.** Apple's takes 43 to 51 % of the screen's width; Dictus's takes 28 to 29 %. The cause is the bottom row: Dictus keeps return there, and draws `.?123` and emoji wider than Apple's keys.
4. **Moving return to row 2, as Apple does, gives Dictus Apple's space bar to the point, with the emoji key kept.** Emoji takes the slot of Apple's dictation key, and Dictus's microphone stays in its bar.
5. **Home-button iPads are not in Dictus's table.** The iPad 9 (810 pt wide, like the iPad 7 and 8) gets Apple's **mini** keyboard, without tab or caps lock, and Dictus takes it for an 11". Home-button iPads also have no empty band under the keys.
6. **Six lots** are proposed at the end, and four decisions for Pierre.

## How it was measured

- **Apple:** KbProbe (#1167's probe app, one text field) on eight iPad simulators, one at a time, 22 December 2026, Xcode 27.2. Letters, shift, `.?123` and `#+=` pages, upright and turned. Keycaps are read from the screenshots with `keyscan` (#785), key names from the accessibility tree. The mini, 11" and 13" give the same rows as #1167, within 0.5 pt.
- **Dictus:** not rebuilt. The captures of PR #1315 (`f85d428d`, 22 December, [`proofs/1315`](https://github.com/getdictus/dictus-ios/tree/proofs/1315/proofs/1315)) were scanned with the same tool. They hold K2 and K3, so **every « Dictus » figure below is Dictus with PR #1315 merged**.
- **Dictus's space bar in an ordinary field is computed, not scanned.** The captures show Safari's address field, where a « . » key takes one unit from the bar (#1148). The rule is `KeyPlaneGeometry`'s: a unit is `(width − 2 × inset − 9 × gap) / 10`, and the bar is 3 units and 2 gaps. The same rule gives the address-field bar as scanned, within 0.5 pt.
- French AZERTY, light mode, points, ±0.5 pt. P is upright, L is turned.

## What already matches

With K2, K3 and K6a, on the mini, 11" and 13", upright and turned: key height, row pitch, gap between keys, side margin, bottom margin, suggestion slot width, globe key first in the bottom row, hide key last.

## Apple's key widths

What a fix has to draw. Heights, pitch, gaps and margins are already in `PadKeyboardGeometry`.

| | mini P | mini L | 11" P | 11" L | 13" P | 13" L |
| --- | --- | --- | --- | --- | --- | --- |
| Letter | 54.5 | 87.5 | 55 | 79 | 64 | 84.5 |
| Tab | none | none | 55 | 79 | 102.5 | 135.5 |
| Caps lock | none | none | 74.5 | 107 | 118.5 | 157.5 |
| Empty start of row 2 | 13.5 | 20.5 | 0 | 0 | 0 | 0 |
| Delete | 81 | 128 | 87.5 | 125.5 | 102.5 | 135.5 |
| Return | 67.5 | 108 | 68 | 97.5 | 64 above, 47.5 below | 84.5 above, 63 below |
| Left shift | 57.5 | 92.5 | 120 | 172 | 83 | 110 |
| Right shift | 77.5 | 123 | 87.5 | 125.5 | 154 | 205 |
| Globe, left `.?123`, dictation (each) | 57 | 89 | 59 | 80 | 89 | 117.5 |
| **Space** | **330** | **527** | **400** | **601** | **447.5** | **598.5** |
| Right `.?123` | 91.5 | 140 | 87.5 | 119.5 | 138 | 182 |
| Hide keyboard | 91.5 | 140.5 | 88 | 119.5 | 137.5 | 182.5 |

## Older iPads

Apple's keyboard follows the width of the screen, and whether the iPad has a Home button.

| iPad (simulator) | Screen | Home button | Apple's keyboard, P / L | Letter keys, P / L (height × width) | Gap, side margin, P | Under the last row, P / L | Tab, caps lock | Dictus takes it for |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| mini 5 (iPadOS 26.5) | 768 × 1024 | yes | 320 / 408 | 55.5 × 55.5 / 75 × 76 | 12, 6 | 8 / 10 | no | mini: right rows, wrong bottom margin |
| **iPad 9** (iPadOS 27.2) | 810 × 1080 | yes | 320 / 408 | 55.5 × 59 / 75 × 80.5 | 12, 6 | 8 / 10 | **no** | **11": wrong keyboard** |
| Air 3 (iPadOS 26.5) | 834 × 1112 | yes | 320 / 402 | 55.5 × 54 / 73.5 × 73.5 | 12, 12 | 8 / 10 | yes | 11": right rows, wrong margins |
| Pro 11", 4th gen. (27.2) | 834 × 1194 | no | 340 / 428 | 55.5 × 56 / 74 × 80 | 10, 9 | 28 / 31 | yes | 11": within 1.5 pt |
| Pro 12.9", 4th gen. (27.2) | 1024 × 1366 | no | 403 / 498 | 58 × 63.5 / 75 × 84 | 7, 3.5 | 24 / 24 | yes, five rows | 13": right |

- **The limit between the mini's keyboard and the 11" one is between 810 and 820 pt.** Dictus's is 800 (`PadKeyboardSize.forScreen`). At 815, every iPad above falls on the right side.
- **No band under the keys with a Home button.** On the iPad 9, iPadOS puts its 55 pt bar over a third-party keyboard and nothing under it, where the recent iPads get 55 + 20. Checked with a bare test keyboard, whose area reaches the bottom of the screen. Dictus counts 20 everywhere (`systemBottomBand`).
- **Space bar on the iPad 9:** Apple's is 384 / 449. Dictus's, with the 11" rows, would be 230.6 / 305.2 (computed).
- **Bottom row:** `.?123` comes before the globe on the mini 5 and the iPad 9, after it on all the others.
- The iPad 7 and 8 have the iPad 9's screen and the Pro 10.5" has the Air 3's. They were not run. The iPad 6 and other 768 pt iPads stop at iPadOS 17 or before, whose keyboard cannot be captured here.

## The gaps

**Fix size:** S is a few constants or one key, M a page of keys, L several parts at once or a new behaviour. **Lot** refers to the last section.

### Bottom row

| # | Apple | Dictus | Proposed fix | Fix size | Lot |
| --- | --- | --- | --- | --- | --- |
| 1 | **Space bar** 330 / 527 (mini P / L), 400 / 601 (11"), 447.5 / 598.5 (13") | 215 / 333, 234 / 335, 303 / 403. Apple's is 1.5 to 1.8 times wider | Apple's widths, once return and the « . » key leave the row | M | 2 |
| 2 | **No return key** in this row | Return, 139 / 218, 152 / 219, 199 / 265 | Move it to row 2 (gap 7) | M | 2 |
| 3 | **Dictation key**, third key: 57 / 89, 59 / 80, 89 / 117.5 wide, as tall as a letter | No such key. The microphone is a 72 × 46 pill at the right end of the bar. **Emoji** is the third key, 101 / 160, 112 / 161, 148 / 196 | Emoji keeps this slot, at Apple's width. The microphone stays in the bar (decision A) | S | 2 |
| 4 | **Left `.?123`** 57 / 89, 59 / 80, 89 / 117.5 | 101 / 160, 112 / 161, 148 / 196 | Apple's width | S | 2 |
| 5 | **Right `.?123`** 91.5 / 140, 87.5 / 119.5, 138 / 182, between space and hide | Missing | Add it | S | 2 |
| 6 | **Hide keyboard** 91.5 / 140.5, 88 / 119.5, 137.5 / 182.5 | 63.5 / 102, 71 / 102, 96 / 127.5 | Apple's width | S | 2 |

### Letter rows, every iPad

| # | Apple | Dictus | Proposed fix | Fix size | Lot |
| --- | --- | --- | --- | --- | --- |
| 7 | **Return** ends row 2 (on the 13", it is as tall as rows 2 and 3) | In the bottom row | Row 2 on the mini and 11"; the tall key on the 13" is gap 15 | M | 2 |
| 8 | **Delete** ends row 1 (the number row on the 13") | Ends row 3 | Row 1 | M | 2 |
| 9 | **Two shift keys**, one at each end of the row | Left one only | Add the right one | S | 2 |
| 10 | **Letter** 54.5 / 87.5, 55 / 79, 64 / 84.5 wide | 63.5 / 102, 71 / 102.5, 96 / 127.5 | Follows from gaps 7 to 9 and 13 to 15 | with 2 | 2 |
| 11 | **Two-symbol keys**, `? ,` and `' .`: the lower symbol on a tap, the upper one with shift | Missing: a comma or a full stop needs `.?123` first. The « . » key of address fields (#1148) is the only one | Add both after the `'` key. The « . » key then has no use on an iPad | M | 2 |
| 12 | **Grey second character** over each letter, typed by a downward flick (mini and 11", not 13") | Missing | Already tracked in #1339, not in 2.2 | L | #1339 |

### 11" and 13" only

| # | Apple | Dictus | Proposed fix | Fix size | Lot |
| --- | --- | --- | --- | --- | --- |
| 13 | **Tab** starts the first letter row: 55 / 79 on the 11", 102.5 / 135.5 on the 13" | Missing | Add it. `KeyType.tab` exists in the vendored code, unused | S | 3 |
| 14 | **Caps lock** starts the second letter row: 74.5 / 107, 118.5 / 157.5 | Missing: a double-tap on shift does it | Add it. `KeyType.caps` exists too. Double-tap stays | S | 3 |
| 15 | **13": a tall return key** across rows 2 and 3, and the extra keys `¨ ^`, `* €`, `% ù`, `` £ ` ``, `> <`, `. ;`, `/ :`, `+ =` | Missing | Draw them. The tall key needs one key over two rows, which the grid cannot do today; a plain return on row 3 is the cheap version | L | 4 |
| 16 | **13": a number row** (`# @`, `1 &`, `2 é`, `3 "`, `4 '`, `5 (`, `6 §`, `7 è`, `8 !`, `9 ç`, `0 à`, `° )`, `_ -`), so **five rows** | Four rows | Add it. The declared height grows by one row, 65 P / 84 L (decision B) | L | 4 |

### `.?123` and `#+=` pages

| # | Apple | Dictus | Proposed fix | Fix size | Lot |
| --- | --- | --- | --- | --- | --- |
| 17 | Mini and 11": same rows as the letters page: digits and **delete**, then `@ # & " € ( ! ) - *` and **return**, then `#+=` `% _ + = / ; :` `? ,` `' .` `#+=` | The iPhone's pages: delete on row 3, return in the bottom row, five wide punctuation keys, one `#+=` | Apple's pages, on the iPad only | M | 5 |
| 18 | **Undo** and **redo** keys on the symbol pages (places below) | Missing | Add undo. A keyboard extension has no undo of the host's text, so this needs a design first: leave it out of the first version (decision C) | L | later |
| 19 | The `#+=` page keeps the digits on row 1 | Digits only on `.?123` | Comes with gap 17 | with 17 | 5 |

**The 13" has its own `.?123` page**, five rows and no `#+=` page: digits, then `[ ] { } # % ^ * + = \ |`, then `- / : ; ( ) € & @ £ ¥ ~`, then `… . , ? ! ' " _ $`, with undo and redo in the caps lock and left shift places. On the 11", undo takes the caps lock place. The mini puts undo between the space bar and the right `ABC`, whose keys narrow to 57 pt to make room; the space bar does not move.

### Drawing

| # | Apple | Dictus | Proposed fix | Fix size | Lot |
| --- | --- | --- | --- | --- | --- |
| 20 | **Icons and words of the side keys** sit in the bottom outer corner on the 11" and 13" (delete is 24.5 pt right of centre and 12 below on the 11"). Centred on the mini and on Home-button iPads | Centred everywhere | Corner on the 11" and 13" without a Home button | S | 6 |
| 21 | **Letters**: a « d » is 15.5 P / 19 L tall | 17 / 20.5 | About 10 % smaller: 22 pt upright, 27 turned, from 24 and 29 | S | 6 |
| 22 | **Delete icon** 25.5 × 21 on the mini, 24.5 × 20.5 on the 11", 21 × 17.5 on the 13" | 21.5 × 18.5 everywhere | Larger on the mini and 11" | S | 6 |
| 23 | **Space bar**: blank, with the keyboard's languages in small grey letters at its right end when there are several | The word « espace » in the middle | Blank on the iPad (decision D) | S | 6 |

### Height and bars

| # | Apple | Dictus | Proposed fix | Fix size | Lot |
| --- | --- | --- | --- | --- | --- |
| 24 | One row gap above the first row | **20 pt more than a row gap**: 29 pt empty under Dictus's bar where 9 would do (11" upright), the same excess in the six poses of `proofs/1315`. `gridHeight` adds Apple's whole bottom margin, 24 to 31 pt, though 20 of them are iPadOS's band, outside the grid | `rows × pitch + gridBottomInset`: 20 pt less in the declared height, keys unmoved | S | 1, or PR #1315 |
| 25 | One bar over the keys. Whole keyboard: 340 / 428, 337 / 422, 403 / 498 | iPadOS's bar and Dictus's under it: 413 / 500.5, 411 / 495, 411 / 487; 20 less once gap 24 is fixed | None: iPadOS's 55 pt bar belongs to the host app. The 13" is close to Apple only because it has one row less | none | none |
| 26 | **iPad 9 (and 7, 8, same screen): the mini's keyboard**; 8 to 10 pt under the last row on every Home-button iPad | The 11" keyboard; 20 pt counted for a band that is not there | Limit at 815 pt, and a Home-button case for the bottom margin and the Air 3's side margins | S | 1 |
| 27 | Floating: the iPhone's keyboard, 320 pt wide | Docked height, a second globe, a hide key | Step K5 of the study, unchanged | L | K5 |

## Decisions for Pierre

- **A. The microphone.** Apple's is a key beside the space bar. **Recommended: keep ours in the bar**, where it has its Smart Modes and recording states, and give the slot to emoji. The space bar is then exactly Apple's. Adding a microphone key as well costs the space bar one key and one gap: 261 / 424 on the mini, 331 / 507 on the 11", 351.5 / 471 on the 13".
- **B. Five rows on the 13".** With Dictus's own bar on top, the keyboard becomes 456 pt upright and 551 pt turned (53 % of the screen) once gap 24 is fixed, against Apple's 403 and 498. **Recommended: do lots 1 to 3 first**, then decide with the 13" in hand.
- **C. Undo and redo keys** on the symbol pages. **Recommended: leave them out**; iPadOS's bar already has both, just above.
- **D. The word « espace »** (gap 23). Apple's bar carries no word. **Recommended: remove it on the iPad.**

## Proposed lots

One issue per lot, after this page is read. **None has been created.**

| Lot | What | Gaps | Main files | Size | Depends on | Check on the iPad |
| --- | --- | --- | --- | --- | --- | --- |
| **1** | **The right iPad and the right height**: 815 pt limit, Home-button iPads, the 20 pt too many | 24, 26 | `PadKeyboardGeometry.swift`, `PadGridHeight.swift` (from #1315) | S | #1315 merged, or gap 24 done inside it | **Declared height** (#166): globe cycling, rotation. An iPad with a Home button if Pierre's is one |
| **2** | **Apple's rows on every iPad** (step K4a): return on row 2, delete on row 1, two shifts, two-symbol keys, right `.?123`, Apple's widths, so Apple's space bar. Emoji kept | 1 to 11 | `KeyboardLayouts.swift`, `HideKeyboardKey.swift`, `KeyPlaneGeometry.swift` (widths in points, not in tenths of a row), `KeyView.swift` | L | K3 (#1315), lot 1 | Typing, autocorrect, swipe typing, accents: every key's centre moves |
| **3** | **Tab and caps lock on the 11" and 13"** (first half of K4b) | 13, 14 | the same, plus `DictusKeyboardBridge.swift` | M | lot 2 | Caps lock on and off, tab in Notes and in a form |
| **4** | **The 13" keyboard**: number row, extra keys, tall return (second half of K4b) | 15, 16 | the same, plus `KeyboardHeightProvider.swift` | L | lot 3, decision B | Declared height: globe cycling (#166), rotation |
| **5** | **`.?123` and `#+=` pages at Apple's layout** | 17, 19 | `KeyboardLayouts.swift` | M | lot 2 | Digits, symbols, back to letters |
| **6** | **Drawing**: letter size, icons in the corners, delete icon, blank space bar | 20 to 23 | `KeyView.swift`, `Theme.swift` | S | lot 2 | Look only |

**Order:** 1, 2, 3, 5, 6, then 4. Lot 2 alone answers « our space bar is too small ». Step K5 (floating), #1320 (recording panel) and #1339 (flicks) keep their own issues.

**Watch in lots 2 to 4:** the spatial autocorrect, swipe typing and adaptive targets read each letter's place. They must read the new rows, and the typing bench (#954) should run before and after.

## Hex

Hex (anomalyco/hex, `dev` at `0866310`, MIT) made the choice of lot 2: the mini's rows on every iPad first (`ios/HEXShared/FullKeyboard/KeyboardPadRows.swift:3-60`), its own key in the dictation slot, tab, caps lock and the 13" number row « a later step ». This is from the study's reading of Hex, not re-read here. No code is copied.

## Limits

- **Simulator only.** Nothing ran on a physical iPad, and Pierre's model is not known here. *Settings → General → About* gives it; the table of older iPads then says which keyboard it has.
- **French AZERTY only.** QWERTY and QWERTZ iPad rows must be captured before lot 2 ships them.
- **Not captured:** dark mode, Apple's keyboard in address and e-mail fields, the split keyboard.
- **The mini 5 and Air 3 ran on iPadOS 26.5**, the last version their simulators take; the others on 27.2.
- **On most 13" captures the caps lock key reads « αβγ ».** A Greek keyboard was installed as the second language, and iPadOS then turns that key into a language switch. Its size does not change, and #1167's 13" captures show the caps lock icon. In the same captures an emoji key holds the globe's place.

## Proofs

On the proof-only branch `proofs/<number of the pull request that adds this page>`, folder of the same name, linked from its description. One folder per iPad (`mini`, `air11`, `pro13`, `ipad9`, `mini5`, `air3`, `pro11`, `pro129`): `portrait-` or `landscape-`, then `letters`, `shift`, `123` or `symbols`, with every key's width in `measure.txt`. `ipad9-band` holds the test of the band under the keys, and `tools` the scripts.
