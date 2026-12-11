# #950: a second finger while the space bar is a trackpad (PR #1223)

Simulator evidence for PR #1223 (« Trackpad : un seul doigt », Experiments, off by default).
iPhone 17, iOS 27.2 (24B8117), Xcode 27.2, slimmed with simslim, French device, Dictus keyboard
without Full Access. Host: the #950 study's native `UITextView` (`ProbeHost`, 140 characters,
caret put at the end before each gesture). Touches: the study's XCTest runner
(`docs/agents/evidence/1169/harness/` on `proofs/1169`), which plays two fingers at once with
XCTest's event records. A pass here is not a device validation.

## The gesture (« sel-hold », the study's §1.6)

Thumb holds the space bar 0.7 s (the trackpad starts), slides 40 pt left, pauses; a second finger
lands on « r » (160 pt above) at 1.3 s and stays; the thumb slides 60 pt more left, pauses, lifts
at 2.6 s; the second finger lifts at 2.7 s. `harness/second.json` (three gestures: « sel-tap »,
« sel-hold », « sel-tap-up »), `harness/hold-only.json` (« sel-hold » only, for the videos).

## Results (caret after each gesture, UTF-16 offset in the 140-character text)

| Build | Switch | sel-tap | sel-hold | sel-tap-up | Run |
| --- | --- | --- | --- | --- | --- |
| `develop` 99ba10a1 (+ a temporary NSLog trace) | absent | 127 | **24** (127 → 58 → 24) | 76 | `runs/develop-switch-absent/` |
| PR #1223 | off | 127 | **24** (127 → 24) | 76 | `runs/branch-switch-off/` |
| PR #1223 | on | 127 | **127** | 76 | `runs/branch-switch-on/` |
| PR #1223, video | on | | **127** | | `runs/branch-switch-on-video/`, `video/switch-on.mp4` |
| PR #1223, video | off | | **49** (127 → 58 → 24 → 49) | | `runs/branch-switch-off-video/`, `video/switch-off.mp4` |
| PR #1223 + #1204 (da648d66) | on | 127 | **127** | 76 | `runs/merged-1204-switch-on/` |

The `log` field of each `after` line is the host's caret changes (`time:offset`).

## Why it jumps (`runs/develop-switch-absent/touch-trace.log`, the second gesture)

`TP950` lines logged by a temporary trace in `GiellaKeyboardView` and
`LongPressCursorMovementController`, not committed. Touch objects are shown as
`ObjectIdentifier.hashValue % 10000`: `-5445` is the trackpad's own touch, `-1697` the other.

```
view.began  n=1 ["-1697:(138.0, 30.0)"]      second finger lands (then ends and begins again at once)
view.moved  n=1 ["-5445:(118.0, 191.0)"]     the thumb's last slide
view.ended  n=1 ["-1697:(118.0, 191.0)"]     the OTHER object ends, at the thumb's point: ignored
view.moved  n=1 ["-5445:(121.0, 167.0)"]     the thumb's object now slides to the second finger
move ... offset=-69, -34, -25, -25, -25, -25
view.ended  n=1 ["-5445:(138.0, 30.0)"]      lift offset=25
```

Develop follows the touch object, so the cursor followed the second finger. With the switch on,
`TrackpadFinger` takes a lift at the thumb's very point as the thumb's, and the trackpad ends there.

## Captures

- `frames/switch-on.png`, `frames/switch-off.png`: the videos at 9.4 s (trackpad on, keys blank)
  then 10.0 to 13.0 s. On, the caret stays at « c|hamp ». Off, it ends on line 2, « p|lus ».
- `frames/switch-on-trackpad-mid-gesture.png`: switch on, trackpad under way.
- `screens/app.settings.keyboard.experiments.png`: Réglages → Clavier → Expériences, switch on
  (before #1204).
- Since #1204 (merged into the PR at da648d66): `screens/app.settings.experiments.png`, the page
  at its new place, Réglages → Expériences (Debug and TestFlight builds only), switch on; and
  `screens/app.settings-experiments-row.png`, the « Expériences » row in Réglages.
- The videos compress time: XCTest delivers a path's moves in bursts.

## Harness

`harness/run.sh` plays one script; `harness/ProbeUITests.m` is the study's runner plus a
`tapel` op (tap by identifier or label), used to reach the Experiments page.
