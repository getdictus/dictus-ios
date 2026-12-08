# Evidence for #1181 K6a: the keyboard bar at iPad proportions

Not for merge. The change is PR #1192 (`feature/1181-ipad-k6a-toolbar`); the study is `docs/research/ipad-keyboard/README.md`, "The toolbar against Apple's bar (#1181)".

Captured 2026-12-08 on an M1, Xcode 27.2, iOS 27.2 simulators (24B8117), French, light mode. One simulator at a time, created for the run, slimmed with simslim, deleted after it. Debug `DictusApp` builds, both bundles' `DictusBuildInfo.plist` printed (`build/`):

- **iPads:** `9fd7b442`, the branch before its rebase onto `develop` `45717ecd`. The rebase brought only #1159's two-line DeviceKit pin in `project.pbxproj`; the five source files are byte-identical in `9e901677`.
- **iPhone:** `9e901677` (this branch) against `develop` `45717ecd`.

## How

- **Host:** KbProbe (the #1167/#1181 probe app), native iPad app, one `UITextView` focused at launch.
- **Keyboard list and switch:** written with the device shut down (`tools/lib.sh`, `fresh`): `AppleKeyboards` in `.GlobalPreferences.plist`, and `dictus.keyboard.iPadLayout` in the App Group's plist (`group.solutions.pivi.dictus`), so each capture names its own switch state.
- **Full Access:** the TCC row `kTCCServiceKeyboardNetwork` for `com.pivi.dictus.keyboard` (the service `tccd` names for a keyboard's open access), written with the device shut down (`fullaccess`). The bar then shows ☰ and the mic, as with the Settings switch.
- **Fresh keyboard per capture:** a reboot of this thread's simulator, then `rotate` for landscape. No process was killed or terminated.
- **Two captures per pose:** `idle` (field empty) and `typed` ("bonj" typed with `hosttap`, keys found by `keyscan`; landscape taps mapped as (x, y) → (y, H − x)). Apple's keyboard gets the same field and the same letters.
- **Measuring:** `barscan` (#1181 study) on Dictus's toolbar band (keyboard top + 55 to + 107 pt, under iPadOS's shortcut bar) and on Apple's bar (`tools/measure.sh`), ±0.5 pt. `measure.txt` per iPad is the raw output.

## Sizes, targets against measured

Targets: Pierre's K6a (2026-12-08). ☰ and mic 72 × 46, centred in the 52 pt bar (3 above, 3 under), side margins on Apple's key inset, three suggestion slots centred at Apple's slot width. "☰" scans 1 pt larger than the capsule: barscan counts the glass edge's shading.

| iPad, pose | Margin target / measured (mic's right edge) | Mic | ☰ | Bar band, mic top / bottom | Slot target | Dictus middle capsule (x) | Apple's middle slot (dividers) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| mini, upright | 6 / 6 | 72 × 46 | 73 × 47 at x 5.5 | 702–754: 705–751 | 151 | 303–453 (150) | 302–453 |
| mini, turned | 7 / 7 | 72 × 46 | 73 × 47 at x 6.5 | 376–428: 379–425 | 267 | 446–712 (266) | 445–712 |
| Air 11", upright | 9 / 9 | 72 × 46 | 73 × 47 at x 8.5 | 794–846: 797–843 | 172 | 324.5–495.5 (171) | 323.5–495.5 |
| Air 11", turned | 15 / 15 | 72 × 46 | 73 × 47 at x 14.5 | 350–402: 353–399 | 275 | 453–727 (274) | 452–727 |
| Pro 13", upright | 3.5 / 3.5 | 72 × 46 | 73 × 47 at x 3.0 | 920–972: 923–969 | 155 | 439–593 (154) | 438–593 |
| Pro 13", turned | 5 / 5 | 72 × 46 | 73 × 47 at x 4.5 | 484–536: 487–533 | 224 | 576.5–799.5 (223) | 575.5–799.5 |

The capsule is the slot minus Apple's 1 pt divider. Switch off, the same iPads show today's bar: ☰ 57 × 37 at x 11.5, mic and halo 68 × 48 with an 11 pt right margin, the values the #1181 study measured on `develop`.

Not captured here: the panel (✕, gear, « Dictus Pro »), the recording states and the Smart Mode fan. The panel opens on a long press of ☰, which `hosttap` can hold, but the sizes are the same metrics the ☰ and the mic already show; the fan and the recording halo need Pierre's iPad (the PR's manual list).

## iPhone 17 Pro: identical to develop

`iphone/pixdiff.txt` compares every capture below the keyboard's top (546 pt upright, 178 pt turned), pixel for pixel (`tools/pixdiff.swift`), so the probe's text and caret do not count.

- `develop` with the switch written off and on: identical in all 4 captures (develop never reads it).
- This branch, switch off and on, against `develop`: **typed captures identical in every case** (both samples). Idle captures: in the first sample, 8 to 25 px differ upright and 0 turned; in the second sample (`k6a2-r2`), 0 upright and 21 to 30 px turned. The differing pixels move from sample to sample (top-left of the keyboard, the system globe band), with the same code path both times: on an iPhone the branch never reads the switch (`isIPadLayoutEffective` returns false on the hardware check first) and draws `KeyboardToolbarMetrics.phone`, whose values `KeyboardToolbarMetricsTests` pins to today's literals. Each pose and state has a sample identical to `develop`, switch on and off.

## Files

- `side-by-side/<iPad>-<pose>-<idle|typed>.png`: three bands from the same field, top to bottom: **Apple's bar** and first key row; **Dictus, switch on** (iPadOS's shortcut bar, Dictus's bar, first key row); **Dictus, switch off**. Half resolution (`tools/stack.swift`). On the 13", Apple's first row is its number row, so the same taps typed other letters there; its bar and slots are the point.

- `ipad/<mini|air11|pro13>/`: `dictus-on-`, `dictus-off-` or `apple-`, then `portrait-` or `landscape-`, then `idle` or `typed`, at half resolution; `.log` (probe and Dictus lines of that boot), `.keys` (keyscan), `measure.txt`.
- `iphone/<develop|k6a2|k6a2-r2>/`: full resolution (3×), `dictus-off-` / `dictus-on-`, both poses, idle and typed; `pixdiff.txt`.
- `swift-test.txt`: `cd DictusCore && swift test`, full output, at `9e901677`: 4,662 tests, 4 skipped, 0 failures; `KeyboardToolbarMetricsTests` 12 of them.
- `build/`: the build info of each build used.
- `tools/`: `lib.sh`, `run.sh`, `device.sh`, `iphone.sh`, `measure.sh`, `keypos.py`, `pixdiff.swift`. The rest (`barscan`, `keyscan`, `hosttap`, `rotate`, KbProbe) is on `proofs/1184`, `docs/agents/evidence/1181/tools/`.
