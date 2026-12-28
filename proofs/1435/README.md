# Proof for #1435 (#1394)

Head `67ad1ac2eb10581bb967c4b0fbf15648a4eb6174`, develop `007decd2b`. Xcode 27.2, simulators on iOS 26.5: iPad Air 11" (M4) and iPhone 17. **Nothing here was checked on a physical iPad.**

The logs are filtered: test results, failures and totals only. Logs 1 and 2 use the same test file, with develop's `KeyboardView.swift`, then the fixed one.

| File | Shows |
|---|---|
| `1-red-develop-view-ipad.log` | 9 of the 10 new tests fail on develop's view |
| `2-green-fix-ipad.log` | the 10 new tests pass; two older ones still fail (see 5) |
| `3-green-fix-iphone.log` | the whole class passes on the iPhone |
| `4-red-without-the-hold-rule-ipad.log` | cancelling the press alone is not enough: a hold still being timed opens a menu that takes the next finger's key |
| `5-two-older-failures-on-untouched-develop-ipad.log` | the two older failures, on develop's view and develop's tests |
| `6-dictuscore.log` | `swift test` totals |
| `7-smoke.log` | smoke test, red at step 6 in the iOS Settings app |
| `ipad-docked-after-fix.png` | docked iPad on the head commit: « salut » typed, « e » held for « é » |

New tests, in `DictusAppTests/KeyGridWidthTests.swift`:

- Case 1, stale point: `testALiftAfterTheSwapSendsNoPointOfTheOldRows`
- Case 2, stale key: `testAMoveAfterTheSwapDoesNotKeepTheOldKey`
- `testAPlaceThatIsGoneTypesNothing`
- `testNoKeyStaysPressedAfterTheSwap`
- `testAHeldTwoSymbolKeyTypesNothingAfterTheSwap`
- `testAHeldBackspaceStopsWithItsFinger`
- `testAnAccentMenuOpenDuringTheSwapTypesNothing`
- `testAHoldStillBeingTimedOpensNoMenuAfterTheSwap`
- `testTwoFingersHeldThroughTheSwapTypeNothingMore`
- `testAPressWithoutASwapIsUnchanged` (green before and after)
