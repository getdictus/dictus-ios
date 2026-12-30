# Proofs for issue #1414, head 4ca6d5a5

iPhone 17 simulator, iOS 27.2, Debug, slimmed with `--except widgets,store`. The logs keep only the
failures, the `MEASURE` lines and the totals; local paths are removed. `MEASURE` lines come from
temporary prints that are not in the PR.

| File | Manager under test | Result |
|---|---|---|
| `1-red-before.log` | the behaviour of `develop` | red: 0.006 s between the alert and the update, layout kept 0.99 s |
| `2-red-without-current-on-held.log` | the fix, `current: true` removed from `held` | red on the test of `held` only |
| `3-red-without-current-on-layoutReset.log` | the fix, `current: true` removed from `layoutReset` | red on the test of `layoutReset` only |
| `4-green-fix.log` | the PR | the 11 new tests are green: 4.00 s, 9.05 s, layout kept 6.03 s |
| `5-capture-before.log`, `6-capture-fix.log` | before, then the PR | the two recordings below |
| `7-red-dropped-alert-keeps-hold.log` | the fix, a dropped alert not releasing its hold | red: the new batch's ring is never sent |
| `8-red-dropped-alert-keeps-layout.log` | same | red: the alert's layout stays on the replacement activity |
| `9-green-dropped-alert-restored.log` | the PR | both green |
| `10-red-without-owner-check.log` | the fix without the owner check | red: the update goes out right behind the second alert, a window stays open |
| `11-green-owner-check-restored.log` | the PR | green |
| `12-red-dropped-alert-cuts-the-one-before.log` | the fix, a dropped alert not keeping the window of the one already sent | red: 0.007 s instead of 4 s |
| `13-green-window-restored.log` | the PR | green |
| `14-red-without-ring-check.log` | the fix without the check on the ring | red: the ring that ran out comes back |
| `15-green-ring-check-restored.log` | the PR | green |

All of it was run on 4ca6d5a5. Logs 7 to 15 name the lines taken out, after `#`.

## The island

The voice note queue is held for 5 s, an alert is sent at once, a ring update is asked for right behind
it, the app is in the background. Driven by a temporary hosted test, not by a real voice note. Stills
from `simctl io recordVideo`; times are those of the recording.

| Still | Time | What it shows |
|---|---|---|
| `before-1-collapsed.png` | 12.5 s | the pill, empty ring |
| `before-2-alert-time-still-collapsed.png` | 13.5 s | the note is announced, the island never expanded |
| `after-1-collapsed.png` | 9.5 s | the pill, empty ring |
| `after-2-expanded.png` | 11.0 s | expanded, alert layout (expansion starts at 10.1 s) |
| `after-3-still-expanded-at-4s.png` | 14.12 s | still expanded with the alert layout, 4.0 s after the start |
| `after-4-collapsed.png` | 17.5 s | collapsed again (at 16.5 s) |

Between 14.1 s and 16.5 s the island is still expanded, with the standby layout of the held update.
