# #1404: a slanted trackpad drag down reaches the line below

Evidence for getdictus/dictus-ios#1445. Every path here is relative to this folder.

Before is develop `4c8325f7c`, after is `ce8c7eea2`. Simulators: iPad mini (A20 Pro), portrait, docked
keyboard, and iPhone 17, both iOS 27.2, slimmed with simslim. Debug builds.

Host (`harness/Host.swift`): a `UITextView`, 20 pt system font, five lines, « Line 1 has some words in it »
to « Line 5 … ». It logs `selectedRange`. The caret starts on line 3, column 13 (offset 69).
Gesture (`harness/run.sh`): `axe drag`, 0.8 s hold on the space bar, then the move in 0.5 s and 30 steps.

- `runs/apple`, `runs/apple2`: Apple's French keyboard (`apple-start.png`, `apple2-kbd.png`).
- `runs/ipad-*`, `runs/iphone-*`: Dictus, develop then fix, « Trackpad : vitesse d'Apple » off then on.
  `carets.txt` has each pass and every offset the caret went through; `trace.log` the keyboard's own
  trace, whose `pace=` proves which setting the pass used.
- In `ipad-fix-off` and `iphone-fix-off`, slant pass 1 does not count: the trackpad never started (no
  move in the trace). Three valid passes are in the two `-slant-redo` folders. `runs/first` shows it is
  not the fix: on the iPhone, the first drag after an install did not start the trackpad on develop either
  (3 of 3 on each build).
- `runs/trace-off`, `runs/trace-on`: develop plus a temporary line (`state1404`) with the point, the edge
  it must pass, `vertical` and `waiting`. Off: the point passes the edge (71.99 for 71.00) and `waiting`
  stays 0. On: the point ends at 65.72 and never gets there.
- `latency`: per touch event, the handler's time and the time from the touch's timestamp to the cursor
  moved (`harness/lat.py`, the same probe on both builds), with `uptime` beside each run.
- `harness/Case1405.swift`: the replay of #1405's two cases.
- Tests: `swift test` on 360121b8b, 5,499 tests, 0 failures, 9 skipped; `KeyGridWidthTests` on the iPad mini
  simulator, 28 tests, 0 failures, 1 skipped; the trackpad suites after the last commit, 48 tests, 0 failures.

## Long one-line field, landscape, floating keyboard (`runs-one-line/`)

Before is develop `b7c26256f`, after is `33e25f24f`; `TrackpadCursor.swift` and its callers are the same in `4c8325f7c` and `b7c26256f`.

- `*-field-*`: `UITextField`, 482 characters (`harness/one.sh`, `tp.sh`). `end` starts at 460, `last` at 478, two passes each.
- `*-safari-*`: address bar, invented address (`harness/url.txt`, `safopen.sh`, `saf.py`). The caret is placed with arrow keys and read
  by typing one letter, comparing the text, deleting it.
- `ipad-landscape-*`, `ipad-floating-*`: the five-line field, one pass.
- `moves=30` is the number of moves the trackpad traced in the pass; `pace=` in `trace.log` proves the setting. For Apple, the blank
  keys in `captures-one-line/` show the trackpad active on a straight drag down.
- `ipad-field-fix-off-extra` is an extra switch-off series: it was meant to be the switch-on one, but its trace shows `pace=hex`.
  `switch.sh` was corrected and both series were run again.

The branch head was then `b222ccd67` (merge of develop `c81737ec7`); every measurement here is older than that merge.
On that head: `swift test` 5,549 tests, 0 failures, 9 skipped; app build succeeded; SwiftLint 0.63.2 `--strict`, 0 violations.
The trackpad will be measured again once, on the final head after #1444, because #1435 changed `KeyboardView.swift`.

## After the first review (`review-1/`)

Head `4d968b9a8`. `swift test --filter TrackpadSlantTests`, new tests on the code before the correction (`1-red-before-the-fix.log`, 8 failures);
the trackpad suites on the corrected code (`2-green-after.log`, 51 tests, 0 failures); the slant tests on the corrected code without its
10 pt condition (`3-red-without-the-10-pt.log`, 2 failures). `4-whole-suite.txt`, `5-build.txt`: the whole suite and the app build. No simulator measurement yet.

## After the second review (`review-2/`)

Head `9c82a5e63`. `1-red-on-4d968b9a8.log`: the new tests and the sweep on the code before this correction (978 of 4,536 drags off develop's
line). `2-red-with-the-review-s-rule.log`: the sweep with the review's suggested rule (454). `3-what-the-new-rule-loses.log`: the new rule
(0), and real slants with ways back, wandering or trembling (`LOSS` lines; the same lines in `1-…` are the older code's). These three runs
came just before the last tidying of the code (a small type replaced by a point, for SwiftLint, same rule); `4-whole-suite.log` (5,555 tests,
0 failures, 9 skipped, the sweep included, 0 drags) and `5-build.txt` are on the head itself. No simulator measurement.

## After the third review (`review-3/`)

Head `7fc5c5c68`. `1-red-on-9c82a5e63.log`: the new test and the sweep with mixed slopes on the code before this correction (376 of 5,400 drags off
develop's line). `2-whole-suite.log`: the whole suite on the head (5,556 tests, 0 failures, 9 skipped; the sweep: 0 drags off, 2 s).
`3-build.txt`: the app build. `4-slow-slants-and-rests.txt`: where a 60 by 30 pt slant ends (line reached / develop's line) by speed and by the
step the finger is reported in, then with a rest in the middle; code before the correction, then after it. The sweep in that run had a rounding
mistake (10.000000000000002 pt down in place of 10), corrected to 9.9 pt before the runs above. No simulator measurement.

## After the fourth review (`review-4/`)

Head `83660c92d`. `1-red-on-7fc5c5c68.log`: the new test on the code before this correction (2 failures, at Apple's pace). `2-whole-suite.log`: the
whole suite on the head (5,557 tests, 0 failures, 9 skipped; the sweep: 0 of 5,400 drags off develop's line). `3-slant-after-a-rest.txt`: the
review's second example, where the caret ends (line:column); kept as it is, see the description's limits. No app build and no simulator measurement on this head.
