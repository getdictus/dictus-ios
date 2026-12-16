# Proofs for #1253: UserDictionary concurrency tests on the iOS Simulator

PR head under test: `4f026b41`. Run on 2026-12-16.

## Setup

- Simulator: `Dictus 1253`, iPhone 17, iOS 26.5 (23F77), created for this run, slimmed with simslim, deleted afterwards.
- Xcode 27.2 (27B52).
- Scheme: `DictusCoreTests-proof` (copied here), a local scheme that builds and tests only `DictusCoreTests`. It is not committed.
  WHY: `DictusCore-Package` also builds `polish-harness`, which does not compile for iOS on develop. `Sources/polish-harness/LostWordReplay.swift` (#575) uses `args` and `corpusPaths`, which `main.swift` defines only under `#if os(macOS)`. That break predates this PR and is not changed here.
- To reproduce, copy the scheme to `DictusCore/.swiftpm/xcode/xcshareddata/xcschemes/` (gitignored), then from `DictusCore/`:

```sh
xcodebuild test -scheme DictusCoreTests-proof \
  -destination "platform=iOS Simulator,id=<udid>" \
  -derivedDataPath <worktree>/build/DerivedData \
  -enableThreadSanitizer YES \
  -only-testing:DictusCoreTests/UserDictionaryConcurrencyTests
```

The all-suites run drops `-enableThreadSanitizer YES` and passes one `-only-testing:DictusCoreTests/<suite>` for each of the five `UserDictionary*` suites.

## Results

| File | Thread Sanitizer | Tests | Failures | TSan warnings |
|---|---|---|---|---|
| `tsan-run-1.txt` (includes the build) | on | 2 | 0 | 0 |
| `tsan-run-2.txt` | on | 2 | 0 | 0 |
| `tsan-run-3.txt` | on | 2 | 0 | 0 |
| `userdictionary-all-run.txt`: Concurrency 2, Logging 10, PruneGate 6, Tests 28, WriteCost 2 | off | 48 | 0 | n/a |
| `control-develop-tsan.txt`: develop's `UserDictionary.swift`, same test, same setup | on | crashed | n/a | 2 |

All four PR runs end with `** TEST SUCCEEDED **`.

TSan was active in the simulator build. Every Swift compile line in `tsan-run-1.txt` carries `-sanitize=thread`, and the test bundle links `@rpath/libclang_rt.tsan_iossim_dynamic.dylib`.

The control shows the setup can catch the race. For that run, develop's `UserDictionary.swift` was swapped in locally and restored right after, never committed. TSan reports `UserDictionary.learn` racing `UserDictionary.isLearned`, then the test process crashes (`Restarting after unexpected exit, crash`), and the run ends `** TEST FAILED **`.

The two tests take about 12 s each under TSan on the simulator, against 0.3 s for both on the Mac. App Group UserDefaults writes cost more there, and TSan instruments each of them.

## Stored format: no migration

The stored format is unchanged.
- Same UserDefaults keys: `storageKey`, `pendingKey`, `lastUsedKey`, `casingKey`, `prunedTrieDuplicatesKey`.
- Same value types: `[String: Int]` for the three count and stamp maps, `[String: String]` for the casings, `Bool` for the prune flag.
- Same load: `UserDictionary.swift:631-634` reads the same four keys with the same casts as before.

So a store written by an earlier build loads as it did, and a store written by this build loads in an earlier one. No migration is needed.

Output paths are shortened to `<worktree>`, `~` and `<tmp>`.
