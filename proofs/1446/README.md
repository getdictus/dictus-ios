# #1293: iPad simulator, before and after

iPad Air 11" (M4) simulator, iPadOS 27.2, 2026-12-29. Dictus and Reminders side by side in windows, the Dictus keyboard docked with Full Access. Invented words only.

- **before**: develop `c81737ec`. **after**: `7948dbd4`. Same device, same script (`scenario.sh`), empty store at the start of each run.
- `before.log`, `after.log`: the four stored keys, read inside the simulator after each step, and the keyboard's appearances.
- Screenshots: `<before|after>-cas<2|3|4>-<1-avant|2-apres>.png` (`1-avant`: before the gesture, `2-apres`: after it).

| Case | before | after |
|---|---|---|
| 2. Delete « zorblax » with the keyboard up, then type | **comes back** | stays gone |
| 3. Learn « grokzub », delete « kuberno », then type | grokzub kept, **kuberno comes back** | grokzub kept, kuberno stays gone |
| 4. Reset, then type | nothing old comes back | same |

**Case 4 does not show the defect.** Resetting takes taps, a tap in Dictus closes the keyboard, and the keyboard reads the store again when it reopens. The defect of case 4 is shown by the DictusCore tests only. Case 3 shows no lost word before either.

- `point2-*`: scrolling Dictus keeps the keyboard up; tapping it closes the keyboard. A full swipe on a row deletes it with the keyboard still up: that is the gesture of cases 2 and 3.
- `update.log`, `maj-*`: words learned by *before*, then *after* installed over it: the four keys are identical after the install and after the first launch.
- `mac/`: the DictusCore tests failing on develop, and the run with two real processes on a Mac.
