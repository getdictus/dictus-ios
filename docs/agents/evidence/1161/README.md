# Evidence for #1161: the iPhone Duo key plane behind a Debug switch (#1157)

Not for merge. Captured 2026-12-07 on the M1 (Xcode 27.2), headless, Debug builds:

- **develop**: `349f9749` (develop `d526f3bf` plus #1159's DeviceKit 5.10.0 pin, nothing else);
- **branch**: `d55faddf`, the PR's head, both bundles stamped with it (`DictusBuildInfo.plist`).

The host is the #785 study's KbProbe (one `UITextView` focused at launch, "Bonjour tout le mon"),
the keyboard list written into the device's `.GlobalPreferences.plist` with Dictus first, and
Dictus without Full Access. Key frames come from the study's `keyscan` (CoreGraphics over each
3x screenshot, ±0.3 pt). The tools are on `proofs/1154` (`docs/agents/evidence/785/tools/`);
`tools/` here holds `shot.sh` (fresh keyboard, then a screenshot) and `pixdiff.swift`
(differing pixels between two screenshots in a band).

The switch was set by writing `dictus.keyboard.duoKeyPlane` in the App Group through the
device's `defaults` (the `-DictusDebugDuoKeyPlane YES` launch argument worked on the iPhone 17;
on a fresh Duo install, sitting in onboarding, the app's deferred launch work had not run after
30 s, for every `-DictusDebug…` argument alike).

## iPhone 17, iOS 27.2 (24B8117), `swipe-1157-iphone17`

`iphone17/develop__*.png`, `off__*.png`, `on__*.png`, portrait and landscape, with their
`.keyscan.txt`. `diff.txt`: the keyboard area (toolbar and keys) has **0 differing pixels**
between develop and the branch, switch off and switch on, portrait and landscape, and the key
frames are identical.

## #954 bench (in-process replay), same simulator

`bench/develop__report.md`, `bench/branch__report.md`, `bench/diff.txt`: the reports differ only
in the commit line and the per-keystroke time table (machine noise). The 1607 taps (key, offsets,
resolved letter), the commits, the texts and the register are identical. The replay lays out its
own grid from `KeyPlaneGeometry.apple`, which this PR does not change: it shows the typing engine
untouched, not the keyboard view; the screenshots above show the view.

## iPhone Duo, iOS 27.2 Duo runtime (24B91016s), `swipe-1157-duo`

Postures from the study's hinge helper (`angle 0` / `180`, `rotate portrait` / `landscape-left`).
`duo/develop__<pose>.png`, `off__<pose>.png`, `on__<pose>.png` for `cover`, `cover-turned`,
`open-upright`, `open-turned`, and the `.keyscan.txt` of off and on.

`develop-vs-off.txt`: **0 differing pixels** in the keyboard area, every posture.

Keys in screen points (height / row pitch, letter width, first to last keycap):

| Posture | Switch off (= develop) | Switch on | Apple (#785 study) |
| --- | --- | --- | --- |
| Cover, 466×678 | 42 / 54, 38.7, x 13.7–452.3 | **45 / 56.1, 39.7, x 7.0–459.0** | 45 / 56, 40, x 6.7–459.7 |
| Open, upright, 951×669 | 32 / 40, 60.3, x 147–804 | even grid: 35.3 / 42.5, 74, x 78–873 | 39 / 51.7, 69, x 85–866 |
| Open, turned, 669×951 | 42 / 54, 58.7, x 13.7–655.3 | even grid: 43 / 54, 59.3, x 10–659 | 46 / 59.7, 55.2, x 18–651 |
| Folded, turned, 678×466 | ~32 / 40, 33, x 147–531 | unchanged (by design) | 33.3 / 42.3, 45.5, x 80–598 |

- Cover: Apple's rows, in today's 216 pt grid. They sit 4 pt lower than Apple's (430–643 against
  426–639): Apple's last row ends 7 pt above where Dictus's grid ends, and the four rows already
  take 213 of its 216 pt. The height is #1158.
- Open: Apple's rows need 198 pt (upright) and 228 pt (turned); the grids are 170 and 216 pt
  today, so `KeyPlaneGeometry.layout` answers nil and the keyboard draws its even grid, as on any
  grid too short for Apple's rows. With #1158's heights the rows land on Apple's (pinned by
  `KeyPlaneDuoTests.testOpenRowsNeedTheDuoHeights`).

Apple's keyboard in the same postures, same runtime and host (#785 study):

- https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/1154/docs/agents/evidence/785/apple__folded.png
- https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/1154/docs/agents/evidence/785/apple__folded-turned.png
- https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/1154/docs/agents/evidence/785/apple__open-upright.png
- https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/1154/docs/agents/evidence/785/apple__open-turned.png
- key frames: https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/1154/docs/agents/evidence/785/keyscan.txt
