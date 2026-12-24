# Proofs for #1379 (refs #1376)

iPhone 17 simulator, iOS 26.5, Cohere Nano, polish off. The same synthetic clip (`say -v Thomas`) was injected with `-DictusDebugInjectAudio` in both builds.

| Before: develop `7b840a9c` | After: `64524e38` |
|---|---|
| ![before](before-develop.png) | ![after](after-branch.png) |

- `simulator-log.txt`: both dictations, from the app's log (it never holds the text).
- `unit-tests.txt`: `swift test --filter HesitationSounds`.
- `smoke-test.txt`: `scripts/simulator-smoke-test.sh` on `64524e38`.
- `bench-counts.txt`: counts of the local bench, final word lists. The corpus is private; no transcript is here.
