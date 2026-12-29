#!/bin/bash
# cap.sh NAME LABEL APPEARANCE [TAG] : rest then recording (seeded), whole screens
set -eu; . $HOME/.t3/scratch/dictus-1336/work/env.sh; use $1; grp
O=$W/shots/$1/$2; mkdir -p $O; T=${4:-}
xcrun simctl ui $UDID appearance $3; dw dictus.dictationStatus -string idle; ping statusChanged; sleep 4
shot $O/rest-$3$T.png
m=$(wc -l <"$LOG")
H=$(printf '[%s]' "$(for i in $(seq 1 30); do printf '0.%d,' $((2 + i % 6)); done | sed 's/,$//')" | xxd -p | tr -d '\n')
dw dictus.waveformEnergy -data $H; dw dictus.recordingElapsedSeconds -float 14; dw dictus.recordingHeartbeat -float 1900000000
dw dictus.dictationStatus -string recording; ping statusChanged; ping waveformUpdate; sleep 4
shot $O/recording-$3$T.png
tail -n +$((m+1)) "$LOG" | grep -E "to=recording|RecordingOverlay.*onAppear" | head -3 | cut -c1-220
dw dictus.dictationStatus -string idle; ping statusChanged; sleep 2
