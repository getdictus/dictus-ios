# Proof for PR #1329 (issue #1327)

Head tested: `92a144e4`. Simulator: iPhone 15 Pro Max, iOS 27.2 (Pierre's model), Debug build, engine-dead cold start opened with `dictus://dictate?source=keyboard` from Safari.

## Swipe-back drawing

| | Old rule | New rule |
|---|---|---|
| Corner reading forced to zero, as on the device | ![before](swipe-back-before-forced-zero.png) | ![after](swipe-back-after-forced-zero.png) |
| Real simulator reading (`radii=55,55,55,55`) | ![real before](swipe-back-simulator-real-before.png) | ![real after](swipe-back-simulator-real-after.png) |

The simulator reports the real radius and never showed the square drawing, so the first row forces the reading to zero (temporary local patch, not in the PR) to show what Pierre saw and what the new rule draws instead. That the device read zero is inferred from the drawing; the new `windowShapeReported` log line will show it on the next device log.

## Tests

- `warm-engine-action-red-on-1317-rule.txt`: `WarmEngineActionTests` against #1317's rule (release at once): 4 failures.
- `unit-tests-green.txt`: `WarmEngineActionTests` and `DeviceOutlineGeometryTests` on the PR: 24 tests, 0 failures.
- `swift-test-full.txt`: full `DictusCore` suite.
- `app-tests-AudioInputPortNameTests.txt`: the app test class that covers `WarmEngineAction` from the app side.
- `smoke-test.txt`: `scripts/simulator-smoke-test.sh`.

## Device only

The Bluetooth hold itself (warm start inside 20 s, music back after it) needs real AirPods; the simulator has no Bluetooth route.
