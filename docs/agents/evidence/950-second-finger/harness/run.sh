#!/bin/bash
# run.sh <outdir> <script>: plays one probe script on ProbeHost.
# Needs SCRATCH (where the Probe project was built, probe-dd/) and UDID (the simulator).
OUT=$1; SCRIPT=$2
mkdir -p "$OUT"; touch "$OUT/results.jsonl"; N0=$(grep -c '"done"' "$OUT/results.jsonl")
env TEST_RUNNER_PROBE_OUT="$OUT" TEST_RUNNER_PROBE_APP=study.probe.host TEST_RUNNER_PROBE_SCRIPT="$SCRIPT" \
  xcodebuild test-without-building -xctestrun $SCRATCH/probe-dd/Build/Products/Probe_iphonesimulator27.2-arm64-x86_64.xctestrun \
  -destination "platform=iOS Simulator,id=$UDID" -only-testing:ProbeUITests/ProbeUITests/testRun > "$OUT/xcodebuild.log" 2>&1 &
PID=$!
for i in $(seq 1 300); do
  [ "$(grep -c '"done"' "$OUT/results.jsonl")" -gt "$N0" ] && break
  kill -0 $PID 2>/dev/null || break
  sleep 1
done
sleep 1; kill $PID 2>/dev/null; wait $PID 2>/dev/null
echo "ran ($i s)"
