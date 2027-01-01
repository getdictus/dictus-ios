# Proofs for PR 1467 (#1465, #1466)

- `before-after.png`, `before.png`, `after.png`: the same clip dictated in DictusApp, iPhone 17 simulator, iOS 26.5, Debug builds, Nemotron 3.5. « Before » is the same checkout with the four `SpokenNumbers/` files of `1577e239`; « after » is `4e839c6d1`.
- `clip.wav`: the clip. A synthesized voice (macOS « Thomas »), not a person. It replaces the recording through the existing Debug argument `-DictusDebugInjectAudio`; the engine and everything after it are the real ones, and no text was supplied by hand.
- `red.txt`, `green.txt`: extracts of the `swift test` runs.
- `cost.txt`, `cost-main.swift`: time of the pass alone, `swiftc -O`, on a Mac, median of 15 runs.
