# #1089 touch study: evidence

The study itself is `docs/research/1089-touch-study/README.md`, PR #1269. Measured
2026-12-15 on one simulator, `Dictus 1089` (iPhone 17, iOS 27.2 24B8117, Xcode 27.2 27B52,
slimmed with simslim), Dictus Debug `develop` `5815fd5e`, against Apple's « Français et
English » keyboard, driven with `axe` 2.3.0 in a Rappels title.

## results/

One JSON per keyboard and condition. Each probe records what it typed (`typed`, the text the title
gained) and, for Dictus, the keys its typing journal logged (`journal`, `journal_keys`).

| file | condition (study section) |
|---|---|
| `<kb>-validation.json` | finger held then lifted (1.1) |
| `<kb>-two-fingers.json` | two fingers together on e and r (1.2) |
| `<kb>-bursts.json` | single-finger bursts, per pattern and rate, with the journal's gaps (1.3, 1.5) |
| `apple-strict-bursts.json` | Apple's repeated-letter bursts again, with the longer wait (1.3) |
| `<kb>-zones-borders.json` | side borders (1.4, 1.5) |
| `<kb>-zones-rows.json` | between rows; `apple-zones-rows-v1.json`: a first, narrower sweep (±2 pt from Apple's frame border) |
| `<kb>-zones-top.json` | above the top row; Dictus over e r t y u only (1.4) |
| `<kb>-zones-bottom.json` | row 3 against the space bar, title empty; `apple-zones-bottom-v1.json`: a first, narrower sweep |
| `apple-spacectx-bonj.json` | the same with `bonj` before the caret (1.4) |
| `<kb>-zones-edges.json` | screen edges (1.4) |
| `<kb>-load.json` | fast typing under load (1.6) |

`<kb>`: `apple`, `dictus-develop` (defaults), `dictus-swipe-off`, `dictus-adaptive-on`. Dictus
probes were moved up 6.67 pt (`YOFF`, see the study's Method). `summary.md` is what
`tools/summarize.py` prints for these files.

## video/

`va.mp4` (Apple) and `vd.mp4` (Dictus): `simctl io recordVideo`, 20 idle then 20 loaded probes of
`b` each. `*-events.json`: when each probe was sent, seconds from the recorder's start.
`*-analysis.json`: per probe, when the bubble appeared and went, and when the title changed
(`tools/vid.py analyse`, which runs `tools/framescan`). Study section 1.7.

## bench/

`report.md`: `tools/keyboard-bench/run.sh --spatial --bilingual --langs fr,fr-1016` at
`6a6402a3`; `taps.tsv`: its per-tap engine time (`engine_us`). Study section 1.8.

## shots/

`apple-keyboard.png`, `dictus-keyboard.png`: the screenshots the keycap rows were read from
(`tools/colprofile.swift`, a brightness profile along one column or row, 3 px per point).

## tools/

- `kb.py`: `axe` wrapper (taps, batches, title read-back, clearing, keyboard switch, App Group
  settings).
- `study.py <label> <experiment>`: the experiments; `YOFF=-6.67` for Dictus.
- `spacectx.py`: the space-bar probe with text before the caret.
- `vid.py record|analyse`, `framescan.swift`: the video timing.
- `summarize.py <labels...>`: the tables.
- `ctl.py`, `ui.py`, `tapel.py`: keyboard switch, settings, accessibility tree, tap by label.
- `run_*.sh`: the sequences as they were run. They read the simulator's App Group path from a
  local `group` file, not included.

Not published: Dictus's typing journal (`dictus_debug.log`), which in a Debug build also holds the
text typed.
