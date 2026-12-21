# Proofs for #1328 (refs #1068)

- `unit-tests.txt`: `swift test` in DictusCore at head `a24be073`: 5320 tests, 0 failures. Includes the issue's example ("mille soixante-cinq" -> "1065") through `DictationTranscript.withSpokenNumbers`, with no setting read.
- `simulator-log.txt`: three in-app dictations on a simulator with no `spokenNumbersToDigits` key in the App Group. The `SpokenNumbers` pass runs on each. Parakeet wrote the digits itself on clean synthetic speech (probe `unchanged`), so the word-to-digit conversion is proven by the unit tests, not by this log.
- `scripts/simulator-smoke-test.sh`: `SMOKE PASS commit=a24be073 runtime=iOS-26-5 iPhone-17`.

No images on this branch.
