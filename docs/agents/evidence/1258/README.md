# Evidence for #1258 (fixes #391)

Not for merge. This branch holds the evidence for PR #1258 and nothing else.

The change has nothing a user can see: it clears App Group keys on a failure path. So
the evidence is test output. Each new test was run once with the fix taken out and once
with it in.

- Commit under test: `74ce3e89` (`fix/391-smart-mode-failure-cleanup`).
- App tests: simulator "Dictus 391", iPhone 17, iOS 27.2, Xcode 27.2, run with
  `simslim --except store`. Only `DictusAppTests/SmartModeFailureCleanupTests` was run,
  with the CI's timeouts (`-test-timeouts-enabled YES`, 60 s default, 120 s max).
- DictusCore tests: `swift test` on the Mac.

## 1. In-app Smart Mode failure leaves no hand-off key behind

`DictusAppTests/SmartModeFailureCleanupTests.testAnInAppSmartModeFailureLeavesNoHandOffKeyBehind`
seeds the five keys with stale values, then calls `finishInApp(outcome:)` with a failed
Smart Mode outcome.

### Before: the `clearHandOffKeys()` call on the failure path commented out

```
Test Case '-[DictusAppTests.SmartModeFailureCleanupTests testAnInAppSmartModeFailureLeavesNoHandOffKeyBehind]' started.
SmartModeFailureCleanupTests.swift:65: error: XCTAssertNil failed: "{length = 5, bytes = 0x7374616c65}" - dictus.lastTranscriptionPolicy survived an in-app Smart Mode failure
SmartModeFailureCleanupTests.swift:65: error: XCTAssertNil failed: "{length = 5, bytes = 0x7374616c65}" - dictus.lastTranscriptionEngineRaw survived an in-app Smart Mode failure
SmartModeFailureCleanupTests.swift:65: error: XCTAssertNil failed: "{length = 5, bytes = 0x7374616c65}" - dictus.lastTranscriptionDuration survived an in-app Smart Mode failure
SmartModeFailureCleanupTests.swift:65: error: XCTAssertNil failed: "{length = 5, bytes = 0x7374616c65}" - dictus.lastTranscriptionSmartMode survived an in-app Smart Mode failure
SmartModeFailureCleanupTests.swift:65: error: XCTAssertNil failed: "{length = 5, bytes = 0x7374616c65}" - dictus.lastTranscriptionSmartModeSkipped survived an in-app Smart Mode failure
Test Case '-[DictusAppTests.SmartModeFailureCleanupTests testAnInAppSmartModeFailureLeavesNoHandOffKeyBehind]' failed (0.495 seconds).
	 Executed 1 test, with 5 failures (0 unexpected) in 0.495 (0.498) seconds
** TEST FAILED **
```

(`0x7374616c65` is "stale", the value the test seeded.)

### After: the fix as committed

```
Test Case '-[DictusAppTests.SmartModeFailureCleanupTests testAnInAppSmartModeFailureLeavesNoHandOffKeyBehind]' started.
Test Case '-[DictusAppTests.SmartModeFailureCleanupTests testAnInAppSmartModeFailureLeavesNoHandOffKeyBehind]' passed (0.087 seconds).
	 Executed 1 test, with 0 failures (0 unexpected) in 0.087 (0.091) seconds
** TEST SUCCEEDED **
```

The same test also asserts that the rest of the failure ending is unchanged: status
`failed`, an error on `DictationErrorChannel`, and `lastTranscription` not overwritten.

## 2. Keyboard recovery does not insert a record carrying a mode

`DictusCore/Tests/DictusCoreTests/PendingDictationTests`, the two new `testARecord…`
tests. They check `PendingDictation.recovery`, which `recoverPendingIfNeeded` now
switches on.

### Before: the `if let smartMode { return .refuse(smartMode) }` check removed

```
Test Case '-[DictusCoreTests.PendingDictationTests testARecordCarryingAModeIsNotInsertedOnRecovery]' started.
PendingDictationTests.swift:231: error: XCTAssertEqual failed: ("insert("salut ça va. ")") is not equal to ("refuse(DictusCore.SmartMode(id: "translate.en", displayName: "→ EN", …
Test Case '-[DictusCoreTests.PendingDictationTests testARecordCarryingAModeIsNotInsertedOnRecovery]' failed (0.572 seconds).
Test Case '-[DictusCoreTests.PendingDictationTests testARecordWithNoModeIsInsertedTailedOnRecovery]' passed (0.000 seconds).
	 Executed 3 tests, with 1 failure (0 unexpected) in 0.573 (0.574) seconds
```

### After

```
Test Case '-[DictusCoreTests.PendingDictationTests testARecordCarryingAModeIsNotInsertedOnRecovery]' passed (0.001 seconds).
Test Case '-[DictusCoreTests.PendingDictationTests testARecordWithNoModeIsInsertedTailedOnRecovery]' passed (0.000 seconds).
	 Executed 3 tests, with 0 failures (0 unexpected) in 0.002 (0.002) seconds
```

## 3. Full DictusCore suite

```
	 Executed 4981 tests, with 4 tests skipped and 0 failures (0 unexpected) in 74.965 (75.244) seconds
```
