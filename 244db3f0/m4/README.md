# Commands for the checks not run yet on this head

For a Mac with a clone of `getdictus/dictus-ios`, Xcode 26.4.1 or later and the iOS 26.5 simulator runtime. PR #1456, head `244db3f01005fb41565ef3146ee642339e87c544`, develop `681c60cd95133430e3f028e71e1a45ea90ac1fd4`.

**These commands have not been replayed as written.** They are taken from the ones used on another Mac. The four patches were only checked with `git apply --check`, each on its commit.

| File | Applies on | What it does |
|---|---|---|
| `screen-tests.patch` | the head | the 10 temporary screen tests, and a switch to simulate the audio engine |
| `cases-head.patch` | the head | one test that prints the 24 cases, and the same switch |
| `cases-develop.patch` | `681c60cd` | the final `LateKeyboardCancelTests.swift` with that test, and the same switch |
| `first-version.patch` | the head | puts back the first version of the fix (`12e20b3d`) in `DictusApp` only |
| `expected-cases.txt` | | the 24 lines printed by develop on the first Mac |

Nothing here is to be committed or pushed. Everything goes in `/Users/Shared/dictus-933-check`, which must not exist yet. Run the blocks in order, in bash or zsh. Each one stops at its first error. `scripts/heavy.sh` waits for its turn: code 75 with "command not started" means it never came.

## 0. Setup
Start from your clone of the repository.

```bash
git fetch origin 681c60cd95133430e3f028e71e1a45ea90ac1fd4 &&
git fetch origin proofs/1456 &&
git worktree add --detach /Users/Shared/dictus-933-check/proofs FETCH_HEAD &&
git fetch origin pull/1456/head &&
git worktree add --detach /Users/Shared/dictus-933-check/repo 244db3f01005fb41565ef3146ee642339e87c544 &&
mkdir /Users/Shared/dictus-933-check/logs &&
xcrun simctl create "Dictus 933 check" "iPhone 17" com.apple.CoreSimulator.SimRuntime.iOS-26-5 &&
cd /Users/Shared/dictus-933-check/repo &&
git rev-parse HEAD &&
scripts/heavy.sh -- xcodebuild -resolvePackageDependencies -project Dictus.xcodeproj -scheme DictusApp -derivedDataPath /Users/Shared/dictus-933-check/dd
```

**Expected:** `244db3f01005fb41565ef3146ee642339e87c544`, then the resolved packages, with no error.

## 1. Release build, simulator, unsigned

```bash
cd /Users/Shared/dictus-933-check/repo &&
git checkout -- . &&
git checkout --detach 244db3f01005fb41565ef3146ee642339e87c544 &&
scripts/heavy.sh -- xcodebuild build -project Dictus.xcodeproj -scheme DictusApp -configuration Release -destination "generic/platform=iOS Simulator" ARCHS=arm64 COMPILER_INDEX_STORE_ENABLE=NO CODE_SIGNING_ALLOWED=NO -derivedDataPath /Users/Shared/dictus-933-check/dd > /Users/Shared/dictus-933-check/logs/1-release.log 2>&1
echo "exit $?"; tail -3 /Users/Shared/dictus-933-check/logs/1-release.log
```

**Expected:** `exit 0` and `** BUILD SUCCEEDED **`.

## 2. The 10 screen tests on the head

```bash
cd /Users/Shared/dictus-933-check/repo &&
git checkout -- . &&
git checkout --detach 244db3f01005fb41565ef3146ee642339e87c544 &&
git apply /Users/Shared/dictus-933-check/proofs/244db3f0/m4/screen-tests.patch &&
scripts/heavy.sh -- xcodebuild test -project Dictus.xcodeproj -scheme DictusApp -configuration Debug -destination "platform=iOS Simulator,name=Dictus 933 check,OS=26.5" COMPILER_INDEX_STORE_ENABLE=NO -derivedDataPath /Users/Shared/dictus-933-check/dd -test-timeouts-enabled YES -default-test-execution-time-allowance 180 \
-only-testing:DictusAppTests/FailedRecordingRetryTests/testReproScreenEngineOffNextURL \
-only-testing:DictusAppTests/FailedRecordingRetryTests/testReproScreenEngineOffNextURLNotes \
-only-testing:DictusAppTests/FailedRecordingRetryTests/testReproScreenEngineOnFirstURL \
-only-testing:DictusAppTests/FailedRecordingRetryTests/testReproScreenEngineOnFirstURLNotes \
-only-testing:DictusAppTests/FailedRecordingRetryTests/testReproScreenEngineOffFirstURL \
-only-testing:DictusAppTests/FailedRecordingRetryTests/testReproScreenEngineOffFirstURLNotes \
-only-testing:DictusAppTests/FailedRecordingRetryTests/testReproScreenEngineOnNextURL \
-only-testing:DictusAppTests/FailedRecordingRetryTests/testReproScreenURLFirstEngineOff \
-only-testing:DictusAppTests/FailedRecordingRetryTests/testReproScreenURLFirstEngineOffNotes \
-only-testing:DictusAppTests/FailedRecordingRetryTests/testReproScreenURLFirstEngineOnFirstURL > /Users/Shared/dictus-933-check/logs/2-screens.log 2>&1
echo "exit $?"; grep -E "error:|Test Case .*(passed|failed|skipped)|Executed" /Users/Shared/dictus-933-check/logs/2-screens.log
```

**Expected:** `exit 0`, 10 tests executed, 0 failures, 0 skipped. Without the fix, on `08cf6d2c`, 9 of them fail.

## 3. The 24 cases, on the head and on develop
A dictation A1 is under way, the keyboard gives up on it by itself, then the mic is tapped again (A2). Six orders of the notification, the URL and the cancel, A1 recording or transcribing, audio engine on or off.

```bash
cd /Users/Shared/dictus-933-check/repo &&
git checkout -- . &&
git checkout --detach 244db3f01005fb41565ef3146ee642339e87c544 &&
git apply /Users/Shared/dictus-933-check/proofs/244db3f0/m4/cases-head.patch &&
scripts/heavy.sh -- xcodebuild test -project Dictus.xcodeproj -scheme DictusApp -configuration Debug -destination "platform=iOS Simulator,name=Dictus 933 check,OS=26.5" COMPILER_INDEX_STORE_ENABLE=NO -derivedDataPath /Users/Shared/dictus-933-check/dd -test-timeouts-enabled YES -default-test-execution-time-allowance 180 -only-testing:DictusAppTests/LateKeyboardCancelTests/testMatrix > /Users/Shared/dictus-933-check/logs/3-head.log 2>&1
echo "exit $?"
```

```bash
cd /Users/Shared/dictus-933-check/repo &&
git checkout -- . &&
git checkout --detach 681c60cd95133430e3f028e71e1a45ea90ac1fd4 &&
git apply /Users/Shared/dictus-933-check/proofs/244db3f0/m4/cases-develop.patch &&
scripts/heavy.sh -- xcodebuild test -project Dictus.xcodeproj -scheme DictusApp -configuration Debug -destination "platform=iOS Simulator,name=Dictus 933 check,OS=26.5" COMPILER_INDEX_STORE_ENABLE=NO -derivedDataPath /Users/Shared/dictus-933-check/dd -test-timeouts-enabled YES -default-test-execution-time-allowance 180 -only-testing:DictusAppTests/LateKeyboardCancelTests/testMatrix > /Users/Shared/dictus-933-check/logs/3-develop.log 2>&1
echo "exit $?"
```

```bash
cd /Users/Shared/dictus-933-check/logs
sed -n 's/^.*MATRIX engine=/engine=/p' 3-head.log > 3-head.txt
sed -n 's/^.*MATRIX engine=/engine=/p' 3-develop.log > 3-develop.txt
wc -l 3-head.txt 3-develop.txt
diff 3-develop.txt 3-head.txt && echo "head = develop"
diff /Users/Shared/dictus-933-check/proofs/244db3f0/m4/expected-cases.txt 3-head.txt && echo "head = first Mac"
```

**Expected:** `exit 0` twice, 24 lines in each file, then `head = develop` and `head = first Mac`. `A2live=true` in 6 of the 12 lines with the engine off, before the parked start is tried (`parkedStarts=0`: none of the 12 records), and in 8 of the 12 with the engine on.

## 4. #899 fails with the first version of the fix
The first version (`12e20b3d`) refused taps without looking at the cancel. It is put back in `DictusApp`, under the final tests of the head.

```bash
cd /Users/Shared/dictus-933-check/repo &&
git checkout -- . &&
git checkout --detach 244db3f01005fb41565ef3146ee642339e87c544 &&
git apply /Users/Shared/dictus-933-check/proofs/244db3f0/m4/first-version.patch &&
scripts/heavy.sh -- xcodebuild test -project Dictus.xcodeproj -scheme DictusApp -configuration Debug -destination "platform=iOS Simulator,name=Dictus 933 check,OS=26.5" COMPILER_INDEX_STORE_ENABLE=NO -derivedDataPath /Users/Shared/dictus-933-check/dd -test-timeouts-enabled YES -default-test-execution-time-allowance 180 -only-testing:DictusAppTests/LateKeyboardCancelTests > /Users/Shared/dictus-933-check/logs/4-first-version.log 2>&1
echo "exit $?"
grep -E "BUILD FAILED|TEST FAILED|Test Case .*(passed|failed)|Executed" /Users/Shared/dictus-933-check/logs/4-first-version.log
grep -c 'testTheNewTapStartsInEveryOrder.*\["start", "cancel", "url"\]' /Users/Shared/dictus-933-check/logs/4-first-version.log
```

**Expected:** a failure of the tests, not of the build: `exit 65`, `** TEST FAILED **`, `testTheNewTapStartsInEveryOrder` failed, and a last count above 0. That order, notification then cancel then URL, is the one of #899; it passes on develop and on the head. Other orders and other tests of the class may fail too: the exact list with the final tests is not known yet.

## 5. Cleanup
Keep the logs first if they are needed: the last line deletes them.

```bash
xcrun simctl shutdown "Dictus 933 check"
xcrun simctl delete "Dictus 933 check"
git -C /Users/Shared/dictus-933-check/repo checkout -- .
git -C /Users/Shared/dictus-933-check/repo status --short
```

`status` must print nothing. Then go back to your clone and run:

```bash
git worktree remove /Users/Shared/dictus-933-check/repo
git worktree remove /Users/Shared/dictus-933-check/proofs
rm -rf /Users/Shared/dictus-933-check/dd
rm -rf /Users/Shared/dictus-933-check/logs
rmdir /Users/Shared/dictus-933-check
```

**Expected:** no error. `git worktree remove` refuses a folder with changes: look at them, do not add `--force`.
