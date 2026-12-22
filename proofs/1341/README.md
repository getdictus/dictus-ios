# Proofs for #1338: Apple's iPad keyboard

Not for merge. The study is `docs/research/ipad-keyboard/1338-apple-audit.md`.

Apple's keyboard, French AZERTY, light mode, in KbProbe's text field, 22 December 2026, Xcode 27.2. Full-resolution screenshots, one simulator at a time, deleted after its run.

| Folder | iPad | Screen (pt) | iPadOS |
| --- | --- | --- | --- |
| `mini` | iPad mini (A20 Pro) | 756 × 1158 | 27.2 |
| `air11` | iPad Air 11" (M4) | 820 × 1180 | 27.2 |
| `pro13` | iPad Pro 13" (M5) | 1032 × 1376 | 27.2 |
| `ipad9` | iPad (9th generation), Home button | 810 × 1080 | 27.2 |
| `mini5` | iPad mini (5th generation), Home button | 768 × 1024 | 26.5 |
| `air3` | iPad Air (3rd generation), Home button | 834 × 1112 | 26.5 |
| `pro11` | iPad Pro 11" (4th generation) | 834 × 1194 | 27.2 |
| `pro129` | iPad Pro 12.9" (4th generation) | 1024 × 1366 | 27.2 |

Files: `portrait-` or `landscape-`, then `letters`, `shift`, `123` or `symbols` (the 13" has no `#+=` page). Each `.json` holds the accessibility frames, `measure.txt` the keycaps in points. `ipad9-band` is a bare test keyboard, showing that iPadOS adds nothing under it on a Home-button iPad. On most 13" captures the caps lock key reads « αβγ » because a Greek keyboard is installed. Dictus's own captures are on `proofs/1315`. `tools/` holds the study's throwaway scripts.
