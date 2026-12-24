# #1371 with #1370 merged in, on 4c66c643

2026-12-24, simulators, one at a time: iPad Air 11" (M4) and iPhone 17, iOS 26.5 (23F77), French. « Before » is b2e421a39, the merge of develop 5cfb7f025 without the two fixes.

**Automatic capital** (`capital-*.png`, `logs/capital-*.txt`): 13 gestures in AZERTY, QWERTY and QWERTZ, in an empty field, after « . » and a space, and mid-word. Before: 12 of 39 wrong, all of them taps on a two-symbol key under the automatic capital. After: 0 of 39. Apple's AZERTY keyboard types the lower symbol there too, and the upper one after a tapped shift. The three « DIFFERENT » in Apple's log are not about the capital: twice a 26 pt flick, too short for Apple, typed « , », and once Apple typed « ’ » where Dictus types « ' ».

**Floating** (`float-*.png`), Safari's address field, twice in a row: Apple's keyboard pinched until it floats, long press on the globe, Dictus; « salut » typed; dragged to the bottom edge, where the four iPad rows come back (`a`, `e`, `,` typed). No crash report of the extension.

**Docked** (`docked-*.png`, `logs/docked.txt`), both ways up: tap and flick down on the two-symbol keys, « · » held on « - ».

**`KeyGridWidthTests`**: 5 pass on the iPad and on the iPhone. With `red.diff`, which takes the fixes out, the two tests on uneven rows crash (index out of range) and the capital one fails.

**iPhone 17** upright (`iphone-*.png`): 0 pixels differ from develop 5cfb7f025 on the four pages.

`swift test`: 5,417 tests, 9 skipped, 0 failures.
