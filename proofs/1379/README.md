# Proofs for #1379 (refs #1376)

iPhone 17 simulator, iOS 26.5, Cohere Nano, polish off. The same synthetic clip (`say -v Thomas`) was injected with `-DictusDebugInjectAudio` in both builds.

| Before: develop `c6c760fc` | After: `a9594d65` |
|---|---|
| ![before](before-develop.png) | ![after](after-branch.png) |

- `simulator-log.txt`: both dictations, from the app's log (it never holds the text).
- `unit-tests.txt`: `swift test --filter HesitationSounds`.
- `bench-counts.txt`: counts of the local bench. The corpus is private; no transcript is here.
