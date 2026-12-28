# After the second review, of `2d625c0ca`

Head `8a0f750a780f4b6882c469965307271e676c32a9`. Same test file in every log, iOS 26.5: iPad Air 11" (M4) and iPhone 17. The logs are filtered: results, failures and totals. Touches are simulated; nothing was checked on a physical iPad.

| File | Shows |
|---|---|
| `1-red-2d625c0ca-ipad.log` | the view of `2d625c0ca`: both `testAFingerLandingBeforeTheNewRows...` tests fail, both ways |
| `2-green-ipad.log` | the fix: both pass. The 2 accent tests that fail are red on untouched develop too |
| `3-green-iphone.log` | the fix on the iPhone 17: 47 run, 0 failures, 2 skipped |
| `4-hold-red-without-its-call-ipad.log` | the hold test fails when the rows are swapped in `touchesBegan` only |
| `5-swipe-red-when-the-lift-is-lost-ipad.log` | the swipe test fails when the view is changed to cancel a swipe on its lift |
| `6-first-run-with-the-timeout-ipad.log` | the first run of the fix: an older test, `testAnAccentHoldTypesTheCellUnderTheFinger`, also timed out |
| `7-...`, `8-...` | that test 12 times on each view: 1 timeout in 12 without the fix, 1 in 12 with it |
