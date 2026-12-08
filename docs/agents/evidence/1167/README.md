# Evidence for #1167: the Dictus keyboard on iPad (#783, #125, #934)

Not for merge. The study is `docs/research/ipad-keyboard/README.md` in #1167.

iOS 27.2 simulators (24B8117), Xcode 27.2, Debug `DictusApp` of `develop` `d526f3bf`, DeviceKit 5.10.0, French, light mode, Dictus without Full Access. Captured 2026-12-08. Simulators `swipe-ipad-mini` (iPad mini A20 Pro, `iPad19,2`), `swipe-ipad-air11` (iPad Air 11" M4, `iPad16,9`) and `swipe-ipad-pro13` (iPad Pro 13" M5, `iPad17,4`), one at a time, deleted after the run.

- `<device>/a/`: Dictus, today's build (`TARGETED_DEVICE_FAMILY = 1`).
- `<device>/b/`: Dictus with the device family set to `"1,2"` locally (Iris's PR 7), never committed.
- `<device>/apple/`: Apple's French AZERTY keyboard, same host and field (Pro 13: native host only).
- File names: `native-` (KbProbe as an iPad app) or `compat-` (KbProbe as an iPhone app in compatibility mode), then `1-fresh-portrait`, `2-hot-to-landscape`, `3-fresh-landscape`, `4-hot-to-portrait`. Each `.png` (half resolution) has its `.log`: the Dictus `computeKbHeight` / layout lines and the probe's keyboard-frame lines of that step.
- `mini/floating/`: Apple's floating keyboard and Dictus in floating mode (upright, hot turn, fresh turned).
- `air11/extras/`: Dictus's emoji panel, build (b), upright and hot turn.
- `keyscan.txt`: every row of every capture, scanned on the full-resolution screenshots from the host's keyboard top (`tools/keyscan.swift`). Compat upright scans fail (translucent keyboard over the dimmed backdrop); the study derives those key heights from the grid.
- `tools/`: `kbprobe.swift` (#1160's probe, host idiom added), `keyscan.swift` (#785), `rotate.m` (Simulator's Rotate-menu GSEvent, after idb's `SimulatorPurpleHID.swift`, MIT), `hosttap.m` (#1160's, with a hold) and `hostdrag.m` (hold and slide), `lib.sh`, `poses.sh`, `scan.sh`, and `studyipad-probe-line.diff`, the one local log line both builds carried. Throwaway study tools.
