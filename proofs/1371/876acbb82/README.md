# #1371 after the review of 4c66c643, on 876acbb82

2026-12-24, simulators, one at a time: iPad Air 11" (M4) and iPhone 17, iOS 26.5 (23F77), French. The app in the captures was built from 61e722a59; 876acbb82 only changes the tests.

**`KeyGridWidthTests`**, 5 new tests:

- `logs/1-red-ipad.txt`: on the view of 4c66c643 all five fail. A change of shift, field or page made at width 0 changes the counts of keys at once; an early size request leaves the docked rows in the floating grid; a flick followed by a reload types « , »; a flick whose page changed types « , ».
- `logs/2-green-ipad.txt` and `logs/3-green-iphone.txt`: 10 of 10 on 876acbb82. Between the two runs the tests changed in form only: the flick helper returns the keyboard instead of a tuple, and the tolerance on a key's left edge went from 1 to 2 pt, as the right edge already had. With two keys in a row, a 3x screen puts 1.17 pt of rounding between them, which the iPhone run showed.

**Floating and docked**, Safari's address field, twice in a row (`float-*.png`, `logs/floating.txt`): Apple's keyboard floating, Dictus floating, docked. At each stop: letters, shift then a letter; docked, « , » tapped and flicked down (« ? »). The second time shift is left on while docking. No crash report of the extension.

![](float-2-dictus.png)
![](float-4-docked-again.png)

**Docked** in the test app, both ways up (`docked-*.png`, `logs/docked.txt`): tap, flick down on both two-symbol keys, « · » held on « - ».

**Automatic capital** (`logs/capital.txt`): the 39 gestures of 4c66c643, AZERTY, QWERTY and QWERTZ, 0 wrong.

**iPhone 17** upright: 0 pixels differ from develop 5cfb7f025 on the four pages.

`swift test`: 5,417 tests, 9 skipped, 0 failures.

**Captures of [4c66c643](../4c66c643)**: still valid. The docked keys are the same to the pixel; only the toolbar's « Maintenez le micro » hint differs. One exception: its `docked-portrait-hold.png` was taken before the menu opened, and the one here shows it.
