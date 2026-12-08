# Evidence for #1180 (#1178, K1 of the iPad keyboard plan)

Not for merge. iOS 27.2 simulators (24B8117), Xcode 27.2, Debug `DictusApp`, French, light mode, Dictus without Full Access. Captured 2026-12-08. One simulator at a time (`feature/1178-ipad-k1`), created for the run, slimmed with simslim, deleted after it.

## Tests

`swift-test.txt`: `cd DictusCore && swift test` on `f52f7084`: 4651 tests, 4 skipped, 0 failures. Of these, 17 are new (`PadKeyboardGeometryTests` 12, `IPadLayoutSwitchTests` 5). DictusCore is the same at `467ac246`: the merge of `develop` and the settings row touch DictusApp only.

## The keyboard: identical to develop, switch off or on

Folders `pro13/` (iPad Pro 13" M5, `iPad17,4`), `mini/` (iPad mini A20 Pro, `iPad19,2`) and `iphone17pro/` (iPhone 17 Pro). Each holds the Dictus keyboard in KbProbe (the #1167 study's native iPad host, a `UITextView` focused at launch):
- `-portrait` is a fresh upright appearance; `-landscape` is the device turned with the study's `rotate` (Simulator's Rotate-menu GSEvent), then a fresh appearance.
- The host and the keyboard extension are restarted before each pose.

Three builds per device:
- `develop-*`: `develop` at `f2716582`, the branch's parent;
- `branch-switch-off-*`: this branch at `f52f7084` (both bundles' `DictusBuildInfo.plist` printed it), with `dictus.keyboard.iPadLayout` absent;
- `branch-switch-on-*`: the same build after `xcrun simctl spawn <udid> defaults write <App Group container>/Library/Preferences/group.solutions.pivi.dictus dictus.keyboard.iPadLayout -bool YES`. The value was read back as `1` through the device's `defaults` before the capture.

Each `series.txt` is that device's run. `tools/imgdiff.swift` compared every branch capture with `develop`'s at full resolution, below the probe's status text (440 pt on an iPad, 110 pt on the iPhone), to leave out the text caret's blink. **All 12 comparisons: `same`**, every pixel identical.

The first mini run wrote the key outside the App Group container: the container path was read before the app was installed on the new simulator. The script now reads it after the install and stops unless the key reads back. The mini's `series.txt` is the corrected run.

Screenshots here are at half resolution.

## The « Clavier iPad » row

Folder `settings/`. Debug build of `467ac246`, which is this branch with `develop` (#1175, #1177) merged in and the row added. Settings › Clavier › Expériences:
- `ipad-pro13-experiments-switch-off.png`, `ipad-pro13-experiments-switch-on.png`: iPad Pro 13" (DictusApp is still an iPhone app there, in its compatibility window). The row sits under Iris's « Disposition iPad ». The second capture is after one tap on the switch.
- `iphone17pro-experiments.png`: iPhone 17 Pro.
- `switch-and-argument.txt`: the App Group key after the tap, then after a launch with `-DictusDebugIPadLayout NO` and with `-DictusDebugIPadLayout YES`. Iris's key `dictus.experiments.iPadLayout` was never written.

## Tools

`tools/`: `setup.sh` (keyboard list written with the device shut down, `simulator.md` section 8), `capture.sh`, `series.sh` and `imgdiff.swift`. The probe, `rotate`, `hosttap` and `hostdrag` are the #1167 study's, on `proofs/1167` under `docs/agents/evidence/1167/tools/`. `kbprobe.swift` was built for iOS 26, because it uses `effectiveGeometry.coordinateSpace`.
