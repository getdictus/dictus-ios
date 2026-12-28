# Proofs: removing the unused iPad layout paths (#1357)

Before: develop `007decd2b`. After: the branch. Both Debug builds, iOS 26.5 simulators: iPad mini (A17 Pro), iPad Pro 13-inch (M5), iPhone 17. Status bar frozen (9:41, 100 %), one host app (`Host.swift`: one text view, caret hidden), the same text (`bonjour `). Each pass starts a fresh host and a fresh keyboard process.

| Comparison, no tolerance | Captures | Differing pixels |
|---|---|---|
| Before against after (`before-vs-after.txt`) | 28 | **0** |
| Before against before, the control (`before-vs-before.txt`) | 28 | 4, in 2 captures of the 13-inch, at most 2 levels out of 255 |

Pages: letters, shift, symbols 1, symbols 2, return held, return released. The 13-inch has a single symbol page, so no `4-symbols2` there.

**The iPhone's reference is the second pass on develop, not the first.** The very first pass after the simulator was created differs from every later one by 2062 pixels, on develop alone (`first-run-iphone-difference.txt`): nearly all of them are Apple's own microphone icon under the keyboard, the rest are single edge pixels of the ☰ and mic pills. The second and third develop passes are identical.

`no-caller.txt` is the search over all tracked text files of develop. The names are also gone from the built keyboard: 72 strings name `SystemKeys`, `DeviceVariant`, `RawKeyboardDefinition` or `splitAndBalance…` in the keyboard's binaries before, 0 after.

## Return held, on develop and unchanged here

`5-return-held` shows an empty white bubble. On the iPhone, lifting types nothing: the field still reads `bonjour ` after the hold, and `bonjour \n` after a plain tap. On both iPads the bubble is empty too, and lifting starts a new line.
