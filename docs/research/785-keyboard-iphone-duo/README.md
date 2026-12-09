# The Dictus keyboard on iPhone Duo (#785, #982)

How the Dictus keyboard behaves on the iPhone Duo simulator, pose by pose and across folds,
against Apple's keyboard in the same text field, and what to change. Study only: no product
code changed. Measured 2026-12-07 on `develop` at `36049b92`.

`develop` moved to `c86b9b1a` while this was written (#1142, the iPad hide-keyboard key, chosen by iPad identifier: no effect on the Duo). It shifts `KeyboardView.swift` by one line: the `UIScreen.main` read cited at `:1442` below is `:1443` there, and `:1443` is `:1444`. Every other line cited is unchanged.

The app side of #785 is the audit in [`docs/agents/screens/iphone-duo/`](../../agents/screens/iphone-duo/README.md).
This study is the keyboard side, and it includes #982.

## Plan in ten lines

1. #1060 fixed the *fresh* keyboard: on every pose, a keyboard that appears reads its scene and gets the orientation right, the number row included.
2. #982 still reproduces on today's `develop`, through a **rotation**: open panel, tall → wide, number row on, and the row comes back in the wide pose (322 pt).
3. Root cause: on the re-presentation that follows a rotation, `viewWillAppear` runs before the view is in a window, finds no scene, and falls back to `UIScreen.main`, which is the cover panel (portrait). That late read overwrites the correct one made by `viewWillTransition`.
4. The same gap leaves a stale grid after a hot fold or unfold: nothing recomputes the height, so the cover's grid shows on the inner panel and the reverse.
5. **PR 1 (#982, 2.1):** remember the last scene orientation instead of falling back to `UIScreen.main`, and re-check after `viewWillTransition` and in `viewDidAppear`. Small, one purpose, touches `KeyboardViewController.swift` (shared with Iris).
6. **PR 2 (2.1):** raise DeviceKit's minimum to 5.10.0. `Package.resolved` is ignored by git, so builds resolve 5.9.0 or 5.10.0 depending on the machine, and the two give different Duo heights.
7. **PR 3 (2.2):** key plane from the keyboard's own screen, with Duo entries. Today `KeyPlaneSizeClass.forScreen(UIScreen.main)` gives every Duo pose the iPhone SE's key plane.
8. **PR 4 (2.2):** Duo grid heights per pose, from Apple's measured rows below. This is the declared-height zone (#166), so it goes alone, last, with a device test.
9. **Optional:** delete `DeviceClass` / `KeyMetrics` (dead code holding the last `UIScreen.main` read outside the log line).
10. Not planned: Apple's split keyboard at partial fold (it splits below 180°). Nothing tells a keyboard extension the hinge angle. **Re-checked in #1181:** iOS 27.1 added hinge APIs (`UIHingeInteraction`, SwiftUI's `onHingeChange`, `.division` reserved regions); the app gets them, the keyboard extension gets none of them. See [Split keyboard at half fold](#split-keyboard-at-half-fold-1181).

## Method

- **Device.** One simulator of my own, `swipe-785-duo`: iPhone Duo (`iPhone19,4`), iOS 27.2 Duo runtime. Created for this study and deleted at the end.
- **Build.** Debug `DictusApp` of `develop` `36049b92` (2.1.1 (45)), simulator SDK 27.2, ad hoc signed. A fresh worktree resolved **DeviceKit 5.10.0**.
- **Host.** A throwaway app, KbProbe. It shows one `UITextView` holding "Bonjour tout le mon" and focuses it at launch, so the caret sits mid-word. It logs, under the `kbprobe` subsystem:
  - every keyboard frame notification;
  - every scene geometry change (`windowScene(_:didUpdateEffectiveGeometry:)`);
  - every size-class change;
  - `UIScreen.main`, `UIScreen.screens`, the scene's screen and the active input mode.

  The same field and the same caret serve Apple's keyboard and Dictus.
- **Choosing the keyboard without a tap.** The keyboard list was written into the device's `.GlobalPreferences.plist` with the device shut down (`AppleKeyboards`, `simulator.md` section 8). Dictus was listed first for the Dictus runs and Apple's French AZERTY first for Apple's. A fresh device shows the first keyboard of the list.
- **Hinge and rotation.** A 56-line helper run inside the simulator with `simctl spawn` (Appendix A). It sends the private IOHID event Device Hub's hinge slider and orientation picker send. #1060 could not reach the inner panel; this helper is what made the study possible. Postures used:
  - `angle 0`: folded;
  - `angle 180`: open;
  - `angle 120`: half-open;
  - `rotate portrait | landscape-left`: turn the device.
- **Logs.**
  - `log config --subsystem com.pivi.dictus --mode level:debug` on the device, because `diagnosticProbe` lines (`computeKbHeight`, `orientationMismatchReload`…) are debug level.
  - Then `log stream`.
  - The keyboard had no Full Access, so `dictus_debug.log` is not written; the unified log is.
- **Key frames.** `keyscan` (Appendix B): CoreGraphics over each 3× screenshot. It finds the keycap rows, then the key edges on each row's middle line. ±0.3 pt.
  - The #954 bench (`tools/keyboard-bench/`) measures typing accuracy and needs `axe` taps. `axe` is not on this Mac and the brief forbids installing it, so the bench did not fit.
  - Its `--grid-top` for the Duo can be read off `keyscan.txt`.
- **Fresh vs hot.**
  - *Fresh:* the probe and the keyboard extension restarted in the pose (`tools/fresh.sh`).
  - *Hot:* the pose changed while the keyboard was up.
- **Evidence.** Screenshots, two videos, per-pose logs, `keyscan.txt` and the tools' sources are on the branch `proofs/<this PR's number>`, in `docs/agents/evidence/785/`, never in this PR. The PR description links them.

## Environment

| Item | Value |
| --- | --- |
| Mac | M1, macOS 27.2.1 (26B131) |
| Xcode | 27.2 (27B52) |
| Runtime | iOS 27.2 (24B91016s), `com.apple.CoreSimulator.SimRuntime.iOS-27-2-iPhone19-4`. Downloaded for this study with `xcodebuild -downloadPlatform iOS -buildVersion 24B91016s` (8.32 GB) and kept on the M1: Iris uses it too |
| Device | `swipe-785-duo`, `A3AA8038-BA7F-4E73-B5D0-60F506CBC397`, type `iPhone-Duo`, model `iPhone19,4`, slimmed with `simslim on … --keep com.apple.remindd` |
| Panels | cover 466×678 pt (display 1, 1398×2034 px); inner 669×951 pt (display 3, 2007×2853 px). Upright, the open device shows a **951×669** scene, with `interfaceOrientation` 4 (`landscapeRight`) |
| Build | Debug `DictusApp` 2.1.1 (45), `develop` `36049b92`, DeviceKit 5.10.0, FluidAudio 0.15.8, WhisperKit 0.18.0 |
| Device settings | French, light mode, status bar at 09:41, Dictus without Full Access, number row off unless noted |

The general iOS 27.2 runtime (24B8117) cannot host the Duo: its `profile.plist` lists `iPhone19,4` under `unsupportedDeviceTypes`. The Duo-capable seed had been deleted in the 2026-12-01 disk cleanup.

## What the simulator showed

### Fresh appearance, per pose

*Host frame* is what the probe's `keyboardFrameEndUserInfoKey` reports: the whole keyboard area iOS gives the field.

Dictus's own view is narrower on the Duo. iOS sets third-party keyboards in an inset platter, 7 pt in on the cover and 75 pt in on the open panel upright, as Hex also found. Key frames are in screen points.

| Pose | Scene | Dictus | Apple |
| --- | --- | --- | --- |
| **Folded** (cover, upright) | 466×678, orient 1 | Host 466×305. View 452×268 = grid 216 + toolbar 52. 4 rows: **42 pt** keys on a **54 pt** pitch, letters 38.7 pt wide, first key at x 13.7. Bottom row: globe · 123 · emoji · espace · return | Host 466×304. 4 rows: **45 pt** keys on a **56 pt** pitch, letters 40 pt wide, first key at x 6.7. Bottom row: 123 · globe · emoji · space · mic · return |
| **Folded, turned** | 678×466, orient 3 | Host 678×245. View 528×222 = grid 170 + 52. ≈32 pt keys on a 40 pt pitch, 33 pt wide, from x 147 to 531 (the SE landscape plane, 72 pt in from the view) | Host 678×230. 33.3 pt keys on a 42.3 pt pitch, 45.5 pt wide, from x 80 to 598 |
| **Open, upright** (inner, 180°) | 951×669, orient 4 | Host 951×245. View 801×222 = grid 170 + 52. **32 pt** keys on a 40 pt pitch, 60.3 pt wide, from x 147 to 804: 657 of the 801 pt used | Host 951×264. **Joined**: 38.7–39 pt keys on a **51.7 pt** pitch, 69 pt wide, from x 85 to 866 |
| **Open, turned** | 669×951, orient 1 | Host 669×343. View 655×268 = grid 216 + 52. **42 pt** keys on a 54 pt pitch, 58.7 pt wide, x 13.7 to 655.3. iOS leaves a ~75 pt empty band under the keys | Host 669×350. **46 pt** keys on a **59.7 pt** pitch, 55.2 pt wide, x 18 to 651 |
| **Half-open** (120°, upright) | 951×669, orient 4 | Identical to open upright: no callback, no change | **Split**: two halves of 47 pt keys 10 pt apart, 85–360 and 591–866, a 231 pt gap, 37–39 pt keys. Same host frame 951×264 |

Apple splits at any angle from 165° down and joins again at 180°. Tested hot: 180 joined, then 150, 135, 165 and 120 all split.

The frame never changes (iOS re-posts keyboard frame notifications with the same 951×264), and no scene geometry callback fires (no `sceneGeometry` line in the probe's log). The split is posture-aware layout inside Apple's own keyboard. Hex reports Apple splitting when unfolded and upright (`KeyboardPosture.unfoldedWide`). On this runtime it does that only off flat.

**Number row on (#331), fresh:**

| Pose | Number row | Grid | Total |
| --- | --- | --- | --- |
| Folded | yes | 270 | 322 |
| Open, turned | yes | 270 | 322 |
| Folded, turned | no | 170 | 222 |
| Open, upright | no | 170 | 222 |
| Half-open | no | 170 | 222 |

This is #331's rule applied to the right orientation: the fresh keyboard no longer shows the audit's symptom.

### Hot transitions (the keyboard stays up)

The field never lost focus in any transition: the keyboard stayed up through every fold and rotation. The #785 audit saw the keyboard dismissed by a fold in Safari; with this host it was not.

| Transition | Dictus | Apple |
| --- | --- | --- |
| **Unfold** (cover → open upright), row off | **Stale.** No `computeKbHeight` runs. The grid keeps the cover's 216 pt and the declared 268 pt, while the key plane (recomputed on layout) switches to the SE landscape plane. Result: 32 pt keys at the bottom of a 268 pt keyboard, with a gap under the toolbar. Host 951×289 | Lands on its fresh frame, 951×264 |
| **Unfold**, row on | Correct: `numberRowMismatchReload trigger=rotation` rebuilds as landscape (`viewWillTransition` fires on an unfold), grid 170 | Same as fresh |
| **Rotate** open wide → tall | Correct by luck. The re-presentation's `viewWillAppear` cannot read the scene (`orientSource=screen sceneOrient=0`) and uses `UIScreen.main` (cover, portrait); tall *is* portrait | Lands on 669×350 |
| **Rotate** open tall → wide, row off | **Wrong.** Same fallback: `UIScreen.main` says portrait, so the grid keeps the portrait 216/268 with 42 pt keys (73.3 pt wide) where a fresh keyboard draws the 170/222 landscape grid | Lands on 951×264 |
| **Rotate** open tall → wide, row on | **#982 reproduced.** `numberRowMismatchReload trigger=rotation` first builds landscape without the row (correct). Then the re-presentation's `viewWillAppear` logs `numberRowMismatchReload trigger=viewWillAppear built=false current=true landscape=false onScreen=false` and rebuilds **with** the number row, 322 pt, in the wide pose | Lands on 951×264 |
| **Fold** (open → cover), grid built in the open landscape | **Stale.** No Dictus callback runs. The cover keeps the 170 pt landscape grid: 35.3 pt keys on a 42.5 pt pitch (the even grid, since the SE portrait plane needs 208 pt), against 42 pt fresh | Lands on 466×304 |
| **Fold**, grid built in portrait | Fine (same 216 grid; the key widths reflow) | Lands on 466×304 |
| **Half-open** (180 → 120 → 180) | Nothing happens (no callback) | Splits and joins (above) |
| Mid-word ("…le mon" before the caret) | Kept through every transition; the probe's text and caret never moved | Kept |

Videos (on the proofs branch):

- `dictus-unfold-rotate__inner.mp4`, inner panel, 17.5 s. Unfold at +2 s: the cover grid sits on the inner panel. Then rotate to tall, then back to wide: the portrait grid stays in the wide pose.
- `dictus-fold__cover.mp4`, cover panel, 9.5 s. Fold at +2 s from a fresh open-panel keyboard: the landscape grid lands on the cover.

`simctl io recordVideo` records one display at a time. The second recording is refused with `A recording is already in progress`, and the panel that is off records black. The inner panel's recording is in its framebuffer orientation, so the wide pose plays sideways. `logs/video-timeline.txt` has the timestamps.

### The rest of the brief

- **Orientation detected.**
  - Fresh, from the scene in every pose (`orientSource=scene`).
  - On a re-presentation after a rotation, from `UIScreen.main` (`orientSource=screen`), which on the open panel is the cover's.
  - Upright and open counts as **landscape** for Dictus: interface orientation 4, 951×669.
  - Size classes on the open panel are regular/regular both ways: `h=2 v=2` in the probe, `hSizeClass=2 vSizeClass=2` in the keyboard. They cannot tell the two open poses apart, which is why Hex reads the screen size.
- **Screen read.**
  - `UIScreen.main` is 466×678 on the open panel in every pose (678×466 when the folded device is turned).
  - The keyboard's scene screen is the panel it is drawn on: `sceneScreen=951x669` or `669x951`.
  - `UIScreen.screens` lists both panels while the device is open.
- **Globe.** `needsInputModeSwitchKey` was true in every pose: no `globeMismatchReload` line, and Dictus draws its own globe. iOS draws nothing in the band under a third-party keyboard here: 37 pt on the cover, 23 pt open upright, 75 pt open turned. Apple's keyboard has its own globe and mic in its bottom row.
- **Suggestions bar.**
  - Dictus without Full Access shows « Accès complet requis » in the toolbar, so its suggestions were not observable.
  - Apple's bar showed « «mon» » in every pose.
  - Granting Full Access needs a tap on a switch that is not in the accessibility tree (`simulator.md` section 8), and nothing here can tap.
- **Mic / recording bar.** Not tested:
  - no Full Access;
  - no model downloaded;
  - a simulator recording captures the Mac's microphone, which would raise a macOS permission prompt (forbidden).

  So *mid-recording* transitions are not covered. The toolbar's mic button is drawn in every pose (disabled look).
- **Haptics and sound.** Not observable in a simulator.
- **Blank keyboard (the one-off from #785).** Not reproduced, in 35 tries on the cover:
  - 10 cold appearances (extension killed);
  - 10 warm ones (host relaunched);
  - 5 fold/unfold cycles with the keyboard up, checked on both panels (`keyscan` found 4 rows every time).

  The original trigger, choosing Dictus from the globe menu, needs a long press, and nothing here can press. It stays open as the audit left it.

## #982: root cause, confirmed with logs

**What #1060 fixed.** `DeviceContext.isLandscape` reads `KeyboardSceneOrientation.current`: the keyboard's own window scene's `effectiveGeometry.interfaceOrientation` (`DictusKeyboard/Vendored/Models/DeviceContext.swift:106-112`). A fresh keyboard on the open panel now logs:

```
orientationMismatchReload details=built=false current=true source=scene onScreen=true
computeKbHeight details=grid=170.0 total=222.0 screen=466x678 landscape=true numberRow=false orientSource=scene sceneOrient=4 sceneScreen=951x669
```

**What it left.** When the controller is not in a window, there is no scene to read, and `KeyboardOrientation.resolve` falls back to `UIScreen.main.bounds.size` (`DeviceContext.swift:110`). On the Duo that is always the cover. #1060 expected this only in `viewDidLoad`, and handled it there with `reloadIfOrientationChanged()`.

A rotation of the open panel brings it back. iOS dismisses and re-presents the keyboard, and that `viewWillAppear` runs with no window (`onScreen=false`, `sceneOrient=0 sceneScreen=none`), *after* `viewWillTransition`'s completion has already rebuilt correctly. The late read wins:

```
15:54:24.932 numberRowMismatchReload details=trigger=rotation built=true current=false landscape=true onScreen=true
15:54:24.938 computeKbHeight details=grid=170.0 total=222.0 … landscape=true numberRow=false orientSource=scene sceneOrient=4 sceneScreen=951x669
15:54:25.286 viewWillAppear_entry details=animated=true … inputBounds=801x322 heightConst=222.0
15:54:25.291 numberRowMismatchReload details=trigger=viewWillAppear built=false current=true landscape=false onScreen=false
15:54:25.297 computeKbHeight details=grid=270.0 total=322.0 screen=466x678 landscape=false numberRow=true orientSource=screen sceneOrient=0 sceneScreen=none
```

The full lines are in `logs/dictus-numrow__hot-rotate-wide.log`, and the result is `dictus-numrow__hot-rotate-back-to-wide__982.png`: a number row in the wide pose, which #331 excludes.

**The other three suspects:**

- **`KeyboardHeightProvider` fallback.** Not the cause any more, and not the same on every build:
  - with DeviceKit 5.10.0 the Duo is `.iPhoneDuo`, diagonal 5.4 (the outer display), so `ScreenSize.size5_4` gives 216 portrait / **170** landscape (logged `grid=170.0`);
  - with 5.9.0 (the audit's build) it was `.unknown`, and `fallbackHeight` gave 216 / **175**.

  Which one a build gets depends on the machine (see PR 2).
- **DeviceKit not knowing `iPhone19,4`.** True of 5.9.0 only. DeviceKit 5.10.0 (2026-11-02) adds `iPhoneDuo` and `isFoldable` (`Source/Device.generated.swift`, `case "iPhone19,4": return iPhoneDuo`, `case .iPhoneDuo: return 5.4`).
- **`KeyboardMetrics` thresholds.** `DeviceClass.current` (`KeyboardMetrics.swift:17-20`, `UIScreen.main.bounds.height` ≤ 667 / ≤ 852) has **no reader**: nothing outside the file references `KeyMetrics` or `DeviceClass`, only comments in DictusApp and DictusCore that copied its values. Being a `static let`, it is never evaluated. Dead code, not a cause.

**And one the audit could not see.** #949 added `KeyPlaneGeometry` after the audit, and `KeyboardView.swift:1442` sizes it from `KeyPlaneSizeClass.forScreen(UIScreen.main.bounds.size)`. The cover's 678 pt long side is under 700, so every Duo pose, the inner panel included, gets the **iPhone SE** key plane:

- upright: 42 pt keys, 54 pt pitch;
- turned: 32 pt keys, 40 pt pitch, 72 pt side insets (hence 657 of 801 pt used on the open panel).

The plane is recomputed on every layout pass from `DeviceContext.current.isLandscape`, while the grid height is not. That is why a hot unfold shows landscape keys in a portrait-height grid.

**Stale grid after a fold.** Nothing on the controller recomputes the height when the size changes without the number row changing. #1060 recorded the same on an ordinary iPhone: row off, a hot portrait → landscape rotation keeps the portrait height. On the Duo, a fold or unfold is that case every time.

## Screen-API inventory (`DictusKeyboard`, `develop` `36049b92`)

**`UIScreen.main` reads.** Apple: "Use a UIScreen instance found through context instead (i.e, view.window.windowScene.screen)"; deprecated in iOS 26.0.

| Where | What it reads | On the Duo | What it should read |
| --- | --- | --- | --- |
| `DictusKeyboard/Vendored/Models/DeviceContext.swift:110` | `UIScreen.main.bounds.size`, fallback of `KeyboardSceneOrientation.current` when the controller has no scene | Cover, so portrait on the open panel. **The #982 path** | The last orientation a scene gave (kept by `KeyboardSceneOrientation`); `UIScreen.main` only before any scene was ever seen (first build) (PR 1) |
| `DictusKeyboard/Vendored/Views/KeyboardView.swift:1442` | `KeyPlaneSizeClass.forScreen(UIScreen.main.bounds.size)` | SE key plane in every Duo pose | `window?.windowScene?.screen.bounds.size` (the view is in the keyboard's window when it lays out), plus Duo entries (PR 3) |
| `DictusKeyboard/KeyboardViewController.swift:1006` | `UIScreen.main.bounds.size` for `computeKbHeight`'s `screen=` | Log only | Keep it (it shows the gap), the scene screen is already logged next to it as `sceneScreen=` |
| `DictusKeyboard/KeyboardMetrics.swift:18` | `DeviceClass.current`, `static let` | Never evaluated: no reader | Delete with `KeyMetrics` (optional PR) |
| `DictusKeyboard/Vendored/Models/KeyboardHeightProvider.swift:15`, `:27` | `portraitDeviceHeight` / `landscapeDeviceHeight`, `static let` | Reached only from `fallbackHeight`'s non-phone, non-pad branch: unreachable on any iPhone, the Duo included | Nothing to do now. If ever reached: the scene's screen, never cached in a `static let` |
| `DictusCore/Sources/DictusCore/KeyboardOrientation.swift:50` | The `screenSize` its caller passes (`UIScreen.main` today) | Pure function | Gains a "last scene orientation" input (PR 1) |

**Orientation readers** (all through `DeviceContext.current.isLandscape`, so all fixed by PR 1):

- `KeyboardLayouts.swift:74` (`drawsDigitRow`, #331);
- `KeyboardHeightProvider.swift:45-56` (portrait / landscape height, the five-row subtraction);
- `KeyboardView.swift:1443` (key plane orientation);
- `Theme.swift:198`, `:200`, `:207`, `:267` (key margins, symbol sizes);
- `KeyboardViewController.swift:204`, `:1461`, `:1576` (`builtLandscape`, `reloadIfOrientationChanged`).

One snapshot to know about: `KeyView.swift:35` keeps `private let device = DeviceContext.current` from the cell's creation. A cell reused across a rotation keeps the old orientation until the grid is rebuilt.

**Hardcoded screen sizes.**

- `KeyPlaneGeometry.swift:28-32`: < 700 small, < 900 standard, else large. The Duo's panels are 678 and 951 on their long sides, and neither matches Apple's Duo rows.
- `KeyboardMetrics.swift:19`: 667 / 852 (dead).
- `KeyboardHeightProvider.swift:166-189`: `ScreenSize` by diagonal. The Duo is 5.4 with DeviceKit 5.10.0, which is the outer display's diagonal for both panels.

**Size classes.** Read for the log only (`KeyboardViewController.swift:514`). On the open panel they are regular/regular in both poses, so they could not decide the layout anyway. Apple's Duo page: "Don't use userInterfaceIdiom or UIInterfaceOrientation for layout decisions".

## Hex (anomalyco/hex, `dev` at `0d798b8a`, MIT)

Hex's keyboard sizes itself from its **window's scene screen** and its **traits**, never from `UIScreen.main`:

- **Orientation from traits.** `FullKeyboardView.orientation(for:)` is `traits.verticalSizeClass == .compact ? .landscape : .portrait` (`ios/HEXShared/FullKeyboard/View/FullKeyboardView.swift:386-388`). On the open Duo both poses are regular, so both are "portrait" for Hex.
- **Posture from the scene's screen**, re-read on every `layoutSubviews` (`FullKeyboardView.swift:423-443`, `syncPosture()`):
  - `window?.windowScene?.screen ?? window?.screen` gives the size;
  - `KeyboardPosture.current(screenSize:isFoldable:)` (`ios/HEXShared/FullKeyboard/KeyboardLayout.swift:148-189`) maps it: `.cover` under 600 pt short side, `.unfoldedWide` when wider than tall (951×669), `.unfoldedTall` otherwise;
  - the platter inset is `(screen width − view width) / 2`;
  - when the posture or the phone size changes, it asks the controller for a new height (`onPreferredHeightChange`).
- **Foldable detection.** `isFoldable` is read once, from `SIMULATOR_MODEL_IDENTIFIER` or `uname` against `["iPhone19,4"]` (`FullKeyboardView.swift:459-470`). DeviceKit 5.10.0's `isFoldable` is the same thing.
- **Apple's rows per posture** (`KeyboardLayout.swift:459-475`):

  | Posture | Keys | Row gap | Pitch |
  | --- | --- | --- | --- |
  | Cover, upright | 45 pt | 11 pt | 56 pt |
  | Open, turned | 46 pt | 13.7 pt | 59.7 pt |
  | Open, upright | 39 pt | 12.7 pt | 51.7 pt |

  **This study's measurements match all three to the point.**
- **Where Hex and this runtime differ.**
  - Hex draws Apple's *split* keyboard when open and upright (`splitsKeyboard: self == .unfoldedWide`, behind a Labs switch to join it). On 24B91016s Apple joins at 180° and splits only when partially folded.
  - Hex's cover keycap inset is 18.5 pt; Apple's keys start 6.7 pt in here.
- **Height.** From its own metrics per posture (`KeyboardLayout.height(for:posture:…)`, `KeyboardLayout.swift:771-777`), applied through the controller's height constraint (`ios/HEXKeyboard/KeyboardViewController.swift:344-354`).
- **What to take.**
  - The scene's screen, re-read on layout.
  - A posture enum with Apple's per-posture rows.
  - The foldable flag from the model identifier.
  - Height re-requested when the posture changes.

  `KeyPlaneGeometry` already credits Hex for the approach. PR 3 and PR 4 would extend that credit, without copying code.

## Apple documentation

- **`UIScreen.main`** is deprecated in iOS 26.0: "Use a UIScreen instance found through context instead (i.e, view.window.windowScene.screen)".
  - https://developer.apple.com/documentation/uikit/uiscreen/main
- **Preparing your app for iPhone Duo.**
  - "Make layout calculations based on your scene or containing view's bounds rather than screen dimensions."
  - "Don't use userInterfaceIdiom or UIInterfaceOrientation for layout decisions."
  - https://developer.apple.com/documentation/technologyoverviews/preparing-your-app-for-iphone-duo
- **The Duo landing page.**
  - "Search your project for `UIScreen.main` and replace each use."
  - "Don't store a `UIScreen`."
  - "a fold can resize your app in the middle of a session."
  - https://developer.apple.com/iphone-duo/prepare/
- **Tech Talk "Prepare your app for iPhone Duo".** The inner display "has regular horizontal and vertical size classes" and "doesn't honor your supported interface orientations".
  - https://developer.apple.com/videos/play/tech-talks/111461/
- **`UIWindowScene.screen`**, "The screen that displays the contents of the scene", and **`effectiveGeometry`**, whose `interfaceOrientation` is what #1060 reads.
  - https://developer.apple.com/documentation/uikit/uiwindowscene/screen
  - https://developer.apple.com/documentation/uikit/uiwindowscene/effectivegeometry
- **`windowScene(_:didUpdateEffectiveGeometry:)`**: the probe used it. A keyboard extension has no scene delegate of its own.
  - https://developer.apple.com/documentation/uikit/uiwindowscenedelegate/windowscene(_:didupdateeffectivegeometry:)
- **`registerForTraitChanges(_:handler:)`** (iOS 17).
  - https://developer.apple.com/documentation/uikit/uitraitchangeobservable-67e94/registerfortraitchanges(_:handler:)
- **Custom keyboards.**
  - "A custom keyboard's width is always set by the system … To change a keyboard's height, adjust the height constraints." https://developer.apple.com/documentation/uikit/configuring-a-custom-keyboard-interface
  - "the width of the keyboard can vary, even while it's currently on screen". https://developer.apple.com/documentation/uikit/creating-a-custom-keyboard
  - The archive guide. https://developer.apple.com/library/archive/documentation/General/Conceptual/ExtensibilityPG/CustomKeyboard.html
- **`viewWillTransition(to:with:)`**.
  - https://developer.apple.com/documentation/uikit/uicontentcontainer/viewwilltransition(to:with:)
- **Hinge APIs, for apps only** (measured in #1181: none reaches a keyboard extension).
  - `UIHingeInteraction`: "Don't use hinge updates for layout." https://developer.apple.com/documentation/uikit/uihingeinteraction
  - `UIView.reservedRegions(kind:options:)`. https://developer.apple.com/documentation/uikit/uiview/reservedregions(kind:options:)
  - Developer forum thread 847963 reports reserved regions not working in keyboard extensions (FB24979539). Unofficial, no Apple answer. https://developer.apple.com/forums/thread/847963
- **Xcode 27.1 release notes, known issue:** "Running and debugging most app extensions is unavailable in the iPhone Duo Simulator runtime. (187708767)". The Xcode 27.2 notes do not mention it. On 24B91016s the Dictus keyboard extension ran in every pose.
  - https://developer.apple.com/documentation/xcode-release-notes/xcode-27_1-release-notes
  - https://developer.apple.com/documentation/xcode-release-notes/xcode-27_2-release-notes
- **Device Hub**, Apple's only documented fold control (a slider, Closed / Partially Open / Open). No command line.
  - https://developer.apple.com/documentation/xcode/interacting-with-your-app-in-device-hub

## Plan

Each PR has one purpose. They are in the order to do them. "Shared" means a file Iris's iPad work (#783) also touches.

### PR 1: keep the scene's orientation across a re-presentation (#982, 2.1)

- **Change.**
  - `KeyboardSceneOrientation` remembers the last orientation a scene gave. `current` answers in this order: scene, then last scene orientation, then `UIScreen.main`. The third happens only before any scene was seen, which is `viewDidLoad`'s first build.
  - `viewWillTransition`'s completion also calls `reloadIfOrientationChanged()`, so a fold, an unfold or a rotation with the row off rebuilds the grid and the declared height through the existing `reloadKeyboardLayout()`.
  - `viewDidAppear` re-checks once, now that the view is in a window.
  - Log `viewWillTransition to=` and the source in `computeKbHeight`.
- **Files.**
  - `DictusKeyboard/Vendored/Models/DeviceContext.swift`
  - `DictusKeyboard/KeyboardViewController.swift` (**shared with Iris**)
  - `DictusCore/Sources/DictusCore/KeyboardOrientation.swift` with `DictusCore/Tests/DictusCoreTests/KeyboardOrientationTests.swift`
- **Size.** S, about 60 lines plus tests.
- **Risk.** Medium.
  - No height constant changes, but the existing rebuild, which sets the declared height (#166), runs at two more moments. It must stay guarded by `isOnScreen` and by a real mismatch, as #1060's is.
  - On an ordinary iPhone it fixes #1060's pre-existing case: row off, a hot rotation keeps the portrait height. That makes the PR user-visible on every iPhone: `needs-physical-test`.
- **Verified by.** This study's recipe: the hinge helper, `fresh.sh`, then:
  - tall → wide with the row on: no row;
  - row off: 170/222 after unfold and after rotation;
  - fold: 216/268 on the cover.
- **Issue.** #982.

### PR 2: DeviceKit 5.10.0 as the minimum (2.1)

- **Change.** `minimumVersion = 5.8.0` becomes `5.10.0` in `Dictus.xcodeproj/project.pbxproj` (the `DeviceKit` package reference, around line 2278).
  - `Package.resolved` is git-ignored (`.gitignore:26`), so today a build gets whichever DeviceKit its machine resolves.
  - With 5.9.0 the Duo is unknown: `fallbackHeight` gives 216/175, and `isFoldable` does not exist.
  - With 5.10.0 the Duo is a 5.4-inch iPhone (216/170) and `Device.isFoldable` exists. 5.9.0 already knew every other current iPhone, the 18 Pro Max included, so only the Duo moves.
- **Files.** `Dictus.xcodeproj/project.pbxproj`.
- **Size.** XS. **Risk.** Low: the only height that moves is the Duo's landscape grid (175 → 170 pt), on builds that had resolved 5.9.0.
- **Issue.** None: draft below.

### PR 3: key plane from the keyboard's screen, with Duo postures (2.2)

- **Change.**
  - `KeyboardView.swift:1442` reads `window?.windowScene?.screen.bounds.size` instead of `UIScreen.main`.
  - `KeyPlaneGeometry` gains Duo entries for cover, open upright and open turned, from the Apple rows measured here (matching Hex's), selected by DeviceKit 5.10.0's `isFoldable` plus the screen size, as Hex's `KeyboardPosture` does.
  - Without the Duo entries, the source swap alone would move the open panel from the SE plane to the Pro Max plane, which is no closer to Apple. So the two go together.
- **Files.**
  - `DictusCore/Sources/DictusCore/KeyPlaneGeometry.swift` and its tests
  - `DictusKeyboard/Vendored/Views/KeyboardView.swift`
- **Size.** M. **Risk.** Low on ordinary iPhones (same plane, same screen), medium on the Duo (new geometry, needs a device).
- **Depends on.** PR 2.
- **Issue.** None: draft below.

### PR 4: Duo grid heights per posture (2.2, declared-height zone)

- **Change.** The grid height per Duo posture, so that the keys fill it the way Apple's rows do. Apple's keyboard frames, measured here:

  | Posture | Apple's keyboard frame | Dictus today (grid + toolbar) |
  | --- | --- | --- |
  | Cover | 304 | 268 |
  | Open, upright | 264 | 222 |
  | Open, turned | 350 | 268 |

  The rows to match:

  | Posture | Keys | Pitch |
  | --- | --- | --- |
  | Cover | 45 pt | 56 pt |
  | Open, upright | 39 pt | 51.7 pt |
  | Open, turned | 46 pt | 59.7 pt |
- **Files.**
  - `DictusKeyboard/Vendored/Models/KeyboardHeightProvider.swift`
  - possibly `DictusKeyboard/KeyboardViewController.swift` (**shared with Iris**)
- **Size.** M. **Risk.** High: this is the declared-height constraint (#166 and three regressions). It goes last and alone, with a device test.
- **Depends on.** PR 1 (otherwise the new heights are applied to the wrong orientation after a rotation) and PR 3.
- **Issue.** None: draft below. It could be folded into PR 3's issue if Pierre prefers one Duo-layout issue.

### Optional PR 5: delete `DeviceClass` and `KeyMetrics` (any time)

- **Change.** Delete `KeyboardMetrics.swift:9-60`, dead since the keys moved to the vendored grid. Update the comments that cite `KeyMetrics`:
  - `DictusApp/Onboarding/SmartModesScene.swift:261`, `:280`, `:551`
  - `DictusCore/Sources/DictusCore/Polish/SmartModeCatalogue.swift:581`
  - `DictusCore/Sources/DictusCore/Polish/SmartModeFanLayout.swift:232`
  - `DictusCore/Tests/DictusCoreTests/Polish/SmartModeFanLayoutTests.swift:8`

  They describe values copied from it, so they need rewording, not deleting.
- **Size.** XS. **Risk.** None at runtime (never evaluated). **Value.** Low: it removes a `UIScreen.main` read and a 2022 threshold table that look live. Skip if the comment churn is not worth it.

### Not planned

- **Apple's split at partial fold.** A keyboard extension gets no hinge angle: no geometry change fires between 120° and 180°, and reserved regions reportedly do not work in extensions. #1181 measured it: the iOS 27.1 hinge APIs reach the app and not the extension. Options and recommendation in [Split keyboard at half fold](#split-keyboard-at-half-fold-1181).
- **Changing what "landscape" means for the open, upright Duo.** Apple's Duo rows are neither the iPhone portrait nor the landscape ones, and PR 3 and PR 4 encode them directly.

### Issue drafts (not filed)

**Draft for PR 2**

> **Title:** Build: require DeviceKit 5.10.0 so every build knows the iPhone Duo
>
> `Package.resolved` is git-ignored, so the DeviceKit a build gets depends on the machine that resolves it: `upToNextMajorVersion` from 5.8.0 picked 5.9.0 for the #785 audit and 5.10.0 for the #785 keyboard study.
>
> The two versions differ on the iPhone Duo (`iPhone19,4`): unknown in 5.9.0, so `KeyboardHeightProvider.fallbackHeight` gives 216/175 pt; a 5.4-inch iPhone in 5.10.0, giving 216/170 pt. 5.10.0 also brings `Device.isFoldable`, which the Duo layout work needs. Every other current iPhone is the same in both.
>
> Change: `minimumVersion = 5.10.0` for the DeviceKit package reference in `Dictus.xcodeproj/project.pbxproj`. Nothing else.
>
> Test: `swift test` in DictusCore. Build all three targets. On the iPhone Duo simulator (runtime `iOS-27-2-iPhone19-4`), open and upright, check `computeKbHeight grid=170.0`.
>
> Refs #785, #982.
>
> ## TestFlight
> fr: Rien à tester sur un iPhone ordinaire ; sur iPhone Duo, le clavier ouvert à plat garde sa hauteur paysage.

**Draft for PR 3**

> **Title:** Keyboard: Apple's key plane on iPhone Duo, read from the keyboard's own screen
>
> `KeyboardView.keyPlaneSlots()` sizes the key plane from `KeyPlaneSizeClass.forScreen(UIScreen.main.bounds.size)` (`DictusKeyboard/Vendored/Views/KeyboardView.swift:1442`). On the iPhone Duo `UIScreen.main` is always the 466×678 cover, so every Duo pose gets the iPhone SE's key plane, the inner panel included:
>
> - upright: 42 pt keys on a 54 pt pitch;
> - turned: 32 pt keys on a 40 pt pitch, 72 pt in from the sides.
>
> Apple's rows on the Duo were measured in the #785 keyboard study, and they match Hex's table:
>
> | Posture | Keys | Pitch |
> | --- | --- | --- |
> | Cover | 45 pt | 56 pt |
> | Open, upright (951×669) | 39 pt | 51.7 pt |
> | Open, turned (669×951) | 46 pt | 59.7 pt |
>
> Change:
>
> - Read the keyboard window's scene screen.
> - Add Duo postures to `KeyPlaneGeometry`, selected by `Device.isFoldable` (DeviceKit 5.10.0) and the screen size.
> - Ordinary iPhones keep their plane.
>
> Depends on the DeviceKit 5.10.0 issue. Grid heights are a separate issue (declared-height zone, #166).
>
> Refs #785.
>
> ## TestFlight
> fr: Sur iPhone Duo, plié puis déplié, comparer la taille des touches avec le clavier d'Apple.

**Draft for PR 4**

> **Title:** Keyboard: iPhone Duo grid heights per posture (declared height, #166)
>
> On the iPhone Duo the Dictus keyboard declares the iPhone heights:
>
> - 268 pt (216 grid + 52 toolbar) on the cover and on the open panel turned;
> - 222 pt on the open panel upright.
>
> Apple's keyboard area is:
>
> - 304 pt on the cover;
> - 264 pt open upright;
> - 350 pt open turned.
>
> (#785 keyboard study, iOS 27.2 Duo simulator.)
>
> Change: per-posture grid heights in `KeyboardHeightProvider` for the Duo, so that PR 3's key plane fits Apple's rows. Ordinary iPhones unchanged.
>
> This touches the declared-height constraint, so: one PR, alone, after the key-plane PR and after #982's fix, with a device test of every posture and of fold/unfold with the keyboard up.
>
> Refs #785.
>
> ## TestFlight
> fr: Sur iPhone Duo, plier et déplier clavier ouvert : la hauteur doit suivre, sans espace vide ni touche coupée.

**Draft for optional PR 5**

> **Title:** Keyboard: delete the unused DeviceClass / KeyMetrics tables
>
> `DeviceClass.current` (`DictusKeyboard/KeyboardMetrics.swift:17`) reads `UIScreen.main.bounds.height` against 667/852 pt, and `KeyMetrics` derives key sizes from it. Nothing reads either one any more; only comments in DictusApp and DictusCore cite their values.
>
> Change:
>
> - Delete both.
> - Reword those comments to say the values were copied from the old table.
>
> No runtime change.
>
> Refs #785.
>
> ## TestFlight
> fr: Rien à tester : suppression de code mort.

## Split keyboard at half fold (#1181)

Pierre, 2026-12-08: half-folded, Apple splits its keyboard in two halves for the thumbs. Can Dictus know when to do the same? This section re-checks the SDK, measures what an extension gets on the Duo simulator, reads Hex, and lists the options.

**How.**

- **Simulator.** `dictus-1181-duo`: iPhone Duo, runtime 24B91016s, slimmed, deleted after the run.
- **Hinge.** Moved with this study's `hinge` helper (Appendix A).
- **Host.** KbProbe, which now also adds a `UIHingeInteraction` and logs its reserved regions: the control.
- **Keyboard: a probe extension, `hingekbd`.** A bare keyboard extension embedded in KbProbe and built with `swiftc -application-extension`. It logs (subsystem `hingekbd`):
  - `UIHingeInteraction` on its input view;
  - SwiftUI's `onHingeChange`, in a hosted view;
  - `reservedRegions(kind: .division / .occlusion, options: .includeInactive)` on the input view, its superview and its window;
  - the window scene's effective geometry and screen, `UIScreen.main`, `UIScreen.screens`;
  - the traits, and every trait change;
  - **every** `NotificationCenter` notification posted in its process;
  - `UIDevice` orientation;
  - CoreMotion's availability and any device-motion sample.
- **Poses.** Upright at 180°, then 165, 150, 120, 90 and 60°, back to 180°, folded, open again, turned at 180° and 120°, folded turned. Then a short run (upright 180 → 120 → 180, turned 180 → 120 → 180) for the probe, for Apple's keyboard and for Dictus.

### The SDK (iOS 27.2 on the M1, Xcode 27.2)

`grep` over `iPhoneOS27.2.sdk` (headers and `.swiftinterface`):

| Symbol | Where | Marked unavailable to extensions? | In the keyboard extension (measured) | In the app (control) |
| --- | --- | --- | --- | --- |
| `UIHinge` (`status`: unknown, closed, `partiallyOpen`, fullyOpen; `angle` in radians), iOS 27.1 | `UIKit.framework/Headers/UIHinge.h:15-29`, `:56-70` | no | never delivered | delivered |
| `UIHingeInteraction(updateHandler:)`: "invoked with the initial hinge state, and again whenever there is an update", `nil` hinge outside a hierarchy that provides them | `UIHingeInteraction.h:52-63` | no | **handler never called**, not even with `nil` | called at every step: `status=3 angleDeg=180.0`, then `status=2` from 175° down (164.7, 154.4, 123.5, 92.6…) |
| SwiftUI `DeviceHinge`, `DeviceHingeContext`, `View.onHingeChange(isEnabled:_:)`, iOS 27.1 | `SwiftUICore.swiftinterface:16799-16831`, `:24305` | no | never called | (not tried in the app) |
| `UIView.reservedRegions(kind:options:)`, kinds `occlusion` and `division` ("A region where an element should divide into two separate regions"), iOS 27.1 | `UIView.h:762-770`, `UIViewReservedRegion.h:55-66` | no | **empty** on the input view, its superview and its window, at every angle | `div:456,0,40x669` **active at 120°**, inactive at 180° (the hinge, 40 pt wide); turned: `div:0,456,669x40` |
| Scene geometry (`effectiveGeometry`, `interfaceOrientation`, `coordinateSpace`), `UIScreen.screens`, traits | `UIWindowScene.h`, `UIWindowSceneGeometry.h` | no | **no change between 180° and 60° upright**; they change only on fold, unfold and rotation | same |
| Keyboard frame | | | unchanged upright: probe 951 × 239, Apple 951 × 264 joined **and** split | |
| Notifications | | | 37 distinct names seen in the extension's process over the run, **none while the hinge moved from 180° down to 60° upright (no `hingekbd` line at all in those 35 s)**. `UISSystemReferenceAngleChangedNotification` fired 5 times, on fold, unfold and rotation only | |
| `UIDevice.orientation` | | | 0 (unknown) throughout | |
| CoreMotion | `CoreMotion.framework/Headers/` | | no hinge: no `hinge`, `fold` or `posture` symbol in CoreMotion, UIKit or SwiftUI headers. `CMMotionManager.deviceMotionBody` (iOS 27, `CMMotionManager.h:343`) takes a `CMBodyIdentifiable`, which `UIView` adopts (`UIView.h:792`): motion referred to a view, not an angle between panels. On the simulator `deviceMotion`, accelerometer and gyro are all unavailable, so nothing was measurable (`authorizationStatus` 3 without Full Access). And even on a device, one panel's gravity cannot give the angle between two panels | |

The hinge APIs compile in an extension (the probe was built with `-application-extension`). `NS_EXTENSION_UNAVAILABLE` is on none of them, unlike `UIApplication.sharedApplication` (`UIApplication.h:87`). They are silent at run time. This matches the unanswered forum report already cited (thread 847963, FB24979539).

**One indirect signal, in the other pose.** Turned (the inner panel taller than wide, the fold horizontal) and half folded, iOS gives the keyboard the lower half:

- Apple's frame goes from 669 × 350 to **669 × 496**, its top at the fold (y 456).
- The probe extension's view grows from 216 to **321 pt**, by layout only.
- Dictus keeps its 268 pt at the bottom and leaves an empty band above its toolbar (capture below). No `computeKbHeight` runs.

This is not the split pose: Apple stays joined there. It belongs with Duo PR 4 (the height following what iOS gives), not with a split.

**Verdict.** The hinge exists in the SDK since iOS 27.1, and nothing in the headers keeps an extension from asking. But on this runtime iOS gives a keyboard extension **no hinge state, no angle, no division region and no other change** between flat and half folded upright. The only thing that tells "upright and open" from "upright and half folded" is the hinge, and the extension does not get it.

Limits: simulator only (a device may behave differently), and a seed runtime (Apple may change it).

### Apple's keyboard, re-checked (same simulator)

- **Upright at 180°: joined.** 951 × 264.
- **Upright at 120°: split.**
  - The halves are at the screen's sides and the gap between them is the division region (x 456 to 496).
  - The suggestions move over the right half.
  - Same frame as joined.
  - This confirms #785.
- **Turned at 120°: joined**, in the lower half (669 × 496).

Hex's doc says the iOS 27.2 simulator has Apple's split off until `KeyboardShouldSplitInDefaultContext` is set. On this fresh device the key was absent from the global domain, and Apple split at 120°. The iPad's Réglages → Clavier lists « Clavier dissocié »; the iPhone Duo's keyboard preference was not read.

Apple's first appearance showed its swipe-typing introduction over the keys. One tap on « Continue » dismissed it before the run.

### Hex (anomalyco/hex, `dev` at `0bc0d8d`, MIT)

Hex splits **by posture, never by hinge**:

- **No hinge API.** No `UIHinge`, `onHingeChange` or `reservedRegions` anywhere under `ios/` (grep).
- **Posture from the screen.** `KeyboardPosture.current(screenSize:isFoldable:)` (`ios/HEXShared/FullKeyboard/KeyboardLayout.swift:161`) gives `.unfoldedWide` when the inner screen is wider than tall. `splitsKeyboard` is `self == .unfoldedWide` (`:170`). The split keys are built at `:708` and their geometry is `SplitGeometry` (`:1303`).
- **Foldable from the model identifier**, `iPhone19,4` (`ios/HEXShared/FullKeyboard/View/FullKeyboardView.swift:469-472`).
- **A Labs switch.** Réglages › Labs › « Join the keyboard when unfolded », off by default (`ios/HEXMobile/Settings/ExperimentsSettingsPage.swift:317`).
- **Hex's reason, in its doc** (`ios/docs/keyboard.md`, "## Split keyboard (iPhone Duo)", line 1218): "Apple's split follows its own Split Keyboard preference, which a keyboard extension can't read, so Hex splits whenever the Duo is in that posture."
- **Taps.** Spatial autocorrect reads them as on the unsplit keyboard (`KeyboardLayout.unsplitX`), so the key duplicated on both halves (G, V) is one key.

So Hex splits the Duo open and flat, where Apple's keyboard is joined.

### Options, since no signal reaches the extension

| Option | What Dictus does | What it loses against Apple | Cost (files, risk) |
| --- | --- | --- | --- |
| **1. Split whenever the Duo is open upright** (Hex's default) | Split at 180° as at 120°, from the scene's screen (951 × 669) and DeviceKit's `isFoldable` | Apple is **joined** flat and splits only below about 165°. Dictus would be split on a table, with two hands, where every other app shows one keyboard. Apple's own split preference is not readable | **L, high.** A split layout in the vendored grid: `KeyboardLayouts.swift` (halves, the duplicated middle key, two spaces); `KeyPlaneGeometry.swift` (a split plane, after Duo PR 3); `Vendored/Views/KeyboardView.swift` (the plane); the swipe and spatial-autocorrect key maps (taps read as unsplit, as Hex does); `ToolbarView.swift` and `RecordingOverlay.swift` (bar over the right half, a centred column). The frame does not change (Apple's split keeps 951 × 264), so the declared height need not move. A Duo device for typing and swipe |
| **2. A control to split and join** | Joined by default. A switch in the ☰ panel (or Réglages), remembered in the App Group, applied when the Duo is open upright | No automatic change with the hinge: the user flips it. One more setting | **L, high.** The same split layout as option 1, plus the switch: `KeyboardPanelView.swift`, `SharedKeys` / `KeyboardFeatureSettings`, the DictusApp settings row. Same device test |
| **3. Nothing** | Joined at every angle, as today | Thumb typing half folded, held like a book | none |

**Recommendation: option 3 for now.**

- File a Feedback asking that `UIHingeInteraction` and `.division` reserved regions reach keyboard extensions.
- Keep `hingekbd` (on the proofs branch) and rerun it on each new Duo runtime. It takes a minute and needs no Dictus build.
- If the signal arrives, split exactly where Apple does: on the division region, with its gap, guessing nothing.
- If Pierre wants a split before that, take **option 2**, off by default, after Duo PR 3 and PR 4, which give it Apple's Duo key plane. Not option 1: it would split the keyboard flat, against what Apple's keyboard shows in every other app on this runtime.

### Proofs for this section

Branch [`proofs/1184`](https://github.com/getdictus/dictus-ios/tree/proofs/1184/docs/agents/evidence/1181/duo), folder `docs/agents/evidence/1181/duo/`.

**Folders.** Each holds a `run.log` (`log show` of the probe, `hingekbd` and Dictus) and a `poses.txt` (the time of each pose).

- `hingekbd/`: the full pose run;
- `hingekbd-window/`: the short run, with the window and superview queries;
- `apple/`: Apple's keyboard;
- `dictus/`: Dictus.

**Captures.**

- Probe, upright at 120° (host: division region active; extension: `regions=none`): https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/1184/docs/agents/evidence/1181/duo/hingekbd/02-partial-120.png
- Probe, turned at 120° (extension view 655 × 321): https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/1184/docs/agents/evidence/1181/duo/hingekbd/07-open-turned-partial-120.png
- Apple, upright at 180°, joined: https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/1184/docs/agents/evidence/1181/duo/apple/01-upright-180.png
- Apple, upright at 120°, split: https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/1184/docs/agents/evidence/1181/duo/apple/02-upright-120.png
- Apple, turned at 120°, lower half: https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/1184/docs/agents/evidence/1181/duo/apple/05-turned-120.png
- Dictus, turned at 120°, empty band: https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/1184/docs/agents/evidence/1181/duo/dictus/05-turned-120.png

**Tools.** `tools/hingekbd.swift`, `tools/kbprobe.swift`, `tools/build.sh` (builds KbProbe with the extension, no Xcode project), `tools/duo-poses.sh`, `tools/duo-short.sh`.

## Limits

- **Simulator, not device.** Timing, memory, the real declared-height behaviour (#166) and the blank keyboard need a physical iPhone Duo.
  - Postures come from a private HID event. It is the event Device Hub sends, but it is not Apple-documented automation.
  - The Duo runtime is a seed (24B91016s): Apple's split behaviour, and whether third-party keyboards run at all, may change in a release runtime.
- **No taps.** `axe` is not on this Mac, and installing it was out of scope. So none of these were exercised:
  - Full Access;
  - typing, haptics, the suggestions bar with Full Access;
  - the globe menu;
  - recording.
- **Apple's French autocorrect** does not run on the simulator (`docs/keyboard-measurement.md`). Only its layout was compared.
- **Two keyboards, one device.** Apple and Dictus were measured on the same simulator, in the same field and pose, minutes apart. The keyboard list was changed with the device shut down between the runs.

## Appendix A: the hinge helper

Compiled for the simulator and run inside it:

```bash
xcrun --sdk iphonesimulator clang -target arm64-apple-ios26.0-simulator -fobjc-arc \
  -framework Foundation -framework IOKit hinge.m -o hinge && codesign -s - -f hinge
xcrun simctl spawn <udid> /abs/path/hinge angle 180         # open
xcrun simctl spawn <udid> /abs/path/hinge ramp 180 0 1500   # fold over 1.5 s
xcrun simctl spawn <udid> /abs/path/hinge rotate landscape-left
```

The full source (56 lines) is `tools/hinge.m` on the proofs branch. Its core:

```objc
NSDictionary *payload = @{@"provider": @"com.apple.Virtualization.VirtualMachines",
                          @"source": @"hinge-slider-control", @"type": @"range", @"value": @(angle)};
CFDataRef data = IOCFSerialize((__bridge CFTypeRef)payload, 1);
CFTypeRef event = IOHIDEventCreateVendorDefinedEvent(kCFAllocatorDefault, mach_absolute_time(),
                                                     0xff61, 0x5b, 0, CFDataGetBytePtr(data), CFDataGetLength(data), 0);
IOHIDEventSystemClientDispatchEvent(IOHIDEventSystemClientCreate(kCFAllocatorDefault), event);
```

- **Rotation.** The same event with `source = orientation-picker-control`, `type = enum` and the value `portrait`, `landscape-left`, `landscape-right` or `pud`.
- **Source of the payload.** callstack/agent-device, `apple/fold-helper/Fold.m` (MIT), found by reading how Argent's closed-source `simulator-server` is driven. The helper here is my own code.
- **Device Hub.** This study did not open or use it. It was already running on the Mac when the study started.

## Appendix B: files on the proofs branch

`docs/agents/evidence/785/` on `proofs/<PR>`:

- **Fresh poses:** `dictus__<pose>.png`, `apple__<pose>.png`, for the poses `folded`, `folded-turned`, `open-upright`, `open-turned` and `half-open`.
- **Apple at 150° and 180°:** `apple__open-150deg__split.png`, `apple__open-180deg__joined.png`.
- **Hot transitions:**
  - `dictus__hot-unfold__cover-grid-on-inner.png`
  - `dictus__hot-rotate-back-to-wide__portrait-grid.png`
  - `dictus-numrow__hot-rotate-back-to-wide__982.png`
  - `dictus__hot-fold__landscape-grid-on-cover.png`
- **Videos:** `dictus-unfold-rotate__inner.mp4`, `dictus-fold__cover.mp4`.
- **Measurements:** `keyscan.txt`, every key row of every fresh screenshot.
- **Logs:** `logs/`, the per-pose and per-transition log slices, Dictus with the number row off and on, and Apple.
- **Tools:** `tools/`, the sources of `hinge.m`, `kbprobe.swift`, `keyscan.swift` and `frames.swift`, plus `poses.sh`, `fresh.sh` and `show.sh`.
