# Keep the page across a rotation (#1160, second push)

CodeRabbit on #1160: since #982 a rotation rebuilds the key grid even with the number row off, and a new grid starts on the letters, so 123, `#+=` and caps lock were lost by turning the phone. Before = the previous head `29d63661`, after = `44f10b4e` (same code as the pushed head; the head after it only changes the verification map). Each folder's `build.txt` is the keyboard bundle's `DictusBuildInfo.plist`.

| Folder | Device | What |
| --- | --- | --- |
| `prev/`, `fix/` | iPhone 17, iOS 27.2 | 123, `#+=`, caps lock, single shift; each portrait → landscape → portrait, keyboard up; row off and on |
| `duo-prev/`, `duo-fix/` | iPhone Duo, iOS 27.2 (24B91016s) | 123 and caps lock set on the open inner panel, then fold (cover) and unfold; row off and on |
| `apple/` | iPhone 17 | Apple's French AZERTY: single shift, caps lock, 123, each across portrait → landscape → portrait |
| `bench-prev/`, `bench-fix/` | iPhone 17 | The 12-step key-frame bench, rerun: `keyscan.txt` identical |
| `sheet-*.png` | | Contact sheets of the above, in step order (3 per line: before, landscape or folded, back) |

The previous head's later steps differ from the new one's beyond the first rotation, because its first rotation already sent the keyboard back to the letters and the next taps land on another page.

Tools (`tools/`): the drivers; `hosttap.m`, a throwaway Mac tool that taps the simulator through SimulatorKit's HID client (the route idb and axe take; message layout after idb's FBSimulatorIndigoHID, MIT); `sheet.swift`; KbProbe. On the Duo the HID client reaches the inner panel only.
