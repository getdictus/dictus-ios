# Proofs for the recording button shadow (refs #1336)

Before = develop 385cde21a. After = the fix, built just before a last edit of one code comment and one doc.
Debug builds, simulators: iPad Air 11" M3 and iPhone 17, iOS 26.5 and 27.2, light and dark. Safari on a blank local page.
The recording state is written into the App Group: no microphone, no dictation.

- `ipad-26-check-zoom.png`: the defect, before (left) and after (right).
- `ipad-26-*`, `ipad-27-*`, `iphone-26-*`, `iphone-27-*`: left before, right after; top light, bottom dark.
- `reader-ipad-26.png`, `reader-iphone-26.png`: voice note reader, light, before and after.
- `reader-ipad-26-dark.png`, `reader-iphone-26-dark.png`: the same in dark mode, built from 385cde21a (before) and 393c37bc5 (after). No shadow before or after; only the thin rim of the buttons changes, by 12 levels out of 255 at most.
- `fan-ipad-26-unchanged.png`: Smart Mode fan, light, not changed.
- `left-ipad-26-*`: what remains of #1336 at rest, after build. Left honey accent, right blue accent.
- `kbd.recording-after.png`: candidate for the repo's reference screen `kbd.recording`, which still shows the old shadow.
- `captures/`: whole screens. `measures.txt`: raw numbers. `scripts/`: how they were taken.

In some iPhone pairs iOS's own dictation microphone, under the keyboard, is missing on the right. iOS draws it, not Dictus.
In `measures.txt`, the 6 "around menu" on iOS 26.5 light is the keyboard's own 1 px border at the screen edge.
