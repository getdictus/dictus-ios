# « Press harder »: Dictus's touch against Apple's, condition by condition (#1089)

A user wrote that with Dictus they have to « appuyer plus fort » than with Apple's keyboard
(App Store build, no swipe typing, no Adaptive touch). An iPhone screen does not measure
pressure, so the question is which taps Dictus loses, delays or misplaces that Apple's keyboard
keeps. This study measures the same touches on Apple's French AZERTY and on Dictus `develop`,
condition by condition, and names what is left once #1097, #1098 and #1136 are in. Study only:
no product code changes here. The fix it proposes is its own PR.

Measured 2026-12-15 on `develop` at `5815fd5e`. `develop` has moved since (`6a6402a3`), but
not in `DictusKeyboard/Vendored/`, where the touch path lives.

## In ten lines

1. **One cause found: two fingers landing in the same frame type one letter.** Two fingers on e and r together, 20 trials: Apple's keyboard typed both letters 20 times, Dictus one letter 20 times. Dictus's typing journal logged both touches; the letter is lost between the touch and the text. Code: `GiellaKeyboardView.handleTouches` presses each landing finger's key in turn, and the second replaces the first's untyped (the rollover of #1098 runs only once per `touchesBegan`).
2. **When a key is typed: the same.** Both keyboards type a letter on lift, never while the finger is held (20/20 each).
3. **Single-finger bursts: no loss on either.** 5 to 9 taps/s, alternating and repeated letters, 280 taps per row: neither keyboard lost, doubled or misplaced a letter (0 of 2,240 each). 12 taps/s is out of reach with each key held 30 ms (`axe` tops out near 9/s with that hold).
4. **Fast typing with suggestions and autocorrect on, long French words, 12.7 taps/s** (each key pressed and released with no hold, which `axe` plays faster than the bursts' held taps): Dictus lost nothing in 1,125 taps; the text was complete 0.39 s (median) after the last tap.
5. **Key borders: no dead zone in either.** 391 taps within ±2 pt of the 23 letter borders: nothing typed 0 times on both. Dictus's border sits at the middle of the gap between the drawn keycaps on all 23, the same on every border.
6. **Rows, top row, screen edges: no tap lost by either.** Dictus switches rows at the middle of the gap between keycaps, as Apple's does where its language model does not step in. Both type the top-row key up to 6 pt above it, and every edge key from 0.5 pt off the screen's edge (100/100 each).
7. **Apple's zones move with the text; Dictus's do not.** On 12 of the 23 side borders one of Apple's two keys took all 17 taps of the ±2 pt band, on 7 the key flipped back and forth along it, and on the last 4 the switch fell from 0.1 pt left to 2.2 pt right of the gap's middle, depending on the letters typed before; between rows, two columns typed the lower row from 1.5 pt above the gap's middle and one the upper row 5 pt below it; and its space bar reached 7.5 pt above the gap's middle, 2 pt into the x c v b n keycaps, at the start of a field, not in mid-word. That is predictive key targeting, which Dictus has as the #949 experiment (off by default). It moves taps between neighbours; it loses none.
8. **Bubble and character on screen: Dictus is not late.** Video, 20 probes per row: from the touch, Dictus's bubble shows 44 ms (idle) and 68 ms (under load) before Apple's, and its character 38 and 13 ms before. The engine's time per keystroke is 0.2 ms (letter) and under 1 ms (space) at the median, 4 ms at p95 (#954 bench).
9. **Swipe typing and Adaptive touch, on then off: no change.** Bursts and borders gave the same counts, to the tap, with swipe typing off and with Adaptive touch on; the two-finger loss is the same with swipe typing off (the App Store user's setting).
10. **Not measurable here:** the haptic's strength (no Taptic Engine in the simulator; Dictus fires `UISelectionFeedbackGenerator.selectionChanged()`, the lightest tick, on every touch-down, while Apple's keyboard haptic is off by default), and two fingers landing a few milliseconds apart, which `axe` cannot play. Both go to the device list.

**Verdict.** One measured cause, fixed behind an Experiments switch in the companion PR:
« Doigts simultanés ». It does not explain the whole report: how often two real thumbs land
in the same frame is a device figure, and the haptic is a device question. Hence « Refs #1089 ».

## Method

- **Simulator.** One simulator of my own, `Dictus 1089`: iPhone 17, iOS 27.2 (24B8117), Xcode 27.2 (27B52), slimmed with simslim. Device language French. Keyboards: Apple's « Français et English » (French AZERTY), and Dictus « multilingue » (French AZERTY) with Full Access. Shut down after the measurements.
- **Build.** Debug `DictusApp` of `develop` `5815fd5e`; both bundles' `DictusBuildInfo.plist` print `5815fd5e`. Dictus settings at their defaults (swipe typing on, Adaptive touch off, spatial autocorrect on, key targets off), the typing journal on (#1001, Debug only) to see each touch the keyboard received.
- **Host.** A new reminder's title in Rappels. The title is read back through the accessibility tree; after a burst it can take 2 to 4 s to fill in on Apple's keyboard, so every read waits until the title has been still for 1.5 s, and a trial with an error is read again 4 s later before it counts.
- **Touches.** `axe` 2.3.0 (`touch --down/--up` inside one `axe batch`, `--tap-style physical`; `tap --touches 2` for two fingers at once). The same steps drive both keyboards. Limits of the tool, which cap what this study can say:
  - each touch step of a batch costs about 40 ms on top of its own wait. A burst tap (1.3) is three steps, down, a 30 ms hold, up, so bursts top out near 9 taps/s and 12/s is out of reach on both keyboards. The load run (1.6) sends down and up only, with no hold and no wait, which reaches 12.7 taps/s (median gap 79 ms, two steps);
  - it plays one finger at a time, or two fingers landing and lifting together 40 pt apart; it cannot land a second finger a few milliseconds after the first, so the staggered rollover of #1098 is not replayed here.
- **Same spot of the same drawn key.** On this screen Dictus draws its key plane 6.7 pt higher than Apple's (keycaps 592–634, 645–688, 699–742 and space 753–796 against 598–641, 652–695, 706–749 and 760–803; across, the keycaps match within 0.3 pt). Every Dictus probe is moved up 6.7 pt, so both keyboards are touched at the same spot of the key they draw. The Dictus journal confirms it: a probe at Apple's accessibility centre lands 4.8 pt below Dictus's keycap centre, as it lands 4.5 pt below Apple's. Apple's accessibility frames are not its keycaps: each frame runs from a keycap's top to the next row's keycap top, so Apple's frame borders sit 4.5 pt below the middle of the gap between two rows.
- **Trials.** 20 per condition at least, as listed in each table. The four sentences of the load run (1.6) were invented for this study: strings of long French words (`anticonstitutionnellement extraordinairement particulierement`...), typed without accents.

## 1. Measurements

### 1.1 When a key is typed

A finger held on r (then t, keys without accents), the title read while it is held (0.35–0.56 s), then after the lift.

| | typed while held | typed after the lift |
|---|---|---|
| Apple | 0/20 | 20/20 |
| Dictus develop | 0/20 | 20/20 |

### 1.2 Two fingers landing and lifting together

`axe tap --touches 2` centred on the e|r border: one finger on e, one on r, in the same event.

| | both letters | one letter | nothing |
|---|---|---|---|
| Apple | 20/20 (`er` 13, `re` 7) | 0 | 0 |
| Dictus develop | 0 | 20/20 (`e` 14, `r` 6) | 0 |

Dictus's journal holds a `TJ TAP` line for each of the 40 touches: both fingers reached the
keyboard and hit their key.

### 1.3 Single-finger bursts

14 taps per trial, one finger at a time (down, 30 ms, up, then the gap the rate asks for), 20
trials per row: 280 taps per row. Alternating: `eroiersoeirsoe`; repeated: `e` 14 times. The
measured rate is the median gap between taps in Dictus's journal, or, for Apple's keyboard,
which has no journal, the batch's own duration. With the 30 ms hold, `axe` reaches about 9 taps/s, so the 10 and
12/s rows run at that ceiling.

| pattern | target | Apple: rate | Apple: lost / doubled / extra / wrong | Dictus: rate | Dictus: lost / doubled / extra / wrong |
|---|---|---|---|---|---|
| alternating | 6/s | 4.9/s | 0 / 0 / 0 / 0 | 5.7/s | 0 / 0 / 0 / 0 |
| alternating | 8/s | 7.3/s | 0 / 0 / 0 / 0 | 8.6/s | 0 / 0 / 0 / 0 |
| alternating | 10/s | 7.3/s | 0 / 0 / 0 / 0 | 8.6/s | 0 / 0 / 0 / 0 |
| alternating | 12/s | 7.3/s | 0 / 0 / 0 / 0 | 8.9/s | 0 / 0 / 0 / 0 |
| repeated | 6/s | 4.7/s | 0 / 0 / 0 / 0 | 5.8/s | 0 / 0 / 0 / 0 |
| repeated | 8/s | 7.2/s | 0 / 0 / 0 / 0 | 9.0/s | 0 / 0 / 0 / 0 |
| repeated | 10/s | 7.0/s | 0 / 0 / 0 / 0 | 9.0/s | 0 / 0 / 0 / 0 |
| repeated | 12/s | 6.8/s | 0 / 0 / 0 / 0 | 8.9/s | 0 / 0 / 0 / 0 |

Apple's repeated rows come from a second run, with the wait for the title described under Method.
A first run with a shorter wait counted 22 letters lost out of 1,120 (10 / 4 / 8 / 0), letters
that had not reached the title yet when it was read; the second run counted none.

### 1.4 Key zones

Each probe is one tap, the title read back after it. Offsets are from the middle of the gap
between the two drawn keycaps (rows: between the bottom of one row's keycaps and the top of
the next's), the same spot of the drawn keys on both keyboards (Method).

**Side borders** (rows 1 to 3, all 23 borders between two letters, swept from 2 pt left to 2 pt
right of Apple's frame border in 0.25 pt steps, at the row's middle: 391 taps per keyboard).

| | typed nothing | where the key changes |
|---|---|---|
| Apple | 0/391 | moves with the letters typed before: on 12 borders one key took all 17 taps, on 7 the key flipped back and forth, on 4 the switch fell between 0.1 pt left and 2.2 pt right of the gap's middle |
| Dictus develop | 0/391 | at the gap's middle on all 23 borders (within 0.3 pt of it, the sweep's step being 0.25 pt) |

**Between rows** (rows 1|2 on the columns of e, t, p; rows 2|3 on d, g, j; 1.5 pt above to 6.5 pt
below the gap's middle in 0.5 pt steps; 102 taps per keyboard). U: the upper row's key typed;
L: the lower row's.

| column | Apple | Dictus develop |
|---|---|---|
| e (1\|2) | `UUULULLLLLLLLLLLL` | `UUULLLLLLLLLLLLLL` |
| t (1\|2) | `LLLLLLLLLLLLLLLLL` | `UUULLLLLLLLLLLLLL` |
| p (1\|2) | `LLLLLLLLLLLLLLLLL` | `UUULLLLLLLLLLLLLL` |
| d (2\|3) | `UUULULLLLLLLLLLLL` | `UUULLLLLLLLLLLLLL` |
| g (2\|3) | `LLLLLLLLLLLLLUUUU` | `UUULLLLLLLLLLLLLL` |
| j (2\|3) | `UUUUUUUUUUUUUUUUU` | `UUULLLLLLLLLLLLLL` |

Dictus switches at the gap's middle on every column. Apple's does on e and d, and elsewhere
follows the letters before: on t and p it typed the lower row from 1.5 pt above the middle; on g
it typed the upper row 5 pt below it; on j it never left the upper row. (The g and j columns sit
on the c|v and b|n borders of row 3.) Neither typed nothing.

**Top row, towards the suggestion bar** (levels 0, 2, 4, 6, 8, 10, 12, 16, 20 and 24 pt above
the top edge of the row's keycaps, within 1 pt; 20 taps per level). Apple: over all ten columns.
Dictus: over e r t y u only, because its toolbar has the ☰ button over a/z and the mic over o/p,
and a tap on the mic starts a dictation that leaves the host app.

| above the top row | 0 to 6 pt | 8 to 24 pt |
|---|---|---|
| Apple | the key, 80/80 | the suggestion bar: a suggestion inserted (`the `, `i’m `, `i `) 119 times, a space once |
| Dictus develop | the key, 80/80 | nothing typed (the empty toolbar), 120/120 |

**Bottom row against the space bar** (columns x c v b n, 20 taps per level, the title empty before
each tap; offsets from the gap's middle between row 3 and the space bar).

| offset | −9.5 | −7.5 | −5.5 | −3.5 | −1.5 | +0.5 | +2.5 | +4.5 | +6.5 | +8.5 |
|---|---|---|---|---|---|---|---|---|---|---|
| Apple | key 20 | key 8, space 12 | space 20 | space 20 | space 20 | space 20 | space 20 | space 20 | space 20 | space 20 |
| Dictus develop | key 20 | key 20 | key 20 | key 20 | key 20 | space 20 | space 20 | space 20 | space 20 | space 20 |

On an empty title, Apple's space bar takes every tap from 5.5 pt above the gap's middle, which is
the bottom edge of the x c v b n keycaps, and half the taps at 7.5 pt, 2 pt into those keycaps.
With `bonj` before the caret (10 taps per level), it does not: letters up to 3.5 pt above the
middle, space for 6 taps in 10 at 1.5 pt above it and 8 in 10 at 0.5 pt below, close to where
Dictus's border sits. Apple's space bar grows and shrinks with what was typed before.

**Screen edges** (a, q at 0.5, 1, 2, 3 and 4 pt from the left edge; p, m at the same distances
from the right edge; 20 taps per distance, 100 per keyboard): the key, 100/100 on both.

### 1.5 Swipe typing and Adaptive touch, on then off (Dictus)

The same bursts (1.3) and side borders (1.4) with swipe typing off, then with Adaptive touch on
(swipe typing back on). Adaptive touch starts empty: a fresh profile learns from the taps
themselves, and it acts only through the spatial decoder at the space bar, never on which key a
tap hits.

| Dictus | bursts: lost / doubled / extra / wrong (2,240 taps) | rate range | borders: typed nothing (391 taps) | borders: taps per key |
|---|---|---|---|---|
| develop (swipe on, Adaptive off) | 0 / 0 / 0 / 0 | 5.7–9.0/s | 0 | identical |
| swipe off | 0 / 0 / 0 / 0 | 5.6–8.6/s | 0 | identical |
| Adaptive touch on | 0 / 0 / 0 / 0 | 5.6–8.5/s | 0 | identical |

Two fingers together (1.2) with swipe typing off, the App Store user's setting: one letter
20/20 (`e` 15, `r` 5). The loss does not depend on swipe typing.

### 1.6 Fast typing under load: suggestions, autocorrect, long words

Each trial types one of four invented sentences of long French words, spaces included, with no
pause between steps (both keyboards' suggestions and autocorrect on), 20 trials, 1,125 taps per
keyboard.

| | rate (journal) | lost / doubled / extra (touch) | text complete after the last tap (median, max) |
|---|---|---|---|
| Dictus develop | 12.7 taps/s (median gap 79 ms, p95 87 ms) | 0 / 0 / 0 | 0.39 s, 0.48 s |
| Apple | about 10 taps/s (batch) | not readable | 4.5 s, 7.1 s |

Dictus typed every tap; its 5 « wrong » letters are one autocorrection (`personnalise` →
`personnalité`, 5 trials), not touches. Apple's row cannot be scored by touch: its keyboard is
bilingual French and English on the simulator and its autocorrect rewrote the words into English
(`Anti constitution element`, `Development professional`...); its title also took 4 to 7 s to
settle in the accessibility tree. The touch-to-screen timing is measured by video instead (1.7).

### 1.7 Bubble and character on screen (video)

One `simctl io recordVideo` recording per keyboard (variable frame rate, #507's method), with each
frame's mean brightness in two boxes: above `b`, where its bubble appears, and the title line.
Probe: `b` pressed for 150 ms. Idle: 1 s after clearing the title. Loaded: right after typing
`anticonstitutionnellement ` at full speed, so the probe lands while the space bar's autocorrect
and the suggestions run. 20 probes per row. Times are from the moment `axe` sent the probe (loaded: the batch's end less
the probe step's own time, read from the idle probes); that includes `axe`'s own start (about
0.3 s), the same for both keyboards, so only the differences between rows mean something.

| median (quartiles) | send → bubble | send → character | bubble gone after the character |
|---|---|---|---|
| Apple, idle | 382 ms (377–400) | 604 ms (596–610) | −7 ms |
| Dictus, idle | 338 ms (333–349) | 566 ms (555–575) | +8 ms |
| Apple, loaded | 416 ms (408–424) | 551 ms (547–555) | −7 ms |
| Dictus, loaded | 348 ms (341–351) | 538 ms (534–542) | +35 ms |

Dictus's bubble appears 44 ms (idle) and 68 ms (loaded) before Apple's, and its character 38 and
13 ms before. Nothing on Dictus's side is late; its bubble stays one to two frames longer after the
character under load (cosmetic). Two loaded Apple probes gave no clean edge and are left out.

### 1.8 Engine time per keystroke (#954 bench)

`tools/keyboard-bench/run.sh --spatial --bilingual --langs fr,fr-1016` on the same simulator, at
`6a6402a3` (this branch's base, whose engine differs from `5815fd5e` only by #1261's rare verb
forms): the
work a letter triggers (suggestions) and the work a space triggers (autocorrect, spatial decoder,
bilingual check), on `fr` and on `fr-1016`'s long accented forms. Simulator on a Mac: a phone is
slower, so compare with the gap between taps, not with a device.

| run | key | taps | p50 | p95 | max |
|---|---|---:|---:|---:|---:|
| fr | letter | 669 | 0.20 ms | 1.21 ms | 85.96 ms |
| fr | space | 152 | 0.91 ms | 3.96 ms | 12.86 ms |
| fr-1016 | letter | 2,729 | 0.21 ms | 1.03 ms | 6.08 ms |
| fr-1016 | space | 594 | 0.75 ms | 3.64 ms | 8.39 ms |

The 86 ms maximum is the run's very first tap, which loads the dictionary; the next highest letter
is 6.9 ms. At 12.7 taps/s the gap between taps is 79 ms: the engine never holds the main thread
long enough to delay the next touch, which 1.6 and 1.7 confirm on screen.

## 2. The cause: fingers landing in the same frame

UIKit gathers the touches of one frame into one event: two fingers that land within the same
frame (8 ms at 120 Hz, 16 ms at 60 Hz) reach the keyboard as one `touchesBegan` with both
touches in its set. In `DictusKeyboard/Vendored/Views/KeyboardView.swift` (`develop`):

1. `touchesBegan` (line 1054) types the key pending from before the event (line 1079, the
   rollover), then calls `handleTouches`.
2. `handleTouches` (line 1100) walks the set and, for each finger on a letter, sets
   `activeKey = ActiveKey(...)` (line 1149). The second finger's key replaces the first's, and
   nothing types the first: the rollover of step 1 ran before the loop, once per event.
3. `touchesEnded` (line 1358) types the pending key when its own finger lifts: only the last one
   of the event.

So one letter per event, whatever the number of fingers in it. The journal sees both, because it
is written for each touch inside the loop, before the replacement. Apple's keyboard types every
finger of the event, in no fixed order (`er` 13, `re` 7).

The staggered case, a second finger landing a frame or more after the first while it is still
down, is not affected: its own `touchesBegan` types the first key at line 1079, and since #1098
the first finger's tremor no longer moves the second's key. Only the same-frame case is left, and
the simulator reproduces it every time.

**How often on a phone?** Not measured. Two thumbs typing fast overlap often (the reason for
#1098), but landing within the same 8 ms is rarer, and no device journal here can tell: the ones
in `tools/keyboard-bench/runs/*-device.tsv` have their times evened to 170 ms. The typing journal
of a Debug build gives a proxy, not a count: its `dt` is the gap between two taps' touch timestamps,
rounded to the millisecond, and it carries no event identifier. Two frames at 120 Hz are 8.3 ms
apart, so `dt=8` or `dt=9` can be two fingers a frame apart, which `touchesBegan` already types;
only a `dt` well under a frame, 4 ms or less, points to the same event. Whether UIKit gives two
touches of one event the same timestamp was not checked here (the two-finger run did not keep
`dt`). An exact count needs the journal to record an event identifier, a separate change.

## 3. The fix (companion PR)

`fix/1089-same-frame-taps`, behind a new Experiments switch, off by default: « Doigts
simultanés » (Réglages → Expériences, Debug and TestFlight builds; the App Store build reads it
off whatever is stored, as every Experiments switch since #1203). Debug launch argument
`-DictusDebugSimultaneousTaps YES`, App Group key `dictus.keyboard.simultaneousTaps`.

- **Rule** (DictusCore, tested by `swift test`): `PendingKey.isTyped(byLandingOf:typesEveryFinger:)`.
  With the switch on, a finger other than the pending key's own finger, landing in the same
  event, types the pending key first. The pending key's own finger never does, and with the
  switch off nothing does.
- **Keyboard:** at the top of each iteration of the `handleTouches` loop, before the new finger's
  key is read, the rule decides whether the key pressed by an earlier finger of the same event is
  typed first, exactly as `touchesBegan` types the key pending before a later event (same delegate
  call, same tap point for the spatial decoder). Typing it first matters in a capitalised field:
  the letter turns the shifted page back to lower case, so the second key reads lower case and two
  fingers give « Re », as Apple's « Er », not « RE ». Off, `handleTouches` runs as on `develop`.
- **Measured** on this simulator, on the fix branch, the switch off then on: two fingers together
  on e and r typed one letter 20 times out of 20 off (as `develop`), both letters 20 times out of
  20 on (as Apple's keyboard). With the switch on, nothing else moved: letters typed on lift
  20/20 and never while held, bursts 0 errors in 2,240 taps, the load run 0 lost in 1,125. The
  table and its evidence are in the fix PR.

What the fix does not touch: when a key is typed for one finger at a time (on lift), the key
zones, the haptic, swipe typing and Adaptive touch, all measured equal to Apple's or not lossy
above. What it changes, with the switch on: when two fingers land in the same event, the first
finger's key is typed as the second finger lands, before either lifts, as the rollover of #1098
already does when the second finger lands a frame later. The lift probe (1.1) uses one finger and
does not cover that case; the two-finger probe (1.2) does: both letters 20/20, none doubled.

## 4. What else was looked at

- **The haptic.** `HapticFeedback.keyTapped()` fires `UISelectionFeedbackGenerator.selectionChanged()`
  on every touch-down (the file's header comment still says « light impact »). It is the lightest
  tick iOS has. Apple's keyboard haptic (Réglages → Sons et vibrations → Retour clavier → Vibration)
  is off by default; when a user turns it on, iOS plays its own keyboard pattern, which is not a public API
  a third-party keyboard can call. A weaker feel than the user is used to can read as « the tap did not
  take ». The simulator has no Taptic Engine: this is the first device check below, and the only
  change worth trying after it would be the generator (`UIImpactFeedbackGenerator(style: .light)`),
  decided on a phone.
- **Predictive key zones.** Apple's zones move with the text (1.4). That shifts taps between
  neighbours and loses none; Dictus has the same idea as the « Zones de touche prédictives »
  experiment (#949, off by default). Not a cause of lost taps; nothing proposed here.
- **Apple's taller space bar at the start of a field** (1.4): the same mechanism. A tap 2 to 7 pt
  above the space bar types a letter on Dictus and a space on Apple's at the start of a field. It
  types the wrong character, it does not drop one.
- **The key plane's height.** On iOS 27.2 Dictus draws its rows 6.7 pt above Apple's (its table
  was measured on iOS 26.5, `KeyPlaneGeometry`). Its touch zones follow its own keycaps, so no tap
  is lost, but on iOS 27.2 the keys are not where Apple's are. A separate question for the key
  plane table, not for this issue.
- **The bubble's tail under load** (1.7): 35 ms after the character against Apple's −7 ms. Cosmetic.

## 5. To check on device (not reachable from the simulator)

1. **The haptic, side by side.** Apple's keyboard with Retour clavier → Vibration on, then Dictus:
   does Dictus's tick feel weaker, and is that the « press harder » the user meant?
2. **Two thumbs together**, « Doigts simultanés » off then on: press e and r together a dozen
   times (on: both letters each time, none doubled), then type fast with both thumbs.
3. **How often fingers share a frame**: a Debug build's typing journal while typing fast with two
   thumbs; count the `TJ TAP` pairs with `dt` of 4 ms or less. A proxy (section 2): the journal
   has no event identifier, and taps a frame apart show `dt` 8 or 9 at 120 Hz.
4. **Short and light taps** on the oldest supported iPhone: `axe` taps last 30 ms and land as a
   point; a real fingertip brushing the glass is a device question (the earlier diagnosis found
   10 to 400 ms taps and 2 to 10 pt slides equal to Apple's on the simulator).

## Evidence

On the branch `proofs/<this PR's number>`, under `docs/agents/evidence/<this PR's number>/`
(never in this PR), linked from the PR's description:

- `results/`: every run as JSON, one file per keyboard and condition (`apple-*`, `dictus-develop-*`,
  `dictus-swipe-off-*`, `dictus-adaptive-on-*`), each probe with what it typed; `summary.md`, the
  tables above as the scripts print them.
- `video/`: the two recordings (`va.mp4` Apple, `vd.mp4` Dictus), the probe times and the
  per-probe analysis.
- `bench/`: the #954 bench report and its `taps.tsv`.
- `shots/`: the screenshots the key-plane offset was read from.
- `tools/`: the scripts that drove `axe` and scored the runs (`study.py`, `kb.py`, `vid.py`,
  `framescan.swift`, `colprofile.swift`, `summarize.py`), runnable against any booted simulator
  with both keyboards.

Dictus's typing journal (`dictus_debug.log`) is not published: a Debug journal also holds the text
typed.
