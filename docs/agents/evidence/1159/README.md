# Evidence for #1159: DeviceKit pinned to exactly 5.10.0 (#1156, #785)

Not for merge. Captured 2026-12-07 on the M1, Xcode 27.2, simulator SDK 27.2.

Two Debug `DictusApp` builds of `chore/1156-devicekit-5-10` (`349f9749`, base `develop` `d526f3bf`):
DeviceKit forced to 5.9.0 (baseline, uncommitted pbxproj edit) and the PR's 5.10.0. Same simulator
for both, keyboard extension and host restarted fresh per pose. Host: KbProbe from `proofs/1154`
(`docs/agents/evidence/785/tools/kbprobe.swift`). French, light mode, no Full Access, number row off.

- `iphone17__<pose>__devicekit-<v>.png`, `16e__<pose>__devicekit-<v>.png`: iPhone 17 and iPhone 16e
  (iOS 27.2), portrait and landscape. `logs/imgdiff.txt`: 0 px differ in all four pairs.
- `duo__open-upright__devicekit-<v>.png`: iPhone Duo (runtime 24B91016s), hinge 180°, upright
  (inner panel, 951×669 scene). Grid 175 → 170.
- `logs/<device>__devicekit-<v>.log`: `computeKbHeight` and KbProbe `kb DidShow` lines.
- `logs/iphone17__keyscan-*`: key rows per screenshot (`keyscan.swift` from `proofs/1154`), identical.
- `logs/devprobe.txt`: `Device.current` under each DeviceKit, in each simulator.
- `logs/resolve-*.log`: `xcodebuild -resolvePackageDependencies` baseline (5.9.0), branch over the
  stale 5.9.0 state, branch from a clean derived-data path.
- `tools/`: `devprobe.swift`, `imgdiff.swift`, `setup_sim.sh`, `capture.sh`. Throwaway.
