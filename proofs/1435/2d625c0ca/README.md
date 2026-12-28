# After the review of `67ad1ac2e`

Head `2d625c0caca714fc9419c1e20eabe5cf8b25fe9e`. Same test file in every log, iOS 26.5: iPad Air 11" (M4) and iPhone 17. The logs are filtered: results, failures and totals. Nothing was checked on a physical iPad.

| File | Shows |
|---|---|
| `1-red-67ad1ac2-ipad.log` | the view of `67ad1ac2e`: 5 of the 7 new tests fail |
| `2-green-ipad.log` | the fix: all 7 pass. The 2 accent tests that fail are red on untouched develop too |
| `3-green-iphone.log` | the fix on the iPhone 17: 45 run, 0 failures, 2 skipped |
| `4-held-delete-red-without-the-cancel-ipad.log` | the stronger held delete test fails once the cancel is taken out of the swap |

- Old finger cancelled, moved or lifted under a new press: `testAFingerFromBeforeTheSwapLeavesTheNextPressAlone`, and for two new fingers, an accent menu and a swipe, `...LeavesTwoNewOnesAlone`, `...LeavesTheNextMenuAlone`, `...LeavesTheNextSwipeAlone`
- Key preview: `testAKeyPreviewGoesWithTheRows`
- Green before and after: `testATouchObjectUsedAgainAfterTheSwapTypes`, and `testUIKitReportsNoSecondHoldWhileTheFirstFingerIsDown`, which feeds test touches to UIKit's real recognizer
