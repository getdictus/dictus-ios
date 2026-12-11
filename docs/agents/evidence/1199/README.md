# Proofs for #1199: predictive key targets (#949), a Debug switch off by default

Branch `feature/949-key-targets` at `3e6ec2ea`, against develop `d32922b9`, 2026-12-09.

## Bench (`tools/keyboard-bench`, the #954 replay)

- **develop**: develop's own bench (`run.sh --hit plain`) in a checkout of `d32922b9`.
- **branch**: `tools/keyboard-bench/key_targets.sh` on the branch: `plain` is the switch off,
  `model` the switch on (DictusCore's `KeyTargetModel`, the code the keyboard runs).
- The same seeded runs on both sides (`make_runs.py`, identical on both): committed (seed 954),
  held-out (seed 949, 10 passes), sloppy (seed 950, 5 passes, a less precise typist), rare
  (`corpus-rare/`, seed 949, 5 passes; fr and en only). fr and en on all four, es and de on the
  first three. Spatial decoder off, then on (`--spatial`, both sides).
- Wrong words are counted after autocorrect, as `score.py` counts them (word edit distance
  against the intended sentence).

| File | What |
|---|---|
| [`totals.md`](totals.md) | Wrong letters and wrong words, develop → branch (switch on), per set, language and spatial setting, and the totals |
| [`changed-words.tsv`](changed-words.tsv) | Every committed word whose final form differs, develop → branch: spatial, set, language, sentence, expected word, develop's, the branch's, better / worse / both wrong |
| [`identity.txt`](identity.txt) | Switch off on the branch against develop: `taps.tsv`, `texts.tsv`, `commits.tsv`, `register.tsv` identical (timing columns aside), on all 14 replays |
| [`latency.md`](latency.md) | Time of the pick per tap, Release (-O), simulator on this Mac |
| `bench/branch/`, `bench/develop/` | The raw reports |

## Simulator (iPhone 17, iOS 26.5, French, Debug build, 9:41, AXe v2.2.0)

| File | What |
|---|---|
| `01-debug-switch-off.png` | Réglages › Clavier › Debug: « Zones de touche prédictives », off (its default), with its line: off in TestFlight and App Store builds |
| `02-debug-switch-on.png` | The same switch on |
| `03-off-temos.png`, `05-off-temos.mp4` | Switch off, in Rappels: `t`, `e`, `m` on their keycap centres, a tap 0.45 key right of `o`'s centre (today's `o`|`p` edge is at 0.5), then `s`: `Temos`; no `KEY-TARGET` line |
| `04-on-temps.png`, `06-on-temps.mp4` | Switch on, the same taps: `Temps` |
| `keyboard-log.txt` | The keyboard's Debug log: `KEY-TARGETS on=…` when the view appears, then `KEY-TARGET changed plain=o typed=p prefix="tem" us=… readUs=… nodes=577` |

`us` is a Debug build (DictusCore unoptimised) on the simulator: about 120 µs once warm (the
first pick of a fresh keyboard process: 470 µs, the dictionary's pages read in), 21 µs of it
reading the host's text.

## 2026-12-11: the switch moves to the Experiments menu (#1204)

Pierre's rule: no switch for this in the Keyboard settings. Since #1204 the Experiments menu is
Réglages › Expériences, in Debug and TestFlight builds only, and every switch on it follows
`ExperimentsMenu.value`: the stored choice in a Debug or TestFlight build, the default (off) in
the App Store build. Branch merged with develop `803f9451`; iPhone 17, iOS 26.5, French, Debug.

| File | What |
|---|---|
| `07-experiments-menu-switch-off.png` | Réglages › Expériences: « Zones de touche prédictives » between « Corriger le mot précédent » and « Disposition iPad », off |
| `08-experiments-menu-switch-on.png` | The same switch on (`dictus.keyboard.keyTargets` = 1 in the App Group) |
| `09-keyboard-settings-without-the-switch.png` | Réglages › Clavier, its Debug section: the seven switches, then the iPhone Duo sections; no key-target switch any more |
| `10-on-temps-via-experiments.png`, `keyboard-log-2026-12-11.txt` | With the switch turned on from the Experiments menu, the keyboard logs `KEY-TARGETS on=true` and the boundary tap after `tem` types `p`: `Temps` |
| `identity-2026-12-11.txt` | Switch off: the branch's 14 bench replays against develop `803f9451`'s |
