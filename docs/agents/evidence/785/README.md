# Evidence for #1154: the Dictus keyboard on iPhone Duo (#785, #982)

Not for merge. The study is `docs/research/785-keyboard-iphone-duo/README.md` in #1154.

iPhone Duo simulator `swipe-785-duo` (deleted after the study), iOS 27.2 Duo runtime 24B91016s,
Xcode 27.2, Debug `DictusApp` of `develop` `36049b92`, DeviceKit 5.10.0, light mode, Dictus
without Full Access. Captured 2026-12-07.

- `dictus__<pose>.png`, `apple__<pose>.png`: fresh appearance in each pose (`folded`,
  `folded-turned`, `open-upright`, `open-turned`, `half-open` at 120°), same host field.
- `apple__open-150deg__split.png`, `apple__open-180deg__joined.png`: Apple splits off flat.
- `dictus__hot-unfold__cover-grid-on-inner.png`: unfold with the keyboard up, the cover's grid stays.
- `dictus__hot-rotate-back-to-wide__portrait-grid.png`: open, tall → wide, portrait grid kept.
- `dictus-numrow__hot-rotate-back-to-wide__982.png`: same with the number row on: #982 reproduced.
- `dictus__hot-fold__landscape-grid-on-cover.png`: fold from a fresh open keyboard, landscape grid on the cover.
- `dictus-unfold-rotate__inner.mp4` (inner panel, sideways in the wide pose) and
  `dictus-fold__cover.mp4` (cover panel). Timestamps in `logs/video-timeline.txt`.
- `keyscan.txt`: every key row of every fresh screenshot (`tools/keyscan.swift`).
- `logs/`: log slices per pose and per transition (Dictus with the number row off and on, Apple).
- `tools/`: `hinge.m` (hinge and rotation from inside the simulator), `kbprobe.swift` (the
  host), `keyscan.swift`, `frames.swift`, `poses.sh`, `fresh.sh`, `show.sh`. Throwaway study tools.
