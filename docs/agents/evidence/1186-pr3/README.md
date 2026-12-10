# Evidence for #1186 PR 3: the keyboard follows the accent colour

Branch `feature/1186-keyboard-accent-refresh` at `12aaf979`, on develop `99ba10a1`. Never merged: this
branch only carries the evidence.

One simulator created for this run and deleted after it: iPhone 17, iOS 26.5, Xcode 27.2, slimmed
(`simslim --keep com.apple.remindd`), French, status bar at 09:41. The Dictus keyboard was first in
the keyboard list. Full Access was granted in the simulated device's own TCC database (the study's
method). The row has to name the containing app, `com.pivi.dictus`: a row for
`com.pivi.dictus.keyboard` alone leaves `fullAccess=false` on iOS 26.5, because tccd asks about the
host app (`AUTHREQ_SUBJECT … subject=com.pivi.dictus`). `axe` 1.8.0 ran from a downloaded release in
the session's scratch directory. Nothing was installed. Captures are resized to 874 px high. Pixel
figures are read on the full-size captures (`sample_pixels.py` from the study, 5×5 median).

Debug builds, the « Couleurs d'accent Pro » switch on, Pro forced (`dictus.debugProEntitlementForced`).
Colour changes from outside: `defaults write` of `dictus.accent.palette` in the App Group, then
`notifyutil -p com.pivi.dictus.accentChanged`, as the study did.

## Live change while the keyboard is shown (`captures/01`–`03`, `06`–`08`)

The keyboard sits on the onboarding tutorial page, which focuses its text view. Mic at (340, 560) pt:

| Post | Mic | Log |
|---|---|---|
| (start) | `#3D7EFF` | |
| violet | `#6932CC` | `reason=darwin changed=true palette=violet` |
| orchid | `#9500A6` | `reason=darwin changed=true palette=orchid` |
| graphite, light / dark | `#4A5A6F` / `#7C8DA4` | `reason=darwin changed=true palette=graphite` |
| violet, dark | `#9871FF` | `reason=darwin changed=true palette=violet` |

Each value is the palette's (`palette.csv`). **One log line per post.** The process that took the
graphite post (pid 17620) had built five controllers (`viewDidLoad` five times), and the post still
produced one line. In the memory runs below, each branch run sent 10 posts and logged exactly
10 `reason=darwin` lines (`log-excerpt.txt`).

## Change while the keyboard is hidden (`captures/04`, `05`)

Réglages in front, teal written **with no post at all**, Dictus back: same keyboard process
(pid 17620), a new controller, and `reason=appearance changed=true palette=teal`. Mic `#006078`.

## Paste pill (`captures/10`–`14`)

The Paste pill (`UIPasteControl`) next to the mic, in Safari's address bar:

| Step | Paste | Mic |
|---|---|---|
| shown in violet, light | `#6932CC` | `#6932CC` |
| teal posted, 1 s later | `#006078` | `#006078` |
| switch to dark | `#1596B7` | `#1596B7` |
| graphite posted, dark | `#7C8DA4` | `#7C8DA4` |
| back to light | `#4A5A6F` | `#4A5A6F` |

Two dead ends on the way, both fixed before these captures:

- **Writing `configuration.baseBackgroundColor` in `updateUIView` crashed the keyboard** (SIGABRT,
  `-[_UIImmutablePasteControlConfiguration setBaseBackgroundColor:]`). The configuration is
  immutable once the control exists.
- **A control swapped by hand inside a container view stayed blank** until the next trait change, and
  kept the light value in dark mode: the control resolves a light/dark colour once.
  The fix gives the representable an identity (`.id`) keyed on the value drawn in the current
  appearance. A change builds a new control through `makeUIView`, which draws it straight away.
  The shipped blue is the same value in both appearances, so with the switches off the key never
  changes.

## Swipe trail in light mode (`captures/20`, `21`)

A swipe from T to U in the tutorial's text view (no swipe in Safari's address bar, a URL field). The
trail over a white key reads `#94BCC6`, which is teal `#006078` at 42 % over white exactly. The
shipped blue would give `#AEC9FF`.

## Switch off: same pixels as develop (`pixel-diff.txt`, `off-samples.txt`, `captures/30`–`35`)

Switch off, **teal still stored**, Paste on screen. Keyboard area (rows 1530–2621 of 2622), fuzz 0,
branch against develop `99ba10a1`, two captures of each:

| | Light | Dark |
|---|---:|---:|
| branch 1 vs develop 1 | 0 px | 0 px |
| branch 2 vs develop 2 | 0 px | 24 px |
| branch 1 vs develop 2 | 0 px | 42 px |
| branch 1 vs branch 2 (noise) | 0 px | 22 px |
| develop 1 vs develop 2 (noise) | 0 px | 42 px |

The dark differences sit at the toolbar's glass edge. They show up just as much between two captures
of the same build, so they come from the capture, not from the branch. Mic and Paste read
`#3D7EFF`, and the swipe trail reads `#AEC9FF` on both builds.

**Release** (`captures/50`): switch on, teal stored. A simulator Release build has no receipt, so it
reads as the App Store. The mic reads `#3D7EFF`, and a post logs
`reason=darwin changed=false palette=blue`.

## The real flow (`captures/40`, `41`)

In DictusApp, Réglages › Apparence › « Violet ». The keyboard process was alive but hidden. When it
was shown again in Safari, it logged `reason=darwin changed=true palette=violet`: the app's post
reached the process when it resumed. Its mic reads `#6932CC`.

## Memory (`memory.tsv`)

`phys_footprint` of `DictusKeyboard` (`footprint -p <pid> --noCategories -f bytes`, pid found through
this simulator's UDID only), MiB, Debug builds, alternated base/branch, each run on a fresh process
(reinstall). The steps are the study's: shown once and 30 s idle; ten colour changes 3 s apart while
shown and 30 s idle; ten more appearances and 30 s idle. The base build has no observer and ignores
the posts.

| Run | Shown | Peak | After 10 changes | Peak | After 10 appearances | Peak |
|---|---:|---:|---:|---:|---:|---:|
| base 1 | 32.4 | 33.5 | 32.4 | 33.5 | 31.6 | 33.5 |
| branch 1 | 32.2 | 33.3 | 32.3 | 33.3 | 31.7 | 33.5 |
| base 2 | 32.2 | 33.4 | 32.2 | 33.4 | 31.5 | 33.4 |
| branch 2 | 32.3 | 33.5 | 32.3 | 33.5 | 31.8 | 33.5 |
| base 3 | 32.0 | 33.2 | 32.0 | 33.2 | 31.7 | 33.6 |
| branch 3 | 32.3 | 33.5 | 32.4 | 33.5 | 31.8 | 33.6 |

At rest the two builds are within 0.4 MiB of each other. Ten live repaints move the branch by
0.1 MiB at most. Peaks are the same. This is simulator memory: the absolute level on an iPhone is the
`needs-physical-test` part.

## Files

| File | What |
|---|---|
| `swift-test.txt` | `cd DictusCore && swift test`: 4811 tests, 4 skipped, 0 failures (8 new in `AccentRefreshTests`) |
| `builds.txt` | Debug and Release simulator builds of the branch, Debug of develop: `BUILD SUCCEEDED` |
| `log-excerpt.txt` | the `AccentRefresh` lines and the controllers around them |
| `memory.tsv`, `pixel-diff.txt`, `off-samples.txt` | the raw figures above |
| `captures/` | numbered as referenced above |
