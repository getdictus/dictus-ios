# #1371 after CodeRabbit's review of 876acbb82, on 9bc037f74

2026-12-24, simulators, one at a time: iPhone 17 and iPad Air 11" (M4), iOS 26.5. `KeyGridWidthTests`, three new tests:

| Test | Before the fix | After |
| --- | --- | --- |
| `testAMoveWithoutAWidthKeepsTheFlick`: flick held, 1 pt move at width 0, width back, lift | types nothing | « ? » |
| `testASymbolHoldLetGoAwayTypesItsKeyInAnIPhoneApp`: iPad rows with the phone idiom, « - » held, let go on the bottom row | types nothing | « - » |
| `testAnAccentHoldLetGoAwayTypesNothingInAnIPhoneApp`: « e » held, let go on the bottom row, on an iPhone and on an iPad's rows | types nothing | types nothing |

The two hold tests first lift on the key, which types « · » and « e »: the popup is up.

The two `red-*` logs are the new tests on the view of 876acbb82, the two `green-*` logs are 9bc037f74. Nothing drawn changes: the captures of [876acbb82](../876acbb82) stand.
