# #1222: the letters when the keyboard moves to another field

Evidence for the #1222 PR. Not product code.

| | |
| --- | --- |
| Code | `fix/1222-field-switch-letters`, built at `50d8c64c` (no switch, on develop `803f9451`). Both bundles stamped `50d8c64c` (`results/*.build.txt`) |
| Simulators | `fix-1222-field-switch-letters`, created for the run and deleted after it, one at a time: iPhone Duo (`iPhone19,4`) iOS 27.2 `24B91016s`, then iPhone 17 iOS 26.5. Xcode 27.2 `27B52`. Slimmed with simslim |
| Host | KbProbe with its two fields (`tools/kbprobe.swift`, from `proofs/1213`), built with `swiftc` |
| Keyboard | Dictus, no Full Access, Duo switches off, number row off |
| Taps | `tools/simtap.m`, digitizer events inside the simulator (#1213's tool). On the iPhone the page key is found by Vision in the screenshot (`tools/iphone.sh`, `tapKey`) |
| Page read | `tools/page.swift`: « ABC » or « #+= » on screen means 123, « 123 » means letters |

## Hex

anomalyco/hex, `dev` at `d012fbc4`, MIT: `ios/HEXShared/FullKeyboard/Engine/FullKeyboardEngine+Field.swift`, `didSwitchField`, called from `FullKeyboardView.textDidChange()` (`ios/HEXShared/FullKeyboard/View/FullKeyboardView.swift:625`). A field change is a known `documentIdentifier` followed by another known one (`adoptLazyDocumentIdentifierIfNeeded` takes the first one after a nil), or a change of the keyboard type's route. Dictus takes the first rule (`KeyboardFieldSwitch`), not the second: its input traits move inside one field (#1004).

## The signal

`logs/duo-fields.log`, `logs/iphone.log`:
- the proxy's `documentIdentifier` is new at **every focus**, the same field included (field 1 → field 2 → field 1 gives three identifiers);
- `textDidChange` carries it 25–60 ms after the host's `becomeFirstResponder` (`KBPROBE focus` → `action=fieldSwitch trigger=textDidChange`). `selectionDidChange` is watched too and never fired first here.

Across the Duo's turns, each re-presentation (#1200) logged `fieldBaseline doc=<same id> rebuild=transition`: the document does not change under a turn.

## Results (4 tries each)

### Changing field and hiding

| With 123 on screen | iPhone Duo | iPhone 17 | Apple (Duo, #1213) | before (develop) |
| --- | --- | --- | --- | --- |
| Another field, keyboard up | **letters 4/4** | **letters 4/4** | letters | 123 |
| Back to the first field, keyboard up | **letters 4/4** | **letters 4/4** | letters | 123 |
| Hidden, then shown in the same field | letters 4/4 | letters 4/4 | letters | letters |
| Hidden, then shown in another field | letters 4/4 | letters 4/4 | letters | letters |

Each « another field » and « back » try logged `fieldSwitch … page=symbols1` (8 per device): 123 was on screen when the field changed. « before »: `proofs/1213`, `results/fields-develop.txt` and `fields-fix.txt`.

### Turns, fold and unfold (#1213's cases, `tools/trials.sh`)

| Arrival posture (turn) | Duo, run 1: page lost | Duo, run 2: page lost |
| --- | --- | --- |
| Open turned (from open upright) | **1/4** | 0/4 |
| Open upright (from open turned) | 0/4 | 0/4 |
| Folded turned (from folded) | 0/4 | 0/4 |
| Folded (from folded turned) | 0/4 | 0/4 |
| Control: fold / unfold | 0/4 / 0/4 | 0/4 / 0/4 |

iPhone 17, portrait → landscape → portrait with 123 on screen: kept 8/8 (`results/iphone.txt`, `f`/`g`/`h` lines).

**The one loss is #1213's window, not this rule** (`logs/duo-trials.log`, try `ouvert-tourne-1`, 20:07:55–58): iOS re-presented the same controller **2.924 s** after the size transition, past `KeyboardRepresentation.transitionWindow` (2 s), so the appearance was classified `rebuild=appearance` and went back to the letters (#889). No `fieldSwitch` line, and the document did not change. The Mac was running four agents' builds and simulators at the time; #1213 measured 0.37–0.68 s. Run 2 right after: 0/24 lost, re-presentations at 0.52–0.80 s.

### A document change under a fold (run 2, not a measured try)

`logs/duo-trials-rerun.log`, 20:17:38–40, during the script's unmeasured fold between `ouvert-debout-4` and `plie-tourne-4`: iOS replaced the keyboard controller (`0B56ADB7` → `EF197D8E`). Just before its `viewDidDisappear`, the outgoing controller got a `textDidChange` with a new document and logged `fieldSwitch … page=symbols1`. The incoming controller is a real appearance and opens on the letters anyway (#889, and a new controller starts on them), so the page was lost there with or without this rule. Whether iOS ever gives a **kept** controller a new document under a fold is not seen in these runs (every re-presentation of the same controller kept its document), and is on the device test list.

## Earlier runs, with the switch (`with-switch-2f50efa8/`)

Before the workflow of 11/12 the change sat behind an Experiments switch (build `2f50efa8`). Those runs, on the same tools: switch on gave the results above (fields 4/4 letters on both devices, turns 0/24 lost on the Duo); switch off gave develop's (123 kept on a field change). `results/` and `logs/` only.

## Files

- `results/<run>.txt`: one line per screenshot and the page read; `<run>.build.txt`: the build stamp; `<run>.marks.txt`: when each turn began.
- `logs/<run>.log`: lifecycle and #1222 lines.
- `captures/<run>/*.png`: every screenshot read.
- `tools/`: `fields.sh`, `trials.sh`, `lib.sh`, `simtap.m`, `hinge.m`, `page.swift`, `kbprobe.swift` from `proofs/1213` (absolute paths); `iphone.sh` new. `switch.sh` served the earlier runs only.
