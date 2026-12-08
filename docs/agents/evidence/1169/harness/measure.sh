#!/bin/bash
# measure.sh <label> <sx> <sy> <kinds...>: Safari page runs for one keyboard.
L=$1; SX=$2; SY=$3; shift 3
U=5DF9FE97-C47C-460F-A90B-4C8B8BD3D5AF
for K in "$@"; do
  O=$SCRATCH/out/$L-safari-$K; mkdir -p $O
  case $K in
    six) X='{"end":[380,243]}';; speed) X='{"end":[380,243],"start":[22,180]}';;
    oneline) X='{"end":[395,370]}';; second) X='{"end":[380,243],"key":[144,611]}';;
    *) X='{"end":[380,243]}';;
  esac
  python3 -I $SCRATCH/gen.py $K $SX $SY $O/script.json "$X" >/dev/null
  xcrun simctl openurl $U http://127.0.0.1:8950/page.html; sleep 3
  if [ "$K" = six ] || [ "$K" = second ]; then xcrun simctl io $U recordVideo --codec=h264 --force $O/video.mp4 >/dev/null 2>&1 & REC=$!; sleep 2; fi
  $SCRATCH/run.sh testRun $O com.apple.mobilesafari $O/script.json >/dev/null
  if [ -n "${REC:-}" ]; then kill -INT $REC; wait $REC; REC=; fi
  echo "== $L $K"; python3 -I $SCRATCH/summ.py $O/results.jsonl
done
