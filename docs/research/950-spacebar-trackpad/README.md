# The space-bar trackpad: the gaps with Apple's, and what a keyboard can reach (#950)

What Apple's space-bar trackpad does that Dictus's still doesn't, measured side by side on the
simulator; which of those gaps a keyboard extension can close; and the follow-ups worth doing,
ranked. This is a study only: no product code changes. Measured 2026-12-08 on `develop` at
`d526f3bf`, which includes #1028 (Hex's model, merged as `aba21d0b`).

Related: #5 (vertical sentence jumps), #14 (the 2025 trackpad tuning), #609 (delete swipe,
closed by #1047), #1028 (Hex's model). Hex: github.com/anomalyco/hex, branch `dev` at `0866310`,
MIT.

## In ten lines

1. **Slow movement is at Apple's level.** On the 22/11 six-gesture script, Dictus lands on the same character as Apple's on both slow moves up between lines, and within one character on the slow move along a line. This held in both a native `UITextView` and a Safari `<textarea>`.
2. **Fast movement goes too short.** 80 pt to the right: Dictus moves 11 / 13 / 18 / 19 characters at 150 / 400 / 1,000 / 2,000 pt/s, Apple's 12 / 20 / 27 / 34. At speed, Dictus covers about 55 % of Apple's distance.
3. **A slanted drag goes up too far.** Up-left 60 × 30 pt: Apple moves up one line and Dictus two (UITextView) or three (Safari).
4. **Dictus stalls past the text the host shares.** In Safari it never reaches the end of the last line or the start of a one-line field, and in a `UITextView` a long drag down from the top stops after one line. Apple goes all the way.
5. **One-line fields:** a 40 pt drag down makes Dictus jump to the end of the text, while Apple's ignores it. Dictus lays the line out as wrapped rows that the field doesn't have.
6. **Bug found:** with a second finger held on a letter, lifting the trackpad finger makes Dictus's caret jump up several lines. Reproduced twice in Safari and once in a `UITextView`, but only with synthesized two-finger events, so it needs a device check.
7. **Hex fixed two edge defects after the port** that Dictus doesn't have yet: #2482 (an unchanged context read as new text, so a lift moved the cursor 26,642 characters on the Duo) and #3192's handling of a `nil` context.
8. **Selection is not reachable** through `UITextDocumentProxy`, which has no way to set a selection in the host. Apple's keyboard starts one with a second finger, and it spans lines (measured).
9. **A selection held by the keyboard is feasible** if it stays within the text the host shares: delete/replace through `deleteBackward` + `insertText`, checked against the mirror as #1047 already does. It is a feature to decide on, not a trackpad fix. Verdict below.
10. **Ranked follow-ups** at the end (seven, as ready-to-paste issue bodies). The first is a small, safe port (#2482); the last is the selection experiment. None of them runs on the typing path.

## Method

- **Simulator.** One simulator of my own, `swipe-950-iphone17`: iPhone 17, iOS 27.2 (24B8117), Xcode 27.2 (27B52), slimmed with simslim. Created for this study and deleted at the end. Device language French. Keyboards: Apple's French AZERTY, and Dictus enabled through `AppleKeyboards` (`docs/agents/simulator.md` §8), without Full Access (the trackpad reads only `documentContextBeforeInput` / `AfterInput`, which do not need it).
- **Build.** Debug `DictusApp` of `develop` `d526f3bf`; both bundles' `DictusBuildInfo.plist` print `d526f3bf`.
- **Touches.** `axe`, used on 22/11, is no longer on this machine, and this study installs nothing. The gestures are played by a scratch XCUITest runner (Xcode's own tooling, outside the repo), with the public `XCUICoordinate pressForDuration:thenDragToCoordinate:withVelocity:thenHoldForDuration:`: hold still, then slide at a constant speed. The same call drives both keyboards, so the comparison holds even where the tool's own timing differs from a finger's.
  - Second-finger gestures need two touches at once, which the public API cannot do. They use XCTest's event records (`XCSynthesizedEventRecord`, `XCPointerEventPath`). Those honour a hold, but deliver a path's moves in a burst: a raw 100 pt left drag jumped the caret to the line start in one step. So they are used only where the question is qualitative ("does a selection start?").
- **The 22/11 script, reused.** `docs/study-captures/trackpad/demo.sh` on the branch `study/trackpad` (not on a `proofs/` branch). Its six gestures, holds (0.7 s), distances and durations are unchanged, and so is its test text (`page-de-test.html`, four lines, one of which wraps). Only the driver changed: XCTest instead of `axe drag`.
- **Hosts.**
  - **Safari**: the 22/11 page, plus a one-line `<input>` and a readout of `selectionStart`/`selectionEnd`, logged on every `selectionchange`. The page is served on `127.0.0.1` (the macOS firewall is off, so there was no prompt).
  - **A native `UITextView`** (body font, 370 pt wide, the same five rows as Safari) and a **`UITextField`**, in a scratch host app, with a readout of `selectedTextRange` polled at 60 Hz.
  - **Notes could not be used.** It is not registered on this iOS 27.2 simulator runtime: `simctl listapps` has no `com.apple.mobilenotes`, even after an erase and a stock (unslimmed) first boot, and `simctl launch` fails. **Messages** launches, but its text field hung the app's main thread for 30 s on the slimmed device. The native `UITextView` stands in for both: it is the view Notes and Messages are built on. Notes, Messages and Mail stay on the device list below.
- **Where the caret lands** is read from each host's readout after every gesture (exact UTF-16 offsets), with a screenshot. Videos of the six-gesture script were recorded with `simctl io recordVideo`; frames were cut from them for what the keys show.

What the simulator cannot show: haptics, the feel of a real thumb, a firm press (no 3D Touch hardware), and Notes itself.

## 1. Measurements

All offsets are UTF-16 offsets into the 140-character text; `|` marks the caret. The text,
laid out the same in both hosts:

```
row 1  Première ligne du texte.                          0-24
row 2  Deuxième ligne, un peu plus longue que la        25-66
row 3  première.                                        67-76
row 4  Troisième ligne.                                 77-93
row 5  Quatrième ligne, la dernière du champ de test.   94-140
```

### 1.1 The 22/11 script (from the end of the text, each gesture held 0.7 s first)

| Gesture | Apple, UITextView | Dictus, UITextView | Apple, Safari | Dictus, Safari | 22/11 (iOS 26.5, Safari, `axe`): Apple / Dictus after #1028 |
| --- | --- | --- | --- | --- | --- |
| 100 pt left, slow (1.2 s) | 126 «du \|champ» | 127 «du c\|hamp» | 126 | 127 | «du c\|hamp» / same |
| 45 pt up | 76 «première.\|» | 76 | 76 | 76 | «première.\|» / same |
| 25 pt up | 33 «Deuxième\|» | 33 | 33 | 33 | «Deuxième\|» / same |
| 120 pt right in 0.15 s | 67 «que la \|première» | 61 «q\|ue» | 67 | 61 | «plu\|s» / «long\|ue» |
| 70 pt down | 136 «de t\|est.» | 130 «cham\|p» | 136 | 130 | «dernièr\|e» / «du\| champ» |
| slant up-left, 60 × 30 pt | 93 «Troisième ligne.\|» (row 4) | 76 (row 3) | 93 | 62 (row 2) | «Troisième ligne.\|» / same |

Apple's keyboard gives identical results in both hosts, so the native view is a fair stand-in
for Safari's field. The fast flick lands somewhere else than on 22/11, for Apple's keyboard
too: XCTest's drag doesn't have `axe`'s speed profile. That is why every comparison here is
between two keyboards driven by the same tool on the same day.

### 1.2 Speed: 80 pt right from the start of row 2 (offset 25), after a 0.7 s hold

| Finger speed | Apple, UITextView | Dictus, UITextView | Apple, Safari | Dictus, Safari | Dictus's `gain(speed:)` alone would give |
| --- | --- | --- | --- | --- | --- |
| 150 pt/s | +12 | +11 | +12 | +11 | ×1.11, ~12 |
| 400 pt/s | +20 | +13 | +22 | +13 | ×1.38, ~15 |
| 1,000 pt/s | +27 | +18 | +27 | +18 | ×2.0, ~21 |
| 2,000 pt/s | +34 | +19 | +38 | +19 | ×2.6, ~28 |

Dictus falls short of Apple's from 400 pt/s, and short of its own formula too. The gain is
Hex's (`TrackpadCursor.gain`, `DictusCore/Sources/DictusCore/TrackpadCursor.swift:59`), so the
loss is in what reaches it: the speed the keyboard measures (`speed(along:)` over a 30 ms window
of coalesced touches). This was not instrumented here; follow-up 5 does that first.

### 1.3 Up and down, and the text's edges (UITextView unless marked)

| Gesture | Apple | Dictus |
| --- | --- | --- |
| 60 pt up from the end, slow (150 pt/s) | 67 (row 3) | 67 |
| 60 pt up from the end, fast (1,000 pt/s) | 24 (row 1) | 50 (row 2) |
| 200 pt up from the end | 24, end of row 1: stops at the first line, keeps x | 24 |
| then 300 pt left | 0: stops at the line start | 0 |
| then 200 pt down | 94, start of row 5: stops at the last line | **25: one line, then stops** |
| Safari, 200 pt up from the end | 24 | **58: stops in row 2** |
| Safari, then 300 pt left | 0 | 26 |
| Safari, then 200 pt down | 140 | **95** |
| Safari, then 300 pt right | 140 | **124: stops mid-line** |

The model does well on text the host has shared. It stalls where it has to "step past the known
text" and wait for the host to show more (`State.move` / `catchUp`,
`TrackpadCursor.swift:403`). Hex documents the same in Safari ("a context that never matches
where the cursor went, so there the trackpad keeps to the text the field shared when the hold
began", `ios/docs/keyboard.md`, *Spaces*). In the `UITextView`, the stall going down from the
top matches the defect Hex fixed in #2482 (below): the host ignores a step, and the unchanged
context is then read as an answer.

### 1.4 One-line field (caret at 47, mid-text, 71 characters)

| Gesture | Apple, UITextField | Dictus, UITextField | Apple, Safari `<input>` | Dictus, Safari `<input>` |
| --- | --- | --- | --- | --- |
| 100 pt left, slow | 34 | 34 | 43 | 34 |
| 40 pt up | 34 (no move) | 34 | 43 | 34 |
| 40 pt down | 34 (no move) | **71: jumps to the end** | 43 | **71** |
| 400 pt left | 1 | **38: stops** | 0 | **38** |
| 150 pt right, flick | 46 | 71 | 71 | 71 |
| 600 pt right | 64 | 71 | 71 | 71 |

### 1.5 Starting: hold, then 60 pt left; and taps that slide (Safari)

| Touch | Apple | Dictus |
| --- | --- | --- |
| hold 0.20 s, then slide 0.5 s | nothing: no space, no move | **types a space**, no move |
| hold 0.25 / 0.30 / 0.35 / 0.40 / 0.50 s, then slide | trackpad (moves 8 to 10) | trackpad (moves 8 to 10) |
| tap sliding 12 pt in 0.10 s, 24 pt in 0.12 s, 40 pt in 0.15 s | a space each | a space each |

XCTest's press adds its own latency, so 0.25 s here is not 0.25 s of finger. Both keyboards
switch between 0.20 and 0.25 s of XCTest hold, which agrees with Hex's 330 to 365 ms for
Apple's and Dictus's 0.35 s (`TrackpadCursor.holdDelay`, `:38`). The one difference is the
0.20 s hold that then slides: Apple types nothing, Dictus a space (it is a tap for
`startsTrackpad`, `:48`). It is a rare touch; no change is proposed.

### 1.6 A second finger (XCTest event records: moves arrive in a burst)

| Script | Apple, UITextView | Apple, Safari | Dictus, either |
| --- | --- | --- | --- |
| trackpad on, 40 pt left; a second finger taps a letter; first finger 60 pt more left | **selection** 94-121 «Quatrième ligne, la dernièr» | selection 95-124 | caret 127, no selection; second finger types nothing (as designed in #1028) |
| the same with the second finger **held** until after the first lifts | selection 2-121, across four lines | selection 20-95 | **caret jumps up on lift**: 127 → 93 → 33 → 58 (Safari, twice), 24 (UITextView) |
| second finger taps, first finger goes up-left 30 × 40 pt | selection 24-140, across lines | selection 6-44 | caret 71 / 75, no selection |

Apple's second finger starts a selection anchored at the caret, and the first finger then moves
its other end, across lines too. The jump in Dictus is a bug whatever the tool: a held second
finger must change nothing. The bursty delivery could make it appear more easily, though, so it
needs a device check first (follow-up 2). Its values point at the trackpad reading the second
finger's position, which is 160 pt above the space bar: all three runs end in rows 1-2. This was
not traced to a line.

### 1.7 What the keys show

Frames from the video, 0.4 to 2.2 s into the slow left drag: both keyboards blank their keycaps
for as long as the trackpad is on; the globe and microphone stay; the letters come back on
lift. Dictus also keeps its own top bar (here « Accès complet requis » and the mic button).
At full resolution, the caret each host draws mid-drag looks alike: one blue caret at a
character boundary. Apple's floating-cursor look (the host's `UITextInput`
`beginFloatingCursor`) cannot be told apart from a plain caret on these frames.

## 2. The gaps, behaviour by behaviour

"Reachable" is judged against what an extension has: `UITextDocumentProxy`, meaning
`documentContextBeforeInput` / `AfterInput` (a window the host chooses), `selectedText`,
`adjustTextPosition(byCharacterOffset:)` (relative UTF-16 offsets; it also collapses a
selection), `insertText`, `deleteBackward`, and `setMarkedText` / `unmarkText`. It has no caret
geometry, no line layout, and no way to set a selection.

| Behaviour | Apple (measured here unless cited) | Dictus today (`develop` d526f3bf, after #1028) | Hex (`dev` 0866310) | Reachable in an extension | Proposed change |
| --- | --- | --- | --- | --- | --- |
| **Activation: long press** | hold of 330 to 365 ms (Hex's log, iOS 27.2); the hold travel doesn't count | hold of 0.35 s on the space bar, other keys 0.5 s (`KeyboardView.swift:620`) | 0.35 s (`FullKeyboardEngine+Trackpad.swift`) | yes | none |
| Hold too short, then slides | types nothing (§1.5) | types a space | types a space | yes | none (rare); note only |
| **Dead zone** after the hold | none: the first point moves | none since #1028 (was 8 pt) | none | yes | none |
| Tap that slides before the hold | a space (12 / 24 / 40 pt) | a space (§1.5, `holdSlop` 10 pt) | a space (#2233) | yes | none |
| **Haptic at activation** | none according to the iOS 27.2 log Hex read (#2219); not observable on the simulator | none since #1028 (removed; to be judged on device, #1028's test list) | a "latch pop" (`.rigid`, intensity 0.55) when Haptics and Full Access are on, since #3192; word, line and edge ticks behind a Labs switch, off by default (`TrackpadHaptics.swift`) | yes (`UIImpactFeedbackGenerator`; keyboard haptics need Full Access) | decide on device (follow-up 6) |
| **Firm press (3D Touch)** to start anywhere | iPhone 6s to XS only; none of them runs iOS 26 or later | none | none | approximate: `UITouch.force` on an XS under iOS 17/18 only | none |
| **What the keys show** | blank keycaps; globe and mic stay | blank keycaps (`showBlankKeys`, `LongPressController.swift:128`); top bar stays | blank keycaps | yes | none |
| Floating cursor in the host | the host draws it (`UITextInput` floating cursor) | the host's plain caret | the same | **no**: the floating-cursor calls are on the host's `UITextInput`, which the proxy doesn't expose | none |
| **Horizontal, slow** | 100 pt → 14 characters | within 1 character (§1.1) | the same model | yes, approximate (guessed font and width) | none |
| **Speed and acceleration curve** | 80 pt → 12 / 20 / 27 / 34 characters at 150 / 400 / 1,000 / 2,000 pt/s; no inertia | 11 / 13 / 18 / 19 (§1.2); no inertia | the gain formula Dictus ported (`gain(speed:)`) | yes (touch timestamps, coalesced touches) | measure the speed the extension sees, then calibrate (follow-up 5) |
| Flick | 120 pt in 0.15 s → +34 characters | +28 | — | yes | covered by follow-up 5 |
| **Vertical between lines, slow** | one row per ~20 pt; keeps x | identical on 45 / 25 / 60 pt (§1.1, §1.3) | the same model | approximate: rows are guessed (keyboard width − 40 pt, body font) | none |
| Vertical, fast or slanted | fast 60 pt up → row 1; slant → one row | fast → row 2; slant → two or three rows | — | approximate | follow-up 5 (vertical gain from the dominant axis) |
| **Text start, text end** (first / last line, line start) | stops there and keeps x; reaches them from anywhere | reaches them within what the host shared; stalls past it (§1.3) | #2482 fixed the runaway; Safari stays within the first shared text | approximate: the host decides what it shares, but a 1-character `adjustTextPosition` step is always allowed and the host ignores it at a real edge | port #2482 and #3192's nil handling (follow-up 1), then step blindly past an unanswered edge (follow-up 3) |
| Along past the shared text (Safari ~60 characters) | reaches the line end | stops mid-line (124 of 140) | the same stall (documented) | approximate | follow-up 3 |
| **One-line field, vertical** | ignored | down jumps to the text's end (§1.4) | the same model | approximate: no API says "single line"; `returnKeyType` and the absence of a line break hint at it | follow-up 4 |
| One-line field, along | reaches both ends | stops at 38 going left | — | approximate | follow-up 3 |
| **Selection: second-finger tap** | starts a selection at the caret; the first finger moves its other end, across lines (§1.6) | ignored: types nothing, the trackpad goes on (#1028) | **two-thumb selection held by the keyboard** (#2265, Labs, off by default): each thumb moves one end; the strip shows it; Delete / Cut / Copy / Dictate / Cancel | **no** host selection. A selection held by the keyboard is approximate (§3) | follow-up 7, behind a switch, if wanted |
| Selection: firm press | 3D Touch iPhones only | none | none | no | none |
| Second finger **held**, trackpad finger lifts | selection | **caret jumps up several lines** (§1.6) | ignored | yes (ignore it) | follow-up 2 (bug) |
| Emoji and composed characters | one step | one step (UTF-16 offsets, #1028) | one step | yes | none |
| `nil` context (a secure field, a host that hides it) | — | `nil` read as "" = the text's start (`trackpadTextContext`, `DictusKeyboardBridge.swift:427`) | `nil` ≠ empty, and `hasText` for a hidden non-empty context (#3192) | yes | follow-up 1 |
| Undo dictation after a move | — | the offer is dropped on any move (`didMoveCursor`, `DictusKeyboardBridge.swift:412`, #266) | Undo still works after a move when the dictation is found again in the context (#2240) | yes | out of scope here (a #266 topic) |

#5 is the first row the issue asked for (vertical movement). #1028 now moves line by line, as
Apple's does, which is not what #5 specifies (KeyboardKit's sentence jumps). #5's acceptance
criteria ("Device validation compares Dictus with VivaDicta's vertical sentence-jump behavior,
not with Apple's") no longer describe the target. Recommendation: close #5 as superseded by
#1028, or rewrite it as an optional "jump by sentence" gesture. Not done here.

## 3. Selection

### What an extension can and cannot do

- **Cannot set a selection in the host.** `UITextDocumentProxy` (iOS 27.2 SDK) can read `selectedText` but has no setter. `adjustTextPosition` moves an insertion point and collapses any selection. `setMarkedText(_:selectedRange:)` marks text the keyboard *inserts* (an IME's composition): marking text already in the document means deleting it and typing it back, which #609 ruled out (formatting and attributes lost, races with the host).
- **Can read** a window of text around the caret: the cursor's sentence or line in a `UITextView` (Hex's measurement), about 60 characters in Safari (22/11).
- **Can edit at the caret**: `deleteBackward` (one grapheme), `insertText`, and moves by offset.

So Apple's selection (a highlighted range with handles, which the host then copies, cuts or
replaces) has no API path. The only way is a **selection held by the keyboard**, as Hex's
experiment does (#2265).

### A selection held by the keyboard

How it would work in Dictus:

1. While the trackpad is on, a second finger starts a selection at the caret (Hex: one `TrackpadCursor.State` per end; Dictus already has the state, `TrackpadCursor.Gesture`).
2. The range lives in the keyboard as offsets into its own copy of the text. Nothing moves in the host: from the second finger on, the host's caret stays where the trackpad left it.
3. The keyboard shows the range: Dictus's suggestion bar shows the text around it, with the selected part highlighted. The host shows nothing.
4. On lift, the bar offers actions:
   - **Delete**: move to the range's end, then `deleteBackward` once per character.
   - **Cut**: copy to `UIPasteboard` (Full Access), then the same.
   - **Copy**: nothing changes in the host.
   - **Replace by dictation**: delete, then `insertText`. Hex's way: the range is checked as unchanged just before the words go in, and nothing is deleted up front.
   - **Cancel**.

**Risks, and how to bound them:**

- **The mirror (#530, `MirrorSync`).** Each `deleteBackward` is a keyboard edit whose effect on `documentContextBeforeInput` is known (one grapheme), which is what `MirrorSync.check` verifies. The case that broke #530 was deleting a *host* selection. Here there is none, unless the user had one before the trackpad: then `deleteBackward` would take it first. **Refuse every action while `selectedText` is non-empty.**
- **Truncated context.** An action is only safe on a range wholly inside the text the host shares *now*. Hex refuses otherwise ("an action runs only while the host still shares the whole range"). Dictus has the tool for it: the edit session of #1047 (`DeleteWordSwipe`, over `TextDocumentEditing`). It checks each edit against the mirror and freezes at the first mismatch (`isFrozen`, `DeleteWordSwipe.swift:53`) instead of carrying on blind. Delete and Cut would run through that, never through raw proxy calls.
- **Undo.**
  - *Dictation undo (#266)*: any cursor move drops the offer (`didMoveCursor`); a selection action moves the cursor, so it drops it the same way. Nothing to add.
  - *The host's own undo* (shake, three-finger swipe): N `deleteBackward` calls in one run-loop turn usually form one undo step in `UITextView`, but that is the host's choice, and WKWebView may differ. A replacement is two steps (deletion, insertion). To measure on device before shipping.
- **Graphemes.** `deleteBackward` removes one grapheme in practice; Hex notes that some Devanagari and Thai clusters lose only one code point per call. Count `Character`s and stop at the first mirror mismatch.
- **Scope creep.** It puts UI in the suggestion bar and a selection state next to `KeyboardState`. That is a product surface, not a trackpad fix.

**Verdict.** It is feasible, but as its own feature. A selection held by the keyboard, limited
to the text the host shares (about one sentence in a text view, about 60 characters in Safari),
with Delete, Cut, Copy, Replace-by-dictation and Cancel, and no highlight in the host. It is
safe if every edit goes through #1047's checked session and actions are refused when the range
is not fully shared or the host has its own selection. It is **not** Apple's selection: no
handles, nothing visible in the host, and no long ranges. Recommended only behind an
« Expériences » switch, after the movement fixes (follow-ups 1 to 5), and only if Pierre wants
it: §1.6 shows Apple's version selects across whole paragraphs, which this cannot match.

## 4. Follow-ups, ranked

Ranked by gain for risk. Sizes: S (< 1 day), M (1 to 3 days), L (more). No issue has been
created; each body below is ready to paste.

**Keyboard latency.** None of these runs while typing. Every change below runs only once the
space bar has been held 0.35 s and the trackpad is on: `TrackpadCursor` is reached only from
`LongPressCursorMovementController`, which exists only during a trackpad gesture. The one
exception is follow-up 4's single-line guess, read once when the trackpad starts. Key-down,
key-up and the suggestion path are untouched, and each PR must show the #954 bench
(`tools/keyboard-bench/run.sh`) unchanged, as #1028 did.

| # | Change | Gain | Risk | Size |
| --- | --- | --- | --- | --- |
| 1 | Port Hex #2482 and #3192's `nil`-context handling | removes a cursor runaway at the text's real edges and a wrong "start of text" in hidden contexts | low, DictusCore only, unit-tested | S |
| 2 | A held second finger never moves the cursor | fixes the jump of §1.6 | low | S |
| 3 | Step blindly past an edge the host leaves unanswered | line end, text start and one-line ends become reachable in Safari and long text views | medium | M |
| 4 | No vertical moves in a one-line field | no more jump to the end on a slip down | low to medium (a wrong guess loses vertical moves in a multi-line field) | S |
| 5 | Calibrate speed and vertical gain against Apple's | fast drags and slants go as far as Apple's | low to medium (it changes the feel; a device check is needed) | S to M |
| 6 | Decide the activation haptic on device | feedback when the trackpad starts | low | XS |
| 7 | A selection held by the keyboard (experiment) | Delete / Cut / Copy / Replace on a picked range | medium to high (edits the host) | L |

### Follow-up 1: port Hex #2482 and #3192's `nil` context

```markdown
## Why

Dictus's `TrackpadCursor` is Hex's as of 50e3464 (#2219, #2233). Hex fixed two defects since:

- #2482 (f1c1274): past the first or last line the field shares, the trackpad steps just past it and waits for the host. At the text's real start or end the host ignores the step and its context stays unchanged; `catchUp` read that as the text past the known text, added it again, and stepped again on every move. On Hex's iPhone Duo simulator a gesture grew the copy from 3 rows to 245, and the lift moved the cursor 26,642 characters.
- #3192 (905e3f6): a `nil` context is not an empty one. Dictus's bridge turns `nil` into `""` (`DictusKeyboardBridge.trackpadTextContext`), and `TrackpadCursor.State` then takes the caret to be at the text's start. Hex keeps `nil` apart and uses `hasText` for a hidden non-empty context.

The #950 study (docs/research/950-spacebar-trackpad) measured a related stall in a UITextView: 200 pt down from the top moved one line, where Apple's reaches the last line.

## What

- `TrackpadCursor.State`: remember the context as last read and as read when stepping past the known text (`lastContext`, `contextAtCrossing`); in `catchUp`, the same context while crossing is no answer (return false, let `expire` take it as the edge). Hex's test: `testTheTrackpadTakesAnUnchangedContextAsTheTextsStart`.
- `before`/`after` as `String?` through `State.init` and `catchUp`; `knowsStart` / `endsLine` only from a non-nil empty context; `hasText` for a hidden one.
- The bridge passes the proxy's optionals through.
- Keep Dictus's `catchUp(keepingX:)` (#1028).
- Credit: the Hex MIT header in `TrackpadCursor.swift` already covers it; update the commit reference.

## Acceptance

- [ ] Hex's #2482 test ported, and it fails without the fix.
- [ ] A test with a `nil` before-context: the trackpad doesn't take the caret to be at the start.
- [ ] Simulator, UITextView, the #950 fixture: 200 pt up then 200 pt down reaches the last line (Apple's: offset 94).
- [ ] `swift test` green, #954 bench unchanged.

## Latency

Trackpad-only code (DictusCore `TrackpadCursor`); nothing on the typing path.

refs #950
```

### Follow-up 2: a held second finger never moves the cursor

```markdown
## Why

The #950 study (§1.6) holds a second finger on a letter while the space-bar trackpad is on, then lifts the trackpad finger: Dictus's caret jumps up several lines (Safari: 127 → 93 → 33 → 58, twice; UITextView: to 24). Apple's makes a selection there; Dictus is meant to ignore the second finger (#1028). The positions point at the second finger's location (160 pt above the space bar) being read as the trackpad finger's. Seen with XCTest's synthesized two-finger events, which deliver moves in bursts: reproduce on device first.

## What

1. Reproduce on iPhone: Notes, hold the space bar, slide a little, put a finger on « r » and keep it there, lift the thumb. Does the cursor jump?
2. If so, find where the trackpad reads a touch that isn't its own: `LongPressCursorMovementController.ownTouch(in:)` falls back to `touches.first` when it lost its finger; `KeyboardView.touchesEnded` passes `touches.first`; the long-press recognizer's `location(in:)` is the centroid of all its touches.
3. Fix so that only the finger that started the trackpad moves the point, and lifting it ends the trackpad with no move from another finger.

## Acceptance

- [ ] A unit or view-level test: second finger down, trackpad finger lifts, offset 0 from the second finger.
- [ ] On device: the cursor stays where the thumb left it; nothing is typed.

## Latency

Touch ownership while the trackpad is on; nothing on the typing path.

refs #950
```

### Follow-up 3: step blindly past an edge the host leaves unanswered

```markdown
## Why

The trackpad lays out only the text the host shares. Past it, it steps once and waits for the host to show more (`catchUp`). Some hosts never answer in a way the model accepts. Safari shares about 60 characters, and Hex documents that its context never matches. So the cursor stalls where Apple's goes on (#950 study, §1.3 and §1.4):

- Safari `<textarea>`: 300 pt right stops at 124 of 140;
- 200 pt down stops a line early;
- one-line field, 400 pt left: stops at 38 of 71 (Apple's: 0);
- UITextView: down from the top stops after one line.

`adjustTextPosition` by one character is always allowed, and the host ignores it at a real edge, so moving on needs no knowledge of the text.

## What

When `catchUp` has failed for a crossing (or along a row past the known text) for `edgeTimeout`, switch that gesture to blind stepping along the row: each further average character width of travel is one `adjustTextPosition(±1)`, until the finger comes back. Then read the context again and lay it out anew. Vertical travel past an unanswered edge stays put, as today: no blind line jumps.

## Acceptance

- [ ] Tests on a fake host that never answers: the cursor reaches the end of the line and the field's start; coming back re-enters the model with no jump.
- [ ] Simulator, the #950 fixture in Safari: 300 pt right from the start of row 5 reaches 140; one-line field, 400 pt left reaches 0.
- [ ] UITextView unchanged on the six-gesture script.

## Latency

Only while the trackpad is on; one cross-process call per step, as now.

refs #950
```

### Follow-up 4: no vertical moves in a one-line field

```markdown
## Why

In a one-line field Apple's trackpad ignores up and down. Dictus lays the field's single line out in rows the width of the keyboard, so a slip down by 40 pt jumps the caret to the end of the text (#950 study, §1.4: UITextField and Safari `<input>`, 47 → 71).

## What

At trackpad start, guess "single line" when:
- the context has no line break, and
- `returnKeyType` is one a multi-line field doesn't use (`.go`, `.search`, `.send`, `.done`, `.next`, `.join`, `.route`, `.continue`), or the keyboard type is URL, email or web search.

When single line, lay out one row of unlimited width, so up and down do nothing. Otherwise unchanged. The guess is read once, at start.

## Acceptance

- [ ] Tests: a single-line state ignores vertical moves; horizontal is unchanged.
- [ ] Simulator: Safari's address bar and a search field ignore a 40 pt drag down; a UITextView with one long wrapped paragraph still moves line to line.

## Latency

One read of the proxy's traits per trackpad start.

refs #950
```

### Follow-up 5: calibrate speed and vertical gain against Apple's

```markdown
## Why

The #950 study drove both keyboards with the same XCTest drags. For 80 pt right:

| Finger speed | Apple | Dictus | Dictus's formula alone |
| --- | --- | --- | --- |
| 150 pt/s | +12 | +11 | ~12 |
| 400 pt/s | +20 | +13 | ~15 |
| 1,000 pt/s | +27 | +18 | ~21 |
| 2,000 pt/s | +34 | +19 | ~28 |

Dictus falls short of its own formula, so the speed it measures is lower than the finger's.

A slant (60 pt left, 30 pt up) moves Apple's caret one line and Dictus's two or three; a fast 60 pt up reaches row 1 for Apple's and row 2 for Dictus.

## What

1. Log, while the trackpad is on (debug builds only), each move's coalesced sample count and timestamps, the measured speed and the gain.
2. Fix the speed estimate if samples are dropped or bunched (the speed window, coalesced touches in the extension).
3. Compare again with Apple's on the study's script, and on device for feel.
4. Vertical: apply the gain to the dominant axis only, or damp dy on a mostly-horizontal path, so a slant moves one line as Apple's does.

## Acceptance

- [ ] On the study's simulator script, within 15 % of Apple's at every speed.
- [ ] The slant lands on Apple's line.
- [ ] Device: Pierre judges the fast flick and the slow drag against Apple's.

## Latency

Trackpad-only; the log is debug-only and off the main path.

refs #950
```

### Follow-up 6: decide the activation haptic on device

```markdown
## Why

#1028 removed every trackpad haptic, following Hex's reading of the iOS 27.2 log (no feedback after the space bar's own). Hex has since added back a "latch pop" when the hold starts the trackpad (#3192: `.rigid`, intensity 0.55, when Haptics and Full Access are on), so the switch from space to cursor can be felt; word, line and edge ticks are a Labs switch there, off by default. The simulator has no haptics, so this was not measured.

## What

On iPhone, with Apple's keyboard and Dictus side by side: is there a tap when Apple's trackpad starts? If yes, or if Dictus feels worse without one, add one `UIImpactFeedbackGenerator(style: .rigid)` impact at activation, following the Haptique setting. No per-step ticks.

## Acceptance

- [ ] Pierre's call on device, written in the issue.
- [ ] If added: one impact per activation, none while moving, none when Haptique is off.

## Latency

One impact at activation, prepared then, not at key-down.

refs #950
```

### Follow-up 7: a selection held by the keyboard (experiment)

```markdown
## Why

Apple's trackpad starts a selection with a second finger (#950 study, §1.6: it spans lines). A keyboard cannot set a selection in the host (`UITextDocumentProxy` has no setter, and `adjustTextPosition` collapses one). Hex ships a selection held by the keyboard as a Labs experiment (#2265): `TrackpadSelection.swift`, `FullKeyboardEngine+Selection.swift`.

## What

Behind « Expériences > Sélection à deux pouces », off by default:

- While the trackpad is on, a second finger starts a range at the caret; each finger moves one end (one `TrackpadCursor.State` per end). The host's caret doesn't move.
- The suggestion bar shows the text around the range, with the range highlighted.
- Lifting both shows Supprimer · Couper · Copier · Dicter · Annuler.
- Delete and Cut go through #1047's checked edit session (`TextDocumentEditing`, frozen at the first mirror mismatch). Copy and Cut need Full Access.
- Dicter replaces the range when its words arrive, if the range is still shown unchanged; otherwise it inserts at the caret.

Safety rules:
- refuse every action while the host has its own selection (`selectedText` non-empty);
- refuse it when the range is not wholly inside the context the host shares now;
- never type deleted text back.

## Acceptance

- [ ] Pure state machine in DictusCore with tests: picking, clamping to the shared text, refusal cases, grapheme counts.
- [ ] Mirror-mismatch test: freezes, edits nothing more.
- [ ] Device: Notes, Messages, Safari; the host's undo after Delete and after Dicter, written down.

## Latency

Runs only after a second finger lands during a trackpad gesture; actions run on lift. Nothing on the typing path; the switch is read where settings sync.

refs #950 #609 #530 #266
```

## 5. To check on device (not reachable from the simulator)

1. Haptic when Apple's trackpad starts (follow-up 6).
2. The held-second-finger jump (follow-up 2).
3. Notes, Messages and Mail: the six gestures against Apple's, especially up and down in a long note (follow-ups 1 and 3).
4. Fast flicks, judged by feel (follow-up 5).
5. A Notes title line (a larger font): how far off the guessed rows are.

## Evidence

On the branch `proofs/1169`, under `docs/agents/evidence/1169/` (never in this PR):

- Index: https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/1169/docs/agents/evidence/1169/README.md
- Videos of the six-gesture script:
  - Apple, UITextView: https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/1169/docs/agents/evidence/1169/video/apple-host-six.mp4
  - Dictus, UITextView: https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/1169/docs/agents/evidence/1169/video/dictus-host-six.mp4
  - Apple, Safari: https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/1169/docs/agents/evidence/1169/video/apple-safari-six.mp4
  - Dictus, Safari: https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/1169/docs/agents/evidence/1169/video/dictus-safari-six.mp4
- What the keys show, mid-drag:
  - Apple: https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/1169/docs/agents/evidence/1169/frames/apple-g1-frames.png
  - Dictus: https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/1169/docs/agents/evidence/1169/frames/dictus-g1-frames.png
- Per run: the script, the gesture log (`results.jsonl`, one line per step with the caret readout and the host's selection-change log) and a screenshot after each gesture, under `runs/<keyboard>-<host>-<kind>/`. For example, Dictus, UITextView, six gestures:
  - https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/1169/docs/agents/evidence/1169/runs/dictus-host-six/results.jsonl
  - https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/1169/docs/agents/evidence/1169/runs/dictus-host-six/g6-diag-upleft.png
- The harness (the XCUITest runner, the host app, the Safari page, the gesture generator): `harness/`.
