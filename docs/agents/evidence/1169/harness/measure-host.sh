#!/bin/bash
# measure-host.sh <label> <sx> <sy> <keyx> <keyy> <kinds...>: native UITextView/UITextField runs.
L=$1; SX=$2; SY=$3; KX=$4; KY=$5; shift 5
U=5DF9FE97-C47C-460F-A90B-4C8B8BD3D5AF
for K in "$@"; do
  O=$SCRATCH/out/$L-host-$K; mkdir -p $O
  case $K in
    speed) X='{"end":[200,290],"start":[22,158]}';;
    oneline) X='{"end":[380,350]}';;
    second) X="{\"end\":[200,290],\"key\":[$KX,$KY]}";;
    *) X='{"end":[200,290]}';;
  esac
  python3 -I $SCRATCH/gen.py $K $SX $SY $O/script.json "$X" >/dev/null
  xcrun simctl terminate $U study.probe.host 2>/dev/null; sleep 1
  if [ "$K" = six ]; then xcrun simctl io $U recordVideo --codec=h264 --force $O/video.mp4 >/dev/null 2>&1 & REC=$!; sleep 2; fi
  $SCRATCH/run.sh testRun $O study.probe.host $O/script.json >/dev/null
  if [ -n "${REC:-}" ]; then kill -INT $REC; wait $REC; REC=; fi
  echo "== $L $K"; python3 -I $SCRATCH/summ.py $O/results.jsonl
done
