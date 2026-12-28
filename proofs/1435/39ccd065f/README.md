# After the third review, of `8a0f750a7`

Head `39ccd065f8cbd1ec3cea1d807d77bb9b2c7fe448`. iOS 26.5: iPad Air 11" (M4) and iPhone 17 simulators. The logs are filtered: results, failures, totals and the control's lines. Touches are simulated; nothing was checked on a physical iPad.

| File | Shows |
|---|---|
| `1-minor-tests-on-8a0f750a7-ipad.log` | without the fix: the held Return test fails both ways, the swipe test passes |
| `2-swipe-red-without-cancelAll-ipad.log` | the swipe test fails when `cancelAll()` is taken out |
| `3-class-ipad.log` | the whole class: 49 run, 1 skipped. The 2 accent tests that fail are red on untouched develop too |
| `4-class-iphone.log` | the whole class: 49 run, 0 failures, 2 skipped |
| `5-control-8a0f750a7.log`, `5-control-develop.log` | the app's own rows in a URL field, floated through `frame`: no crash in 8 cases on either |
| `safari/` | the real extension on develop `4c8325f7c`, docked then floating in Safari's address bar: no crash. The videos are of the untouched build; the traces are of a build with temporary logging |

The control is a temporary test and is not in the PR.
