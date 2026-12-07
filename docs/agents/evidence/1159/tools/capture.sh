#!/bin/zsh
# capture.sh <udid> <app> <outdir> <pose>...: install the Dictus build, then per pose a fresh keyboard,
# a screenshot and the log lines. Poses: portrait | landscape (rotation) | duo-open (hinge 180, upright, display 3).
U=$1; APP=$2; OUT=$3; shift 3
W=/Users/pierre/.t3/worktrees/dictus/chore-1156-devicekit-5--3fb1ddcb6efa908f/build/bench
mkdir -p $OUT
H() { xcrun simctl spawn $U $W/hinge/hinge "$@"; }
xcrun simctl terminate $U swipe1156.kbprobe 2>/dev/null
xcrun simctl install $U $APP
xcrun simctl install $U $W/KbProbe.app
xcrun simctl spawn $U log stream --level debug --style compact \
  --predicate 'subsystem == "com.pivi.dictus" OR subsystem == "kbprobe"' > $OUT/stream.log 2>&1 &
LP=$!
sleep 2
for pose in "$@"; do
  disp=""; args=()
  case $pose in
    portrait) H rotate portrait ;;
    landscape) H rotate landscape-left; args=(-orient landscape) ;;
    duo-open) H rotate portrait; sleep 1; H angle 180; disp="--display=3" ;;
  esac
  sleep 3
  xcrun simctl terminate $U swipe1156.kbprobe 2>/dev/null
  pid=$(ps ax -o pid,command | grep "[D]ictusKeyboard.appex" | grep $U | awk '{print $1}'); [ -n "$pid" ] && kill $pid
  sleep 1
  echo "MARK $(date +%H:%M:%S) $pose" >> $OUT/stream.log
  xcrun simctl launch $U swipe1156.kbprobe $args >/dev/null
  sleep 9
  xcrun simctl io $U screenshot ${=disp} $OUT/$pose.png >/dev/null 2>&1
  echo "$pose done"
done
H rotate portrait
kill $LP
