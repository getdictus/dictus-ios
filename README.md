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
- `test-red-green/`: `KeyboardEdgeGlassTests` on e3116d08e, with the reader's open button changed (red), its header buttons changed (red), then unchanged (green).
- `captures/`: whole screens. `measures.txt`: raw numbers. `scripts/`: how they were taken.

## iOS's microphone, under the keyboard

iOS draws this microphone, not Dictus. On the iOS 26.5 simulator it comes and goes with the state of the simulator, not with the build:

- `microphone-same-build.png`: one build (385cde21a), one iPhone 17 simulator, in the order taken. Apple's keyboard with the microphone (12:37:20), Dictus with it (12:37:43), Dictus without it (12:40:18, nothing installed in between), Apple's keyboard without it (12:41:51), Dictus with it again after a restart of the simulator (12:44:24). Whole screens: `captures/iphone26-same-build/`.
- `microphone-control.png`: before, after, before (385cde21a, 7cd8f448d, 385cde21a). Rows: rest light, recording light, rest dark, recording dark. Three left columns: simulator left running, microphone absent every time. Three right columns: simulator restarted after each install, microphone present every time. Whole screens: `captures/iphone26-control/`.

What exactly makes it go was not looked for.

`iphone-26-recording.png` and the `iphone26-*-rest-*` and `iphone26-*-recording-*` captures come from the right half of that control: same simulator, same state, before = 385cde21a, after = 7cd8f448d.

Taken in mixed states (microphone on the left only), kept for the record: `iphone-26-recording-mixed-state.png`, `captures/iphone26-mixed-state/`, `reader-iphone-26.png`, `reader-iphone-26-dark.png` and `captures/iphone26-*-reader-dark.png`.
In `measures.txt`, the 6 "around menu" on iOS 26.5 light is the keyboard's own 1 px border at the screen edge.
