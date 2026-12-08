#!/bin/bash
# run.sh <testName> <outdir> [app] [script] [K=V...]: runs one probe test, stops the runner
# once the test wrote its "done" line (Xcode 27's runner never closes this session).
T=$1; OUT=$2; APP=${3:-com.apple.mobilesafari}; SCRIPT=${4:-}; shift 4 2>/dev/null
mkdir -p "$OUT"; touch "$OUT/results.jsonl"; N0=$(grep -c '"done"' "$OUT/results.jsonl")
env TEST_RUNNER_PROBE_OUT="$OUT" TEST_RUNNER_PROBE_APP="$APP" TEST_RUNNER_PROBE_SCRIPT="$SCRIPT" $(for kv in "$@"; do echo TEST_RUNNER_$kv; done) \
  xcodebuild test-without-building -xctestrun $SCRATCH/probe-dd/Build/Products/Probe_iphonesimulator27.2-arm64-x86_64.xctestrun \
  -destination 'platform=iOS Simulator,id=5DF9FE97-C47C-460F-A90B-4C8B8BD3D5AF' -only-testing:ProbeUITests/ProbeUITests/$T \
  > "$OUT/xcodebuild-$T.log" 2>&1 &
PID=$!
for i in $(seq 1 600); do
  [ "$(grep -c '"done"' "$OUT/results.jsonl")" -gt "$N0" ] && break
  kill -0 $PID 2>/dev/null || break
  sleep 1
done
sleep 1; kill $PID 2>/dev/null; wait $PID 2>/dev/null
grep -E 'error:' "$OUT/xcodebuild-$T.log" | grep -v 'Class .* is implemented' | head -3
echo "ran $T ($i s)"
