# #1273 — polish-harness on an iOS destination

Proofs for `fix/1273-harness-ios` (not for merge). Measured 2026-12-16, Xcode on the
dev Mac, `DictusCore/` as working directory.

| Step | Commit | Command | Result | Log |
|---|---|---|---|---|
| Before | `556e1a47` (develop) | `xcodebuild build -scheme DictusCore-Package -destination 'generic/platform=iOS Simulator'` | **BUILD FAILED** (exit 65): `LostWordReplay.swift:38: cannot find 'corpusPaths' in scope`, `cannot find 'args' in scope` | `before-ios-build.log` |
| After | `3796026a` | same | **BUILD SUCCEEDED** (exit 0) | `after-ios-build.log` |
| After | `3796026a` | `swift build --product polish-harness` | Build complete (exit 0) | `after-polish-harness.log` |
| After | `3796026a` | `swift test` (first run) | 5023 tests, 2 failures in `InFlightCallsTests.testASecondCallerForTheSameKeyAwaitsTheFirstRunInsteadOfStartingOne` | `after-swift-test.excerpt.log` |
| After | `3796026a` | `swift test` (rerun) | 5023 tests, 4 skipped, **0 failures** (exit 0) | `after-swift-test-rerun.excerpt.log` |

The first `swift test` failure is a timing flake unrelated to the change: the test
relies on `Task.yield()` ordering, the Mac's load average was ~65 at the time
(other agents building), it passed 5/5 when run alone and the full suite passed on
rerun. The harness is not linked into any test target.

The two `swift test` logs are excerpts (failures, suite verdicts, totals): the full
output contains a long `CohereNanoTests` method name that GitHub push protection
flags as a Cohere API key, a false positive.
