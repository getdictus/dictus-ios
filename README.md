# Screenshots for #1429 (issue #1421)

iPhone 17 simulator, iOS 27.2, taken inside `testTwoMicTapsAfterAFailedWarmInferenceDoNotRaiseThePreparationScreen` with a drawing step that is not in the PR. The warm inference is made to fail by the test's engine. Whisper Small is recorded as downloaded with no file on disk.

- `before-tap1.png`, `before-tap2.png`: behaviour of develop 5a7ab308. Each tap raises the preparation screen.
- `after-tap1.png`, `after-tap2.png`: 2c80e83d946f6a942cd07395c91079e3c59decbb. The tap would start a dictation, so the app stays on Home. The test stops there: nothing is recorded.
