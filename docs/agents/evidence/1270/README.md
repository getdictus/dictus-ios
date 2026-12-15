# #1089 « Doigts simultanés »: evidence

Measured 2026-12-15 on one simulator, `Dictus 1089` (iPhone 17, iOS 27.2 24B8117, Xcode 27.2
27B52, slimmed with simslim), Dictus Debug `fix/1089-same-frame-taps` `138866d0` (both bundles'
`DictusBuildInfo.plist` print it), driven with `axe` 2.3.0 in a Rappels title. The same probes
as the touch study (`docs/research/1089-touch-study/README.md`, PR #1269, evidence on `proofs/1269`), run with
the switch off, then on (`tools/run_fix.sh`; the App Group key `dictus.keyboard.simultaneousTaps`
set to 0, then 1, the keyboard reopened each time, and set back to 0 at the end). Dictus probes
are moved up 6.67 pt (`YOFF`), as in the study.

## results/

| file | condition (study section) |
|---|---|
| `fix-<state>-validation.json` | finger held then lifted (1.1) |
| `fix-<state>-two-fingers.json` | two fingers together on e and r, `axe tap --touches 2` (1.2) |
| `fix-<state>-bursts.json` | single-finger bursts, per pattern and rate, with the journal's gaps (1.3) |
| `fix-<state>-load.json` | fast typing under load, invented sentences of long French words (1.6) |

`<state>`: `off`, `on`. `*.log`: what each run printed. `summary-fix.md`: what
`tools/summarize.py fix-off fix-on` prints (validation, two fingers, bursts; the zone sections
are empty, no zone was rerun).

`load-rescore.txt`: what `tools/rescore_load.py fix-off fix-on` prints. In both load runs,
Rappels' accessibility tree returned the title empty from trial 1 to trial 12 (trial 0 read only
its first word), so the reader scored those trials as lost, and `clear_title` sent no backspace:
the text kept growing until trial 13 read it whole, 765 letters. The re-score checks that this
long title is exactly the rest of trial 0's sentence followed by trials 1 to 13, letter for
letter: it is, in both runs, so the run typed all 1,125 letters with none lost or doubled. The
same trials failed the same way with the switch off and on. The typing journal was empty for
the same trials because `PersistentLog` trims the file to 850 KB when it passes 1 MB, which left
the reader's offset past the end of the file.

## settings/

`experiments-simultaneous-taps.png`: Réglages → Expériences, « Doigts simultanés » with its
footer, off (the default). The capture for the `app.settings.keyboard.experiments` entry of the
verify map.

## tools/

The probe scripts, as run: `study.py` (the probes), `kb.py` (the `axe` driver), `ctl.py`
(switch, App Group preference, reopen), `summarize.py`, `run_fix.sh`, `rescore_load.py`. They
read the simulator's App Group path from a local `group` file, not included.

No `dictus_debug.log` here: it holds typed text.
