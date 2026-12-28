# The UIKit crash when the keyboard floats, on develop `4c8325f7c`

iPad Air 11" (M4) simulator, iOS 26.5. Nothing was checked on a physical iPad.

| File | Shows |
|---|---|
| `1-test-app-focus-on-off.log` | the test app, traced. Same gesture and delays: focus system cut, it survives; focus system on, `NSRangeException` |
| `2-real-extension-trace.log` | the real extension, traced: `focus 0` in every reading |
| `3-untouched-develop-passes.log` | the passes in Safari on the untouched build, with those not counted |
| `4-hardware-keyboard-attached.log` | iOS reports a hardware keyboard at each start of the simulator |
