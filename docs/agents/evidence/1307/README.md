# #1307 evidence (#1221): number words that touch a digit run stay as written
- Simulator iPhone 17, iOS 27.2, Debug build `7cf84e6e`, Cohere Nano, « Numbers in digits » on, clip `numero2.wav` of PR #1220 injected with `-DictusDebugInjectAudio`.
- `00-…-before-fix-PR1220.png`: the PR #1220 run on `85540530`, same clip. `01-…-after-fix.png`: this branch.
- `unified-log.txt`: raw and final text of both runs. `dictus-debug-log.txt`: the app log of the second run.
- `before-after.md`: 71 inputs through the pass compiled from `6e6221af` and from `7cf84e6e`, without an engine.
- `swift-test.txt`: `SpokenNumbersTests` and the total of the full suite on the merge `fdb13adb` (the SpokenNumbers sources are those of `7cf84e6e`).
