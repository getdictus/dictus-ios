# The Dictus keyboard on iPad (#783, #125, #934)

The keyboard half of the iPad work. Iris's audit [`docs/ipad/783-ipad-audit.md`](../../ipad/783-ipad-audit.md) covers DictusApp and leaves the keyboard here: the iPad keys, the landscape height, the recording panel stretched edge to edge. This study measures the keyboard on three iPad simulators, against Apple's keyboard in the same text field, on today's build and on a local build with Iris's PR 7 (the device-family flip) applied. It ends with a plan of small keyboard PRs.

Study only: no product code changed. Measured 2026-12-08 on `develop` at `d526f3bf`.

**Follow-up #1181 (same day, `develop` at `32c6fcfe`):** Dictus's toolbar measured against Apple's bar on the same three iPads, sizes proposed, K6 split into K6a (toolbar) and K6b (recording panel). See [The toolbar against Apple's bar](#the-toolbar-against-apples-bar-1181).

**Follow-up #1338 (22 December 2026):** every remaining gap key by key, older iPads included, and the fixes in lots. See [Apple's iPad keyboard against Dictus, key by key](1338-apple-audit.md).

## In ten lines

1. **The flip changes nothing in the keyboard outside DictusApp.** In every pose and on every iPad, build (b) (`TARGETED_DEVICE_FAMILY = "1,2"`) gave the keyboard exactly what build (a) gave it: same idiom, same branch, same heights, same keys.
2. **What decides the keyboard is the host app, not Dictus's device family.** In a native iPad app (Notes, Safari, Messages), the extension's trait idiom is `.pad`. In an iPhone-only app running in compatibility mode, it is `.phone`. `UIDevice.current.userInterfaceIdiom` is `.pad` in both cases.
3. **So today, in every native iPad app, Dictus already runs the vendored giellakbd iPad branch** (`shouldUseIPadLayout`, `DeviceContext.swift:54`). This is the branch Iris's first pass photographed as "iPhone stretched": iPad margins and fonts, giellakbd's iPad heights, no Apple key plane, and the iPhone's AZERTY rows.
4. **Heights.** Dictus's keyboard frame is up to 1.5 times Apple's (1.02 on the mini turned, 1.2 to 1.5 everywhere else), and **taller turned than upright** on every iPad DeviceKit knows. On the iPad Pro 13" turned, Dictus takes 603 of the 1,032 pt screen (58 %) where Apple takes 498 (48 %). The cause is giellakbd's table (`KeyboardHeightProvider.swift:143-148`): 384/476 pt, sized for five rows of Sámi keys, filled with Dictus's four rows.
5. **Keys.** Dictus's letters are 68.5 to 111 pt tall; Apple's are 55 to 75. Dictus has the iPhone's rows plus #934's hide key. It has no delete on row 1, no return on row 2, no right shift, no right `.?123`, no two-symbol keys, no tab or caps lock (11" and 13"), and no number row (13").
6. **Unknown iPads read as 13-inch.** DeviceKit 5.10.0 does not know the iPad mini (A20 Pro), `iPad19,2`. Its diagonal falls back to 13.0, so the mini gets the 13" metrics and the fallback heights (436 pt upright).
7. **A hot rotation keeps the old height**, as on the iPhone before #1160: 511 pt upright stays 511 pt turned on the mini (68 % of its 756 pt height).
8. **Floating** (iPadOS makes every keyboard 320 pt wide): Dictus keeps its docked 436 pt. The result is tall, narrow keys, its own globe on top of iPadOS's globe band, and a hide key that floating mode has no use for.
9. **What the flip does change** is DictusApp's own text fields. They move from the compatibility column to the native one: on the Pro 13" turned, a 399 pt keyboard becomes 603 pt. The onboarding try-it step, already covered (#783 item 6), gets worse. This is inferred from the measured host rule, not run inside DictusApp.
10. **Plan.** K6a is active by default on docked iPad keyboards (#1311). Floating keyboards and iPhones keep the compact toolbar. The declared-height change (#166) remains separate.

## How it was measured

- **Build.** Debug `DictusApp` of `develop` `d526f3bf` (Xcode 27.2 27B52, iOS 27.2 simulator SDK, DeviceKit 5.10.0), in a scratch worktree. Both bundles' `DictusBuildInfo.plist` printed `d526f3bf`.
  - **(a) today:** the project as it is, every target `TARGETED_DEVICE_FAMILY = 1`.
  - **(b) after Iris's PR 7:** the ten `TARGETED_DEVICE_FAMILY = 1;` lines of `project.pbxproj` set to `"1,2"` locally (app, keyboard, widgets, share extension, tests). The built app and all three extensions carried `UIDeviceFamily = [1, 2]`. Reverted right after the build; never committed, never pushed.
  - Both builds carried one local log addition: `computeKbHeight` also printed the trait and `UIDevice` idioms, the DeviceKit device, `shouldUseIPadLayout`, `isIPhoneAppRunningOnIPad`, `isLargeIPad`, `screenInches`, the view size, the size classes and `needsInputModeSwitchKey` (`tools/studyipad-probe-line.diff`).
- **Devices.** One simulator at a time, created for the run, slimmed with simslim, deleted after it. All on the iOS 27.2 runtime (24B8117), French, light mode:

  | Simulator | Identifier | Screen (pt) | DeviceKit 5.10.0 |
  | --- | --- | --- | --- |
  | `swipe-ipad-mini`, iPad mini (A20 Pro) | `iPad19,2` | 756 × 1158 | **unknown**: diagonal falls back to 13.0 |
  | `swipe-ipad-air11`, iPad Air 11" (M4) | `iPad16,9` | 820 × 1180 | iPad Air (11-inch) (M4), 10.9 |
  | `swipe-ipad-pro13`, iPad Pro 13" (M5) | `iPad17,4` | 1032 × 1376 | iPad Pro (13-inch) (M5), 13.0 |

- **Hosts.** KbProbe, the #785/#1160 probe app: one `UITextView` with "Bonjour tout le mon", focused at launch. It logs every keyboard frame, scene geometry and trait change. This study added the host's own idiom to the log. It was built twice:
  - **native** (`UIDeviceFamily` 1, 2): a real iPad app, like Notes;
  - **compat** (`UIDeviceFamily` 1): an iPhone app in a compatibility window, like DictusApp today.
- **Keyboard choice.** `AppleKeyboards` was written with the device shut down (`simulator.md` section 8). Dictus came first for the Dictus runs, Apple's French AZERTY first for Apple's.
- **Rotation.** A real device rotation, the GSEvent Simulator.app's *Rotate* menu sends (type 50, to the device's `PurpleWorkspacePort`; layout after idb's `SimulatorPurpleHID.swift`, MIT). Two other routes were tried and rejected:
  - The app turning its own scene (`requestGeometryUpdate`, #1160's route) is refused on iPad in a native app ("The current windowing mode does not allow for programmatic changes to interface orientation"). It also turns only the host, while the keyboard stays drawn for the device's portrait.
  - The Duo study's orientation-picker HID event is ignored on this runtime, as #1160 found on the iPhone.
- **Taps.** #1160's `hosttap`, through SimulatorKit's HID client (no `axe` on this Mac), plus `hostdrag`, the same tool with a hold and a slide, used to reach Apple's floating mode.
- **Steps per keyboard and host:** fresh upright, hot turn to landscape, fresh landscape, hot turn back upright. The probe and the extension are restarted for each fresh step.
- **Key frames.** `keyscan` (#785) on each 2× screenshot, from the top of the keyboard frame the host reports. It finds rows, keycap edges and gaps, ±0.5 pt. Two cases are derived rather than scanned:
  - In compat hosts the keyboard is translucent over the dimmed area around the iPhone window, and keyscan cannot separate the upright rows from it. Those key heights are derived from the grid height and the iPhone theme's margins: grid / 4 − 2 × 5.5 pt upright, − 2 × 3.5 pt turned. The turned scans on the mini confirm the formula (61 pt keys on a 68 pt pitch).
  - Apple's compat runs give the same frames as the native ones, so only the native ones were scanned.
- **Not used:** the #954 bench (`tools/keyboard-bench/`) needs `axe`, which is not installed here.

## What iPadOS gives a third-party keyboard

Measured, the same on all three iPads:

- **It always spans the screen.** In the compat host, the window is 378 pt wide on the mini and the keyboard is 756. Iris's table shows the same for Split View tiles and Stage Manager windows: the docked keyboard does not follow the window.
- **iPadOS's shortcut bar** (undo, redo, paste: 55 pt) sits above every third-party keyboard, and a 20 pt empty band sits under it. The keyboard frame the host sees is Dictus's declared height + 75 pt. Dictus's own 52 pt toolbar comes under that bar, so Dictus shows two bars where Apple shows one, its suggestions inside its own bar. Hex measured the same 55 pt bar and 20 pt band (`ios/docs/keyboard.md`, "## iPad").
- **`needsInputModeSwitchKey` is true** on every iPad, so Dictus draws its globe, as Apple's keyboard does.
- **Size classes are regular/regular** in both orientations in a native host, so they cannot say which way up the iPad is. In the compat host they are compact/regular.

## Measurements

Heights are the keyboard frame the host receives. For Dictus that is its declared height + the 75 pt iPadOS adds; the declared height (grid + 52 pt toolbar, from `computeKbHeight`) is in brackets. Key sizes are the letter keys: height × width, row pitch, gap between keycaps, and inset from the screen edge to the first keycap. Fresh appearance.

### iPad mini (A20 Pro), 756 × 1158

| | Apple | Dictus (a), native host | Dictus (a), compat host | Dictus (b) |
| --- | --- | --- | --- | --- |
| **Upright, height** | **340** (29 % of the screen) | **511** [436 = 384 + 52] (44 %) | 455 [380 = 328 + 52] | = (a), both hosts |
| Upright, keys | 55.5 × 54.5, pitch 64.5, gap 12, inset 6 | 89 × 69.5, pitch 96, gap 6, inset 3 | 71 × 69.6 (derived), pitch 82, gap 6 | = (a) |
| **Turned, height** | **428** (57 %) | **435** [360 = 308 + 52] (58 %) | 399 [324 = 272 + 52] | = (a) |
| Turned, keys | 75 × 87.5, pitch 86, gap 14, inset 7 | 69 × 107.5, pitch 77, gap 8.5, inset 4 | 61 × 109.8, pitch 68 | = (a) |
| Branch | | iPad (`ipadLayout=true`), DeviceKit unknown, so 13", `fallbackHeight` | compat (`isIPhoneAppRunningOnIPad`), "large", 328/272 | = (a) |

### iPad Air 11" (M4), 820 × 1180

| | Apple | Dictus (a), native | Dictus (a), compat | Dictus (b) |
| --- | --- | --- | --- | --- |
| **Upright, height** | **337** (29 %) | **441** [366 = 314 + 52] (37 %) | 385 [310 = 258 + 52] | = (a) |
| Upright, keys | 55 × 55, pitch 64, gap 10, inset 9 | 68.5 × 72, pitch 78.5, gap 10, inset 5 | 53.5 × 76 (derived), pitch 64.5 | = (a) |
| **Turned, height** | **422** (51 %) | **525** [450 = 398 + 52] (64 %) | 329 [254 = 202 + 52] | = (a) |
| Turned, keys | 72.5 × 79, pitch 84.3, gap 14, inset 15 | 87.5 × 104, pitch 99.5, gap 14, inset 7 | 43.5 × 112 (derived), pitch 50.5 | = (a) |
| Branch | | iPad, 10.9" (`size10_9`, 314/398) | compat, 258/202 | = (a) |

### iPad Pro 13" (M5), 1032 × 1376

| | Apple | Dictus (a), native | Dictus (a), compat | Dictus (b) |
| --- | --- | --- | --- | --- |
| **Upright, height** | **403** (29 %) | **511** [436 = 384 + 52] (37 %) | 455 [380 = 328 + 52] | = (a) |
| Upright, keys | 58 × 64, pitch 65, gap 7, inset 3.5, **5 rows** | 89 × 97, pitch 96, gap 6, inset 3, 4 rows | 71 × 97.2 (derived), pitch 82 | = (a) |
| **Turned, height** | **498** (48 %) | **603** [528 = 476 + 52] (58 %) | 399 [324 = 272 + 52] | = (a) |
| Turned, keys | 75 × 84.5, pitch 84, gap 10, inset 5, 5 rows | 111 × 129.5, pitch 119, gap 8, inset 4, 4 rows | 61 × 131.6 (derived), pitch 68 | = (a) |
| Branch | | iPad, 13.0" (`size13_0`, 384/476) | compat, "large", 328/272 | = (a) |

Apple's rows on the mini match Hex's table to the half point (`KeyboardLayout.swift:368-371`: 55.5 pt keys, 9 pt row gap, 12 pt gaps, 6 pt in; turned 74.67, 11.17, 14, 7). On the 11" Hex's turned keys are 1 pt taller (73.67 against 72.5 here, an Air rather than a Pro). On the 13" Hex draws four rows (61.17 pt), not Apple's five.

### Keys present

| | Apple mini | Apple 11" | Apple 13" | Dictus, every iPad, (a) and (b) |
| --- | --- | --- | --- | --- |
| Row 1 | a–p, **delete** | **tab**, a–p, delete | **number row** (# @, 1 &, 2 é … ° ), _ -), delete | a–p |
| Row 2 | q–m, **return** | **caps lock**, q–m, return | tab, a–p, ^ ¨, * € | q–m |
| Row 3 | shift, w–n, two-symbol keys `, ?` `. !` `' :`, **shift** | shift, w–n, two-symbol keys, shift | caps lock, q–m, % ù, £ \`, return | shift, w–n, ', **delete** |
| Row 4 | | | shift, > <, w–n, ? , . ; / : + =, shift | |
| Bottom | globe, 123, mic, space, **123**, **hide** | globe, **.?123**, mic, space, **.?123**, hide | the same | globe, .?123, emoji, space, **return**, hide (#934) |
| Letter flicks (grey digit over each key) | yes | yes | no | no |

Dictus's `.?123` label already follows the iPad (`KeyView.swift:402`, `device.isPad`), and so does its hide key (#934, by hardware identifier). The bottom row's widths are `KeyboardBottomRowWidths`: globe 1, `.?123` 1.5, emoji 1.5, space 3, return 2, hide 1. The scans confirm them on the Pro 13: 97, 148.5, 148.5, 303.5, 200 and 97 pt.

### The rest of the brief

- **Hot rotation, both builds, both hosts.** The height is never recomputed (number row off):
  - mini upright 511 → turned 511 (fresh turned: 435);
  - Air turned 525 → upright 525 (fresh upright: 441);
  - Pro 13 turned 603 → upright 603 (fresh upright: 511).

  This is the iPhone's row-off gap that #1160 closes. #1160 was measured on the iPhone and the Duo, not on an iPad.
- **Floating** (mini, Apple's hide key held, then « Floating »; the menu is Undock, Split, Floating):
  - Apple's floating keyboard is 320 pt wide; the host gets 334 × 335 with iPadOS's globe band.
  - Dictus gets the same 320 pt width and declares 436 pt, the docked height: keys about 26 pt wide and 89 pt tall.
  - It also draws its own globe and its hide key above iPadOS's band, which already has a globe.
  - The host's keyboard notifications were garbage in floating mode (334 × 64 pt) for Dictus.
  - Turned, Dictus redeclares 360 pt.
  - Undocking back by dragging the grabber did not work with a one-finger slide. The simulator was deleted floating.
- **Split keyboard** (the mini's menu offers it): not tried. A third-party keyboard has no split, and Apple's split was not the question.
- **Split View and Stage Manager:** not driven in this study. The compat window (378 to 516 pt wide) already shows the rule: the docked keyboard spans the screen whatever the window. Iris's audit has the window sizes.
- **Emoji panel** (Air 11, (b), native): it fills the keyboard's width, under the iPadOS bar, and works. It keeps the docked height turned (hot), as the keys do.
- **Toolbar.** Full width. « Accès complet requis » is centred and the mic sits at the far right (no Full Access in these runs).
- **Recording panel. Not measured.** It needs Full Access (a tap on a switch outside the accessibility tree) and a microphone, and a simulator recording takes the Mac's, which raises a macOS permission prompt (forbidden here). From the code: `RecordingOverlay.swift` spans the keyboard. Its cancel and validate pills sit 12 and 17 pt from the edges (`:159-204`), about 950 pt apart (centre to centre) on a 13" upright and 1,290 pt turned. The waveform is 2 pt in from the sides (`:92-97`). Iris's first pass (iOS 26.5) shows it: [pro13-kbd-reminders-recording-portrait.png](https://github.com/getdictus/dictus-ios/blob/defe32fb31067fbf5d9d6a27037f1edc2d10d1d5/docs/agents/screens/ipad/pro13-kbd-reminders-recording-portrait.png?raw=true).

## What the flip breaks that is fine today

The question matters because adding iPad to the device family cannot be undone on the App Store.

**Measured: nothing changes for the keyboard in other apps.** In builds (a) and (b), on the three iPads, upright and turned, fresh and hot, native and compat host, the extension reported the same values:

- the same trait idiom (the host's) and the same `UIDevice` idiom (`.pad`);
- the same branch and the same `computeKbHeight`;
- the same keyboard frame and the same screenshots.

The keyboard extension's own `UIDeviceFamily` does not decide what iPadOS gives it; the host does.

**What changes is DictusApp as a host.** Today DictusApp is an iPhone app in a compatibility window, so the Dictus keyboard inside it takes the compat branch. After the flip it is a native iPad app, and the keyboard inside it takes the iPad branch:

| Inside DictusApp | Today (compat) | After the flip (native) |
| --- | --- | --- |
| mini, upright / turned | 455 / 399 pt | 511 / 435 pt |
| Air 11, upright / turned | 385 / 329 pt | 441 / **525 pt (64 %)** |
| Pro 13, upright / turned | 455 / 399 pt | 511 / **603 pt (58 %)** |

- **Where it shows.** The onboarding try-it step (`GlobeKeyTutorialPage.swift`): #783 item 6 already found « Passer » covered there. Also any other DictusApp field, and the Dictus keyboard used to test settings.
- **How this is known.** Inferred from the host rule measured above (native vs compat KbProbe), not run inside DictusApp: reaching the try-it step takes the whole onboarding by taps.
- **What it means for the order.** If PR 7 ships before the height PR below (K3), DictusApp's own fields get the tallest keyboard of the matrix.
- **What else rides on the flip** (device checks for PR 7, outside a simulator):
  - The hand-off from the keyboard to DictusApp and back (#986). The app it opens is no longer a compat window.
  - The dictation start from the keyboard (`extensionContext` open).
  - Apple's keyboard inside DictusApp: today the system shows its iPhone keyboard in the compat window. That is the app side, Iris's.

**What the flip does not fix:** everything in the gaps below. It exists today in every native iPad app.

## Gaps against Apple's iPad keyboard

1. **Declared height.** It is up to 1.5 times Apple's frame (1.02 to 1.5), and taller turned than upright wherever DeviceKit knows the iPad. Source: giellakbd's iPad table, `KeyboardHeightProvider.swift:143-148` (318/404, 314/398, 384/476). Those values were sized for five-row Sámi keyboards (`normalRowCount` 5 for a large iPad, `:52`); Dictus fills them with four rows. #166 territory.
2. **Key plane.** Dictus's keys are the giellakbd iPad theme's margins on an even grid (`Theme.swift:227-282`). Apple's key plane (#949) is switched off on iPad: `KeyboardView.swift:1441`, `guard device.isPhone, !shouldUseiPadLayout`. Keys are 21 to 60 % taller than Apple's (8 % shorter on the mini turned, where the fallback height is smaller), insets are 3 to 7 pt where Apple's are 3.5 to 15, and the gaps differ.
3. **Rows and keys.** These are the iPhone's rows. Missing:
   - delete on row 1 and return on row 2;
   - the right shift and the right `.?123`;
   - the two-symbol keys;
   - tab and caps lock (11", 13");
   - Apple's 13" number row (`drawsDigitRow` excludes every iPad on purpose, `KeyboardLayouts.swift:72`, #336);
   - letter flicks.
4. **iPad size from DeviceKit's diagonal**, not from the screen (`DeviceContext.swift:21-40`). Every iPad DeviceKit does not know yet becomes a 13" iPad. Today that is the iPad mini A20 Pro. With DeviceKit pinned to 5.10.0 (#1159), it will be every new iPad until the pin moves.
5. **Compat hosts get a third layout.** In iPhone-only apps (and DictusApp until PR 7) the trait idiom is `.phone`, so Dictus draws the iPhone theme at 258/202 pt or 328/272 pt (`KeyboardHeightProvider.swift:64-67`). Apple shows its full iPad keyboard there, at the same frame as in a native app (mini 340/428, Air 337/422).
6. **Hot rotation.** The old height is kept. #1160 fixes it on the iPhone; it needs checking on an iPad.
7. **Floating.** Not detected: docked height in a 320 pt keyboard, a second globe, a hide key.
8. **Two bars.** iPadOS's shortcut bar (55 pt) above Dictus's toolbar (52 pt). The shortcut bar belongs to the host and cannot be removed. The toolbar is Dictus's: it could take less on an iPad, or carry what iPadOS's bar does not. That is a design question for Pierre, not a measurement. Its proportions were measured in #1181 (section below).
9. **Recording panel.** Edge to edge; pills at the corners (code, and Iris's first-pass capture).
10. **Dead vendored iPad code.** giellakbd's JSON layout path was never used: `DeviceVariant`, `RawKeyDefinition`, `RawKeyboardMode`, `RawKeyboardDefinition` and `SystemKeys.swift`, removed in #1357 (K7). Dictus builds its layouts in code (`KeyboardLayouts`). `keyboardModeDefinitions` (`KeyboardView.swift`), listed here as dead at first, was not: holding the return key called it, on iPhone too, and opened an empty menu. That menu is removed in #1437.

## Hex (anomalyco/hex, `dev` at `0866310`, MIT)

Hex is also iPhone-only (`ios/project.yml:100`, `TARGETED_DEVICE_FAMILY: "1"`) and draws an iPad keyboard anyway.

- **iPad detection: the idiom.** `FullKeyboardView.isPad = UIDevice.current.userInterfaceIdiom == .pad` (`ios/HEXShared/FullKeyboard/View/FullKeyboardView.swift:466-467`), with the comment "the keyboard runs as an iPad keyboard even though the app is iPhone-only". This study measured the same thing (`idiomD=1` in every run), and also that the trait idiom follows the host.
- **Size from the screen, not the model.** `KeyboardPadSize` comes from the screen's shorter side (`ios/HEXShared/FullKeyboard/KeyboardLayout.swift:99-114`): under 800 pt the mini, under 1,000 pt the 11", else the 13". It is read on every layout from `window?.windowScene?.screen` (`FullKeyboardView.swift:433-452`).
- **Docked vs floating by the keyboard's width:** under 500 pt is floating (`KeyboardLayout.swift:116-143`). Orientation comes from the keyboard's width against the screen's shorter side, because the size classes stay regular both ways (`:132-140`).
- **Apple's rows per size and orientation**, measured on iPadOS 27.2 (`KeyboardLayout.swift:341-382`): mini, 11" and 13" docked, upright and turned, plus floating (38.25 pt keys on a 54.3 pt pitch). 44 pt are kept clear above the strip for iPadOS's shortcut bar (`padClearance`, `:385`), and the dictation bar does the same (`ios/HEXKeyboard/KeyboardViewController.swift:326-337`).
- **The iPad's own rows** (`ios/HEXShared/FullKeyboard/KeyboardPadRows.swift:3-60`): the mini's rows on every iPad, with the two-symbol keys, delete on row 1, return on row 2, a right shift, and a bottom row of globe, 123, Hex key, space, 123 or emoji, hide. Tab, caps lock and the 13" number row are "a later step" (`ios/docs/keyboard.md`, "## iPad", line 1242). It also has key flicks behind a setting.
- **Floating:** Hex becomes Apple's floating keyboard, 271 pt, and draws no globe of its own there (`FullKeyboardView.swift:457-464`).
- **Split keyboard on iPad:** none. Hex's split is the iPhone Duo's only.
- **Where this study differs from Hex:**
  - Hex measured Apple's 11" on a Pro (834 pt); the Air here (820 pt) is about 1 pt shorter turned.
  - Hex draws the 13" with four rows; Apple's has five (58 pt keys, 65 pt pitch upright).
- **What to take:**
  - the size class from the screen's shorter side;
  - floating by width;
  - Apple's per-size rows, re-measured here;
  - the mini's row structure first.

  No code to copy: the Dictus grid is giellakbd's collection view, Hex's is its own.

## The toolbar against Apple's bar (#1181)

Pierre, 2026-12-08: on iPad the mic and the ☰ are far too small next to the keys. This section measures Dictus's bar against Apple's on the same three iPads and proposes sizes.

**How.** Debug `DictusApp` of `develop` `32c6fcfe` (both bundles' `DictusBuildInfo.plist` printed it), Xcode 27.2, iOS 27.2 (24B8117), DeviceKit 5.10.0. Same three iPad types, one simulator at a time, slimmed, deleted after its run. Same native KbProbe host, French AZERTY.

- **Full Access granted** by `hosttap` in Réglages → Général → Clavier → Claviers → Dictus. In #1167 it was off, so the bar showed « Accès complet requis ». Here it shows the ☰ and the mic.
- **One fresh keyboard per pose.** Reboot the simulator, turn it (`rotate`), launch the host. No process was killed.
- **Three captures per pose:**
  - field empty (the idle bar);
  - "Bonjour tout le mon" (mid-word);
  - one letter typed, so the keyboard shows its suggestions. Upright only: `hosttap` sends upright coordinates, so the taps in the turned pose missed. Those captures are left out of the proofs.
- **Measuring tools.**
  - `barscan` is new: it finds the objects (buttons, glyphs, words) in a horizontal band of a screenshot, to ±0.5 pt.
  - `keyscan` (#785) measures the keys.
  - `tools/measure.sh` on the proofs branch has the bands.
- **Keyboard frames.** All twelve are the same as in #1167: Dictus 511/435, 441/525, 511/603; Apple 340/428, 337/422, 403/498.

### What Apple's bar is

- **No mic in the bar.** Apple's dictation mic is a **key**, third in the bottom row (globe, 123 or `.?123`, mic, space…). It is as tall as a letter key and about as wide: 1.0 to 1.07 letters, or 1.39 on the 13", whose bottom-row keys are all wider.
- **The bar is iPadOS's shortcut bar**, the one iPadOS also puts above Dictus:
  - undo and redo are 17.5 × 17.5 pt glyphs and paste is 18 × 23 pt;
  - their centres are at x 39, 85 and 131, 25 pt below the keyboard's top;
  - this is the same on all three iPads and in both orientations. **Apple does not scale its bar with the iPad or the orientation; only the keys change.**
- **Suggestions.** Apple fills the bar's middle with three suggestion slots, split by 1 × 29 pt dividers and centred on the screen. The right end is empty in this host. Over Dictus, the same bar shows nothing in the middle.

| iPad, pose | Apple's band (keyboard top → row 1) | Suggestion slot width | Letter key, h × w | **Mic key, w × h** |
| --- | --- | --- | --- | --- |
| mini, upright | 63 | 151 | 55.5 × 54.5 | **57 × 55.5** |
| mini, turned | 66 | 267 | 75 × 87.5 | **88.5 × 75** |
| Air 11", upright | 63 | 172 | 55 × 55 | **59 × 55** |
| Air 11", turned | 66 | 275 | 72.5 × 79 | **80 × 72** |
| Pro 13", upright | 61 | 155 | 58 × 64 | **89 × 58** |
| Pro 13", turned | 63 | 224 | 75 × 84.5 | **117.5 × 75** |

### What Dictus's bar is

**The same on every iPad and in both orientations.**

- **Position.** A 52 pt bar whose top is 55 pt under the keyboard's top, under iPadOS's bar. The 20 pt band iPadOS adds is at the bottom, under the keys, not between the bars.
- **☰.** A 56 × 36 capsule (scanned 57 × 37), 12 pt from the left edge.
- **Mic.** A 56 × 36 pill with a 66 × 46 halo (scanned 68 × 48), 11 pt from the right edge.
- **Both** are centred 28 pt under the bar's top.
- **Suggestions** (upright, one letter typed):
  - three slots fill the space between the left edge and the mic, and they hide the ☰;
  - the highlighted slot is a capsule 219 × 36 (mini), 240 × 36 (11") or 311 × 36 (13");
  - the words are Apple's size ("mon" is 31.5 pt wide in both keyboards).

| iPad, pose | Dictus letter key, h × w | Pill height / key height | Pill width / letter width | Pill height / **Apple's** key height (once K2 draws Apple's keys) |
| --- | --- | --- | --- | --- |
| mini, upright | 89 × 69.5 | 0.40 | 0.81 | 0.65 |
| mini, turned | 69 × 107.5 | 0.52 | 0.52 | 0.48 |
| Air 11", upright | 68.5 × 72 | 0.53 | 0.78 | 0.65 |
| Air 11", turned | 87.5 × 104 | 0.41 | 0.54 | 0.50 |
| Pro 13", upright | 89 × 97 | 0.40 | 0.58 | 0.62 |
| Pro 13", turned | 111 × 129.5 | 0.32 | 0.43 | 0.48 |

**The reference is the iPhone.** There the pill is 36 pt against Apple's 43 pt keys (the standard plane upright, `KeyPlaneGeometry.swift:87`): **0.84**.

**Two causes:**

1. Dictus's keys are 1.2 to 1.6 times Apple's (gap 2 above). K2 and K3 fix that, and alone they take the ratio from 0.32–0.53 to 0.48–0.65.
2. The bar is sized for an iPhone. Even with Apple's keys it stays well under the iPhone's 0.84.

### Gboard and SwiftKey

**Not installed.** The simulator has no App Store (`simctl listapps` lists none), and App Store builds are encrypted device binaries; neither vendor ships a simulator build.

Online, nothing reliable gives their iPad bar's dimensions, so no figure is given here. What exists:

- **Gboard.** [Google's help page on voice typing](https://support.google.com/gboard/answer/2781851) describes the mic and the movable voice toolbar on Android. The iOS voice typing is a hold on the space bar's mic, which opens the Gboard app ([TechCrunch, 2017-02-23](https://techcrunch.com/2017/02/23/googles-ios-keyboard-gets-the-one-feature-it-really-lacked-voice-typing/)).
- **SwiftKey.** [Microsoft's support page](https://support.microsoft.com/en-us/swiftkey-keyboard/how-do-i-access-toolbar-in-microsoft-swiftkey-keyboard) says the toolbar opens from an icon left of the prediction bar.
  - Wikipedia says Microsoft announced the end of SwiftKey on iOS in September 2022 ([Microsoft SwiftKey](https://en.wikipedia.org/wiki/Microsoft_SwiftKey)).
  - The [App Store listing](https://apps.apple.com/app/id911813648) is still live.
  - Unverified either way.

### Proposed sizes

**Rule:**

- Against Apple's keys, the bar's controls keep the proportion they have on the iPhone (0.84 of a key's height).
- The bar keeps its **52 pt**, so the declared height (#166) does not move.
- Like Apple's bar, it is **one size on every iPad and in both orientations**.

| Element | iPhone (unchanged) | iPad today | **iPad proposed** (mini, 11", 13"; upright and turned) |
| --- | --- | --- | --- |
| ☰ capsule (and the panel's ✕ in its place) | 56 × 36, glyph 17 | same | **72 × 46**, glyph 22 |
| Mic pill | 56 × 36, glyph 14, halo 66 × 46 outside | same | **72 × 46**, glyph 18. The halo becomes a 2 pt ring just inside the pill's edge: an outside halo would need 56 pt and the bar has 52 |
| ☰ "voice notes" halo (#639) | 66 × 46 outside | same | the same inside ring as the mic |
| Gear (panel) | 36 circle, glyph 19 | same | **46**, glyph 24 |
| « Dictus Pro » pill (panel) | 28, text 14 | same | **36**, text 17 |
| Paste, undo, recovered-text pills (centre slot) | 36 high | same | **46** high |
| Suggestions | three slots across the bar, capsule 36 | same | **three slots centred on the screen at Apple's slot width** (table above: 151/267, 172/275, 155/224); capsule 46; text unchanged (already Apple's size) |
| Side margins | 12 left, 11 right | same | the key plane's side inset, so the ☰ starts over the first key and the mic ends over the last one: Apple's 6, 9, 3.5 upright and 7, 15, 5 turned once K2 lands; 12 before K2 |
| Bar | 52, 4 above the controls | same | **52**, 3 above and 3 under the 46 pt controls |

**What this gives with Apple's keys.**

- The pill is 0.83 of a key's height on the mini upright, 0.84 on the 11" and 0.79 on the 13", where the iPhone has 0.84.
- Turned it is 0.61 to 0.63, against 0.32 to 0.52 today.
- The 72 pt width is 1.3 letters upright (mini, 11"), 1.1 (13"), and 0.8 to 0.9 turned.

**Not proposed, for Pierre to weigh:**

- **A taller bar when turned.** It could take a 50 pt pill in Apple's 66 pt band. The gain is in landscape only, and it moves the declared height, so it would ride with K3, after Pierre has seen K6a on his iPad.
- **The mic as a bottom-row key, where Apple's is.** This is the most Apple-like option. But it moves Dictus's main control, its Smart Modes fan and its recording states. K4a also gives that slot to the emoji key. It is a design question, not a size.
- **Putting Dictus's controls into iPadOS's bar.** Not possible: that bar belongs to the host's text field (`inputAssistantItem`), not to the keyboard.

### Proofs for this section

Branch [`proofs/1184`](https://github.com/getdictus/dictus-ios/tree/proofs/1184/docs/agents/evidence/1181), folder `docs/agents/evidence/1181/ipad/<mini|air11|pro13>/`. It holds half-resolution captures, the logs of each step, and `measure.txt` (every band and every key row, raw).

- mini, Dictus upright: https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/1184/docs/agents/evidence/1181/ipad/mini/dictus-portrait-idle.png
- mini, Apple upright: https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/1184/docs/agents/evidence/1181/ipad/mini/apple-portrait-midword.png
- mini, Dictus suggestions: https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/1184/docs/agents/evidence/1181/ipad/mini/dictus-portrait-typed.png
- Air 11", Dictus turned: https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/1184/docs/agents/evidence/1181/ipad/air11/dictus-landscape-idle.png
- Air 11", Apple turned: https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/1184/docs/agents/evidence/1181/ipad/air11/apple-landscape-idle.png
- Pro 13", Dictus suggestions: https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/1184/docs/agents/evidence/1181/ipad/pro13/dictus-portrait-typed.png
- Pro 13", Apple with one letter typed: https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/1184/docs/agents/evidence/1181/ipad/pro13/apple-portrait-typed.png
- Measurements: https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/1184/docs/agents/evidence/1181/ipad/mini/measure.txt (and `air11/`, `pro13/`)

## Plan: small keyboard PRs

**K6a is active by default on every docked iPad keyboard** in Debug, TestFlight and App Store builds (#1311). `KeyboardRootView` uses `KeyboardToolbarMetrics.resolve` to select the toolbar from the hardware, screen size and keyboard width. Floating iPad keyboards and iPhones use the compact toolbar. Both bars are 52 pt high.

**Historical reproduction notes.** To reproduce the original K6a measurements on a Debug build from before #1311, enable « Clavier iPad » on iPad using the App Group key `dictus.keyboard.iPadLayout` or the launch argument `-DictusDebugIPadLayout YES`. The switch defaulted to off and had no effect in Release. #1311 removed it. The switch column below records the original rollout plan.

| # | Goal | Files | Original switch plan | Risk | Test | Depends on |
| --- | --- | --- | --- | --- | --- | --- |
| **K1** | Foundation: `PadKeyboardGeometry` in DictusCore. Size class from the screen's shorter side (mini < 800, 11" < 1000, 13"), floating when the keyboard is under 500 pt wide, orientation from the keyboard's width. Apple's rows per size and orientation, from the tables above. Target grid heights. Plus the switch. No reader in the keyboard yet | new `DictusCore/Sources/DictusCore/PadKeyboardGeometry.swift` + tests; `KeyboardFeatureSettings.swift`, `SharedKeys.swift`; `DictusApp/DictusApp.swift` (launch argument, beside `:381`); `DictusApp/Views/KeyboardSettingsView.swift` (switch row) | adds it | none at runtime | `swift test` | nothing; warn Iris (two DictusApp files) |
| **K2** | Apple's key plane on iPad: keys at Apple's sizes, pitch, gaps and insets, at the bottom of today's grid. The height does not move | `DictusKeyboard/Vendored/Views/KeyboardView.swift` (`:1441` guard, plane source), `DictusCore/.../KeyPlaneGeometry.swift` or K1's file, `DictusKeyboard/Vendored/Models/Theme.swift:185-190` | on | low: no height change, iPhone guard untouched | simulator (this study's `rotate` + keyscan, three iPads); Pierre's iPad for typing feel | K1; after #1161 / #1162 (same files) |
| **K3** | **Declared height on iPad (#166).** Grid = Apple's rows per size and orientation (4 × pitch + insets; five rows on the 13" once K4b lands), from the screen, not DeviceKit's diagonal. Compat hosts get the same value as native ones. Fixes the unknown-iPad fallback | `DictusKeyboard/Vendored/Models/KeyboardHeightProvider.swift:63-79`, `:152-155`; `DictusKeyboard/Vendored/Models/DeviceContext.swift:21-60` (**shared**); `DictusKeyboard/KeyboardViewController.swift:977-999` (**shared**, only if the provider needs the keyboard's screen) | on | **high**: declared height. Alone, last of its batch, device test | simulator (frames per pose, fresh and hot); **Pierre's iPad**: globe cycling between keyboards (#166's trigger), rotation with the keyboard up, Split View | K1, K2, **#1160 merged** (hot rotation) |
| **K4a** | iPad rows, the mini's structure on every iPad: delete on row 1, return on row 2, two shifts, the two-symbol keys, a right `.?123` (emoji keeps its key, where Apple's mic is), hide stays | `DictusKeyboard/KeyboardLayouts.swift:363-390`; new pad-rows file in DictusCore + tests; `DictusCore/.../HideKeyboardKey.swift` (`KeyboardBottomRowWidths`); `KeyView.swift` (shifted symbol on two-symbol keys) | on | medium: spatial autocorrect and swipe typing read key positions; typing must be re-checked | simulator (keyscan against Apple's rows); **Pierre's iPad** (typing, autocorrect, swipe) | K2 |
| **K4b** | 11" and 13" extras: tab, caps lock, Apple's 13" number row with its symbols | `KeyboardLayouts.swift`, the pad-rows file; `KeyboardHeightProvider.swift` (13" five rows) | on | medium | simulator; Pierre's iPad if it is an 11" or 13" | K4a, K3 |
| **K5** | Floating: under 500 pt wide, the iPhone layout and an iPhone height (Apple's floating keyboard, Hex's 271 pt), no globe of Dictus's own (iPadOS draws one), no hide key; re-request the height when the width changes | `DictusKeyboard/KeyboardViewController.swift:694` (`viewDidLayoutSubviews`), `:716` (height constraint), `:915` (`viewWillTransition`) (**shared**); `DeviceContext.swift:54-60` (**shared**); `KeyboardLayouts.swift` (globe, hide) | on | **high**: the height changes while on screen (#166) | simulator (`hostdrag` to « Floating »); **Pierre's iPad** (pinch in and out, keyboard switching while floating) | K1, K3 |
| **K6a** (#1181) | The toolbar at iPad proportions (section above): ☰, mic, ✕, gear and centre-slot pills at 72 × 46 (gear 46, Pro pill 36), the halos as inner rings, the suggestions as three slots centred at Apple's slot width, side margins on the key plane's inset. One size on every iPad, both orientations. **No height change: the bar keeps its 52 pt** | `DictusKeyboard/Views/ToolbarView.swift` (`:237-252` padding and bar, `:1021` `micPillWidth`, `:1029` `iconDiameter`, `:1070` `barIcon`, `:1101` `proEntry`); `DictusCore/Sources/DictusCore/Design/AnimatedMicButton.swift` (`:125-127` pill size, `:192` glyph, `:420-422` halo: a pad pill size, the circle mode used by DictusApp untouched); `DictusKeyboard/Views/SuggestionBarView.swift` (`:216-225` `CapsuleMetrics`, slot layout); `DictusKeyboard/KeyboardRootView.swift:183` (hands the bar the iPad metrics); K1's `PadKeyboardGeometry` gains the bar's metrics, with tests | **Default on docked iPad since #1311** | low: no declared height change, iPhone path guarded. To watch: the ☰ and mic stay twins (#641), the Smart Modes fan and the ☰ long press start on a bigger control, the halo moves inside | simulator (`barscan` on the three iPads, upright and turned); **Pierre's iPad**: halo look, fan, ☰ tap and long press, paste pill | K1; margins on the key plane once K2 lands |
| **K6b** | Recording panel on a docked iPad keyboard: full width, with the toolbar's side margins. ✕ and ✓ sit where ☰ and the mic sit, the waveform fills the width between the margins and the timer is centred. This replaces the centred column first planned here: Pierre tried it (520 pt) on his iPad Pro 11" and found the panel tiny, so he asked for the full width on 2026-12-23. The floating keyboard keeps the phone layout. No height change | `DictusKeyboard/Views/RecordingOverlay.swift:159-204`, `DictusKeyboard/KeyboardRootView.swift:312` | on | low | **Pierre's iPad** (recording needs Full Access and a microphone) | K1; after K6a (same pill sizes) |
| K7 (#1357) | Delete giellakbd's unused iPad paths: `DeviceVariant` and the JSON `platformize` path, `SystemKeys.swift`. `keyboardModeDefinitions` was reachable (finding 10): #1437 removes it | `KeyboardDefinition.swift`, `KeyDefinition.swift`, `SystemKeys.swift` | none | none (unreachable) | build, `swift test` | none |

**Order.** K1 → K6a → K6b (any time after K1) → K2 → K3 → K4a → K4b → K5; K7 whenever. K6a is the answer to « ça fait tache » that does not wait for the declared-height PR; K2 and K3 then improve the proportion again by shrinking the keys.

**Against Iris's plan:**

- **PR 7 (the flip).** No keyboard PR depends on it, and it depends on none, but two things tie them. K3 should be merged before PR 7 reaches the App Store; otherwise DictusApp's own fields show the 525 to 603 pt landscape keyboard. And PR 7's device pass should include the keyboard in the onboarding try-it step and the keyboard → app → keyboard hand-off (#986).
- **Her PRs 2 to 6.** No file in common. The K1 switch row was removed in #1311.

**Shared files, line by line:**

| File | K1 | K2 | K3 | K4a/b | K5 | K6a/b | K7 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `KeyboardViewController.swift` | | | `:977-999` if needed | | `:694`, `:716`, `:915` | | |
| `KeyboardState.swift` | | | | | | | |
| `DeviceContext.swift` | | | `:21-60` | | `:54-60` | | |
| `DeviceCapabilities.swift` | read only (`isIPad`, in `+DynamicIsland.swift:30`) | | | | | | |

The Duo PRs in flight touch `KeyPlaneGeometry.swift`, `KeyboardView.swift`, `DeviceContext.swift` and `KeyboardHeightProvider.swift` too (#1160, #1161, #1162). K2, K3 and K5 rebase on them.

## Limits

- **Simulator only.** Nothing here ran on a physical iPad. A device is needed for the declared-height behaviour (#166's globe cycling), recording, the hand-off (#986), and typing feel.
- **The recording panel was not measured** (no Full Access, no microphone). Neither were the suggestions bar with Full Access, haptics, or sounds.
- **DictusApp as a host** after the flip is inferred from the host rule, not run.
- **Split View and Stage Manager** were not driven: the compat window is the narrow-window case measured.
- **Compat key heights** are derived from the grid height and the theme margins (see How it was measured); the native ones and Apple's are scanned.
- **Runtime:** iOS 27.2 (24B8117), Xcode 27.2, macOS 27.2.1, French AZERTY only. Apple's rows in other languages were not measured.

## Proofs

Branch [`proofs/1167`](https://github.com/getdictus/dictus-ios/tree/proofs/1167/docs/agents/evidence/1167), folder `docs/agents/evidence/1167/`. Screenshots are at half resolution; each `.log` is that step's Dictus and probe log lines. Folders are by device (`mini`, `air11`, `pro13`), then `a`, `b` and `apple`. File names: `native-` / `compat-` + `1-fresh-portrait`, `2-hot-to-landscape`, `3-fresh-landscape`, `4-hot-to-portrait`.

- **Mini:**
  - Apple: https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/1167/docs/agents/evidence/1167/mini/apple/native-1-fresh-portrait.png
  - Dictus (a): https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/1167/docs/agents/evidence/1167/mini/a/native-1-fresh-portrait.png
  - Dictus (b): https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/1167/docs/agents/evidence/1167/mini/b/native-1-fresh-portrait.png
  - Compat host: https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/1167/docs/agents/evidence/1167/mini/a/compat-1-fresh-portrait.png
  - Hot turn, upright height kept: https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/1167/docs/agents/evidence/1167/mini/a/native-2-hot-to-landscape.png
- **Mini, floating:**
  - Apple: https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/1167/docs/agents/evidence/1167/mini/floating/apple-floating-portrait.png
  - Dictus: https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/1167/docs/agents/evidence/1167/mini/floating/dictus-a-floating-portrait.png
- **Air 11:**
  - Apple upright: https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/1167/docs/agents/evidence/1167/air11/apple/native-1-fresh-portrait.png
  - Apple turned: https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/1167/docs/agents/evidence/1167/air11/apple/native-3-fresh-landscape.png
  - Dictus (a) turned: https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/1167/docs/agents/evidence/1167/air11/a/native-3-fresh-landscape.png
  - Dictus (b) turned: https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/1167/docs/agents/evidence/1167/air11/b/native-3-fresh-landscape.png
  - Emoji panel: https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/1167/docs/agents/evidence/1167/air11/extras/dictus-b-emoji-portrait.png
- **Pro 13:**
  - Apple upright: https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/1167/docs/agents/evidence/1167/pro13/apple/native-1-fresh-portrait.png
  - Apple turned: https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/1167/docs/agents/evidence/1167/pro13/apple/native-3-fresh-landscape.png
  - Dictus (a) upright: https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/1167/docs/agents/evidence/1167/pro13/a/native-1-fresh-portrait.png
  - Dictus (a) turned: https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/1167/docs/agents/evidence/1167/pro13/a/native-3-fresh-landscape.png
  - Dictus (b) turned: https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/1167/docs/agents/evidence/1167/pro13/b/native-3-fresh-landscape.png
  - Compat turned: https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/1167/docs/agents/evidence/1167/pro13/a/compat-3-fresh-landscape.png
- **Measurements:** https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/1167/docs/agents/evidence/1167/keyscan.txt
- **Tools:** `tools/` on the branch.
  - `kbprobe.swift`: #1160's probe, with the host's idiom added.
  - `keyscan.swift`.
  - `rotate.m`: the Rotate-menu GSEvent.
  - `hosttap.m` (#1160's, plus a hold) and `hostdrag.m`.
  - `lib.sh`, `poses.sh`, `scan.sh`.
  - `studyipad-probe-line.diff`: the local log line in both builds.
