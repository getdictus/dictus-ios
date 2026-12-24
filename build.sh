#!/bin/bash
# Two real builds asked for at the same time from one checkout: they must run one after the other.
# The session already holds the legacy folder by hand, hence the empty HEAVY_LEGACY_LOCK_DIR.
S=$1; export HEAVY_LEGACY_LOCK_DIR=; unset HEAVY_LOCK_FILE
now() { perl -MTime::HiRes=time -e 'printf "%.3f", time'; }; export -f now
cd DictusCore
../scripts/heavy.sh -- bash -c 'echo "xcodebuild start $(now)"; xcodebuild build -quiet -scheme DictusCore -destination platform=macOS -derivedDataPath '$S'/dd; r=$?; echo "xcodebuild end $(now) rc=$r"; exit $r' & a=$!
sleep 1
../scripts/heavy.sh -- bash -c 'echo "swift-test start $(now)"; pgrep -fl "SWBBuildService|XCBBuildService" | cut -c1-60; swift test --scratch-path '$S'/spm 2>&1 | grep -E "error:|Executed|Test run" | tail -4; r=${PIPESTATUS[0]}; echo "swift-test end $(now) rc=$r"; exit $r' & b=$!
wait $a; echo "first exit $?"; wait $b; echo "second exit $?"
