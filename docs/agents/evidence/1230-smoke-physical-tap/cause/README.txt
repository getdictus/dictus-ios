Smoke test step 5 ("Get started did not reach the language step") - investigation 2026-12-12
Tested: develop 650029f4 (origin/develop head), Debug build, fresh iPhone 17 / iOS 26.5 simulator, no simslim.
Toolchain: Xcode 27.2 (27B52), CoreSimulator 1174.21, axe 1.8.0.

Verdict: SCRIPT / TOOLING, not the app.
- Physical-style taps (touch down/up): Commencer reached the language step 10/10.
- axe default tap (= --tap-style simulator for a button, FBSimulator tapAt): lost 10/10 on Commencer,
  and lost too in iOS's own Settings app (row "Général", 5/5), where a physical tap works at once.
- The app is alive while taps are lost: the intro carousel keeps turning, the log keeps writing.
- Default taps got through at first (7/7 right after the first lost one), then degraded to 100 % lost.
- Neither the app's button (OnboardingShell.swift, last change 2026-10-13) nor step 5 of the
  script (last change 3a13747d, 2026-10-15) changed: no commit made them diverge.
- docs/agents/simulator-smoke-test.md records the last measured pass on Xcode 27.0 (27A266a); this Mac now
  runs Xcode 27.2. Hypothesis, NOT measured: the Xcode/CoreSimulator update broke FBSimulator tapAt.

Files: 01-intro.png, 02-after-commencer.png (first tap lost), 03.. (second tap reached),
05-after-cycles.png, 06/07 Settings control, 10-12 final demo (default lost, physical reaches),
trials-1.txt, cycle-30.txt, tap-style.txt, demo-default-lost-physical-reaches.mp4 (last 30 s),
onboarding-manual-full-small.mp4 (whole session).
