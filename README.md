# Proof: test/2.1-build60 (TestFlight 60), Adaptive touch status line

`experiments-fr-seeded.png`: Settings › Keyboard › Experiments (French), iOS 27.2 simulator
(iPhone 17 Pro), Debug build of test/2.1-build60 at 8ff5a9d5.

- **Seeded state.** The keyboard was not typed on. The App Group file `AdaptiveTouch/adaptive-touch.bin` was
  written by a scratch tool using DictusCore's own `AdaptiveTouchModel`: 140 labelled taps, 2 sessions, one promotion,
  profile in use. Its `adaptiveTouchStatus` line is `labelled=140 sessions=2 profile=yes active=yes promotions=1`.
  The status line on screen reads that file the way the app does.
- **Navigation.** axe was not installed on this machine, and `brew install` refused because the Command Line Tools are outdated.
  For this capture only, the page was opened directly with an uncommitted
  launch-argument switch (`-DictusProofExperiments`) at the app root. That switch was reverted
  and is not in the branch or in build 60.
- The gate on this branch is 100 labelled taps over 1 session (`AdaptiveTouchModel.activeTaps`,
  `activeSessions`). develop keeps 400 over 3.
